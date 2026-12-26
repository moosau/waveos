#include "Machine.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QSysInfo>
#include <QUrl>
#include <QVariantMap>

namespace
{
const QString systemctl = QStringLiteral("systemctl");
const QString nmcli = QStringLiteral("nmcli");
// The ssh service, as Debian and Ubuntu name it.
const QString sshService = QStringLiteral("ssh");

QString userName()
{
    return qEnvironmentVariable("USER");
}

// What Storage lists, as WaveOS does by kind: the user's folders by their names, the apps
// installed for the user and for everyone apart from the system (Flatpak's), and the
// Trash. The rest of what is used is the system's.
struct Place {
    const char *name;
    QStringList paths;
};

QList<Place> places()
{
    const QString home = QDir::homePath();
    auto folder = [](QStandardPaths::StandardLocation location) {
        return QStandardPaths::writableLocation(location);
    };
    return {
        {"Applications", {home + QStringLiteral("/.local/share/flatpak"), QStringLiteral("/var/lib/flatpak")}},
        {"Documents", {folder(QStandardPaths::DocumentsLocation)}},
        {"Desktop", {folder(QStandardPaths::DesktopLocation)}},
        {"Downloads", {folder(QStandardPaths::DownloadLocation)}},
        {"Pictures", {folder(QStandardPaths::PicturesLocation)}},
        {"Music", {folder(QStandardPaths::MusicLocation)}},
        {"Videos", {folder(QStandardPaths::MoviesLocation)}},
        {"Trash", {home + QStringLiteral("/.local/share/Trash")}},
    };
}
}

Machine::Machine(QObject *parent)
    : QObject(parent)
{
}

void Machine::run(const QString &program, const QStringList &arguments, std::function<void(bool, const QString &)> done)
{
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [process, done](int code, QProcess::ExitStatus status) {
        const QString out = QString::fromUtf8(process->readAllStandardOutput());
        const QString err = QString::fromUtf8(process->readAllStandardError()).trimmed();
        const bool ok = status == QProcess::NormalExit && code == 0;
        done(ok, ok ? out : (err.isEmpty() ? out : err));
        process->deleteLater();
    });
    connect(process, &QProcess::errorOccurred, this, [process, done](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            done(false, QString());
            process->deleteLater();
        }
    });
    process->start(program, arguments);
}

void Machine::change(const QString &program, const QStringList &arguments, std::function<void()> after)
{
    setTrouble(QString());
    run(program, arguments, [this, after](bool ok, const QString &said) {
        // Cancelling the password asks nothing more of the user (the tools then say they
        // were not authorized, or that access was denied).
        if (!ok && !said.contains(QLatin1String("authoriz"), Qt::CaseInsensitive) && !said.contains(QLatin1String("dismissed"))
            && !said.contains(QLatin1String("Access denied"))) {
            setTrouble(said.section(QLatin1Char('\n'), 0, 0));
        }
        after();
    });
}

void Machine::setTrouble(const QString &trouble)
{
    if (trouble == m_trouble) {
        return;
    }
    m_trouble = trouble;
    Q_EMIT troubleChanged();
}

QString Machine::trouble() const
{
    return m_trouble;
}

// Storage.

qint64 Machine::diskTotal() const
{
    return m_diskTotal;
}

qint64 Machine::diskFree() const
{
    return m_diskFree;
}

QVariantList Machine::storage() const
{
    return m_storage;
}

bool Machine::measuring() const
{
    return m_measuring;
}

void Machine::measure()
{
    const QStorageInfo root = QStorageInfo::root();
    m_diskTotal = root.bytesTotal();
    m_diskFree = root.bytesAvailable();
    if (m_measuring) {
        return;
    }
    m_measuring = true;
    Q_EMIT storageChanged();

    QStringList paths;
    for (const Place &place : places()) {
        for (const QString &path : place.paths) {
            if (QFileInfo::exists(path)) {
                paths.append(path);
            }
        }
    }
    // du names what it could not read and still gives the rest: its sizes are taken
    // whatever it ends with.
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process] {
        QHash<QString, qint64> sizes;
        for (const QString &line : QString::fromUtf8(process->readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            sizes.insert(line.section(QLatin1Char('\t'), 1), line.section(QLatin1Char('\t'), 0, 0).toLongLong());
        }
        QVariantList list;
        qint64 counted = 0;
        for (const Place &place : places()) {
            qint64 bytes = 0;
            for (const QString &path : place.paths) {
                bytes += sizes.value(path);
            }
            counted += bytes;
            if (bytes > 0) {
                list.append(QVariantMap{{QStringLiteral("name"), QString::fromLatin1(place.name)}, {QStringLiteral("bytes"), bytes}});
            }
        }
        const qint64 used = m_diskTotal - m_diskFree;
        if (used > counted) {
            list.append(QVariantMap{{QStringLiteral("name"), QStringLiteral("System Data")}, {QStringLiteral("bytes"), used - counted}});
        }
        m_storage = list;
        m_measuring = false;
        Q_EMIT storageChanged();
        process->deleteLater();
    });
    process->start(QStringLiteral("du"), QStringList{QStringLiteral("-s"), QStringLiteral("-B1")} + paths);
}

// Date & Time.

QString Machine::timeZone() const
{
    return m_timeZone;
}

bool Machine::automaticTime() const
{
    return m_automaticTime;
}

bool Machine::canAutomaticTime() const
{
    return m_canAutomaticTime;
}

void Machine::readTime()
{
    run(QStringLiteral("timedatectl"), {QStringLiteral("show")}, [this](bool ok, const QString &out) {
        if (!ok) {
            return;
        }
        for (const QString &line : out.split(QLatin1Char('\n'))) {
            const QString key = line.section(QLatin1Char('='), 0, 0);
            const QString value = line.section(QLatin1Char('='), 1);
            if (key == QLatin1String("Timezone")) {
                m_timeZone = value;
            } else if (key == QLatin1String("NTP")) {
                m_automaticTime = value == QLatin1String("yes");
            } else if (key == QLatin1String("CanNTP")) {
                m_canAutomaticTime = value == QLatin1String("yes");
            }
        }
        Q_EMIT timeChanged();
    });
}

QStringList Machine::timeZones()
{
    if (m_timeZones.isEmpty()) {
        QProcess process;
        process.start(QStringLiteral("timedatectl"), {QStringLiteral("list-timezones")});
        if (process.waitForFinished(4000)) {
            m_timeZones = QString::fromUtf8(process.readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        }
    }
    return m_timeZones;
}

void Machine::setTimeZone(const QString &zone)
{
    change(QStringLiteral("timedatectl"), {QStringLiteral("set-timezone"), zone}, [this] {
        readTime();
    });
}

void Machine::setAutomaticTime(bool automatic)
{
    change(QStringLiteral("timedatectl"), {QStringLiteral("set-ntp"), automatic ? QStringLiteral("true") : QStringLiteral("false")}, [this] {
        readTime();
    });
}

void Machine::setDateTime(const QString &when)
{
    change(QStringLiteral("timedatectl"), {QStringLiteral("set-time"), when}, [this] {
        readTime();
    });
}

// Sharing.

QString Machine::hostName() const
{
    return m_hostName;
}

bool Machine::remoteLoginInstalled() const
{
    return QFile::exists(QStringLiteral("/usr/sbin/sshd"));
}

bool Machine::remoteLogin() const
{
    return m_remoteLogin;
}

void Machine::readSharing()
{
    run(QStringLiteral("hostnamectl"), {QStringLiteral("hostname"), QStringLiteral("--pretty")}, [this](bool ok, const QString &out) {
        // The name as typed, if one was; otherwise the computer's network name.
        m_hostName = ok && !out.trimmed().isEmpty() ? out.trimmed() : QSysInfo::machineHostName();
        Q_EMIT sharingChanged();
    });
    if (remoteLoginInstalled()) {
        run(systemctl, {QStringLiteral("is-active"), sshService}, [this](bool ok, const QString &) {
            m_remoteLogin = ok;
            Q_EMIT sharingChanged();
        });
    }
}

void Machine::setHostName(const QString &name)
{
    const QString pretty = name.trimmed();
    if (pretty.isEmpty()) {
        return;
    }
    // The name shown as typed, and the network name made of it as WaveOS makes its local
    // hostname: letters and digits, the rest dashes.
    QString network;
    for (const QChar c : pretty) {
        network += (c.isLetterOrNumber() && c.unicode() < 128) ? c : QLatin1Char('-');
    }
    while (network.contains(QLatin1String("--"))) {
        network.replace(QLatin1String("--"), QLatin1String("-"));
    }
    network = network.section(QLatin1Char('-'), 0, -1, QString::SectionSkipEmpty).left(63);
    change(QStringLiteral("hostnamectl"), {QStringLiteral("set-hostname"), pretty, QStringLiteral("--pretty")}, [this, network] {
        if (network.isEmpty()) {
            readSharing();
            return;
        }
        change(QStringLiteral("hostnamectl"), {QStringLiteral("set-hostname"), network, QStringLiteral("--static")}, [this] {
            readSharing();
        });
    });
}

void Machine::setRemoteLogin(bool on)
{
    change(systemctl, {on ? QStringLiteral("enable") : QStringLiteral("disable"), QStringLiteral("--now"), sshService}, [this] {
        readSharing();
    });
}

// Login Password's fingerprints.

bool Machine::fingerprintReader() const
{
    return m_fingerprintReader;
}

QStringList Machine::fingerprints() const
{
    return m_fingerprints;
}

void Machine::readFingerprints()
{
    // "Fingerprints for user alex on Validity VFS5011 (swipe):\n - #0: right-index-finger";
    // "No devices available" when there is no reader.
    run(QStringLiteral("fprintd-list"), {userName()}, [this](bool, const QString &out) {
        m_fingerprintReader = out.contains(QLatin1String("Fingerprints for user")) || out.contains(QLatin1String("has no fingers"));
        m_fingerprints.clear();
        for (const QString &line : out.split(QLatin1Char('\n'))) {
            const QString trimmed = line.trimmed();
            if (trimmed.startsWith(QLatin1String("- #"))) {
                // "right-index-finger" as "Right index finger".
                QString finger = trimmed.section(QLatin1String(": "), 1).replace(QLatin1Char('-'), QLatin1Char(' '));
                if (!finger.isEmpty()) {
                    finger[0] = finger.at(0).toUpper();
                }
                m_fingerprints.append(finger);
            }
        }
        Q_EMIT fingerprintsChanged();
    });
}

void Machine::deleteFingerprints()
{
    change(QStringLiteral("fprintd-delete"), {userName()}, [this] {
        readFingerprints();
    });
}

// VPN.

QVariantList Machine::vpns() const
{
    return m_vpns;
}

void Machine::readVpns()
{
    run(nmcli, {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("NAME,UUID,TYPE,ACTIVE"), QStringLiteral("connection"), QStringLiteral("show")},
        [this](bool ok, const QString &out) {
            QVariantList list;
            if (ok) {
                for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                    // nmcli's terse form escapes a colon in a name as "\:".
                    QStringList fields;
                    QString field;
                    for (int i = 0; i < line.size(); ++i) {
                        if (line.at(i) == QLatin1Char('\\') && i + 1 < line.size()) {
                            field += line.at(++i);
                        } else if (line.at(i) == QLatin1Char(':')) {
                            fields.append(field);
                            field.clear();
                        } else {
                            field += line.at(i);
                        }
                    }
                    fields.append(field);
                    const QString type = fields.value(2);
                    if (type != QLatin1String("vpn") && type != QLatin1String("wireguard")) {
                        continue;
                    }
                    list.append(QVariantMap{
                        {QStringLiteral("name"), fields.value(0)},
                        {QStringLiteral("uuid"), fields.value(1)},
                        {QStringLiteral("type"), type == QLatin1String("wireguard") ? QStringLiteral("WireGuard") : QStringLiteral("VPN")},
                        {QStringLiteral("active"), fields.value(3) == QLatin1String("yes")},
                    });
                }
            }
            m_vpns = list;
            Q_EMIT vpnsChanged();
        });
}

void Machine::setVpnActive(const QString &uuid, bool active)
{
    change(nmcli, {QStringLiteral("connection"), active ? QStringLiteral("up") : QStringLiteral("down"), QStringLiteral("uuid"), uuid}, [this] {
        readVpns();
    });
}

void Machine::importVpn(const QUrl &file)
{
    const QString path = file.toLocalFile();
    const QString type = path.endsWith(QLatin1String(".conf"), Qt::CaseInsensitive) ? QStringLiteral("wireguard") : QStringLiteral("openvpn");
    change(nmcli, {QStringLiteral("connection"), QStringLiteral("import"), QStringLiteral("type"), type, QStringLiteral("file"), path}, [this] {
        readVpns();
    });
}

QVariantMap Machine::usage() const
{
    QFile file(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/waveos/usage.json"));
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QJsonDocument::fromJson(file.readAll()).object().toVariantMap();
}

// Startup Disk.

QVariantList Machine::startupDisks() const
{
    return m_startupDisks;
}

void Machine::readStartupDisks()
{
    run(QStringLiteral("pkexec"), {QStringLiteral("/usr/libexec/waveos-startup-disks")}, [this](bool ok, const QString &out) {
        QVariantList list;
        if (ok) {
            for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                const bool isDefault = line.startsWith(QLatin1Char('*'));
                list.append(QVariantMap{{QStringLiteral("name"), isDefault ? line.mid(1) : line}, {QStringLiteral("isDefault"), isDefault}});
            }
        }
        m_startupDisks = list;
        Q_EMIT startupDisksChanged();
    });
}

void Machine::setStartupDisk(const QString &name)
{
    change(QStringLiteral("pkexec"), {QStringLiteral("/usr/libexec/waveos-startup-disk"), QStringLiteral("default"), name}, [this] {
        readStartupDisks();
    });
}

void Machine::restartInto(const QString &name)
{
    change(QStringLiteral("pkexec"), {QStringLiteral("/usr/libexec/waveos-startup-disk"), QStringLiteral("once"), name}, [] {});
}

// Transfer or Reset.

QString Machine::resetSettings()
{
    // What sets this account's desktop: WaveOS's own settings and the desktop's it uses. The
    // documents, pictures and everything else in the home folder stay as they are.
    static const QStringList files = {
        QStringLiteral("waveos"), QStringLiteral("waveosshellrc"), QStringLiteral("kdeglobals"), QStringLiteral("kwinrc"),
        QStringLiteral("kglobalshortcutsrc"), QStringLiteral("kcminputrc"), QStringLiteral("kxkbrc"), QStringLiteral("plasmanotifyrc"),
        QStringLiteral("powerdevilrc"), QStringLiteral("kscreenlockerrc"), QStringLiteral("baloofilerc"), QStringLiteral("plasma-localerc"),
        QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"), QStringLiteral("plasmashellrc"), QStringLiteral("kactivitymanagerdrc"),
        QStringLiteral("ksmserverrc"), QStringLiteral("gtk-3.0"), QStringLiteral("gtk-4.0"),
    };
    const QString config = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation);
    const QString kept = config + QStringLiteral("/waveos-reset-") + QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"));
    QDir().mkpath(kept);
    for (const QString &name : files) {
        const QString path = config + QLatin1Char('/') + name;
        if (QFileInfo::exists(path)) {
            QDir().rename(path, kept + QLatin1Char('/') + name);
        }
    }
    // Logged out at once, so that nothing running writes the old settings back.
    QProcess::startDetached(QStringLiteral("qdbus6"), {QStringLiteral("org.kde.Shutdown"), QStringLiteral("/Shutdown"), QStringLiteral("org.kde.Shutdown.logout")});
    return kept;
}

// The keyboard's backlight.

namespace
{
QDBusMessage keyboardLightCall(const QString &method, const QVariantList &arguments = {})
{
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.UPower"), QStringLiteral("/org/freedesktop/UPower/KbdBacklight"),
                                                          QStringLiteral("org.freedesktop.UPower.KbdBacklight"), method);
    message.setArguments(arguments);
    return QDBusConnection::systemBus().call(message, QDBus::Block, 2000);
}
}

int Machine::keyboardLight() const
{
    return m_keyboardLight;
}

int Machine::keyboardLightMax() const
{
    return m_keyboardLightMax;
}

void Machine::readKeyboardLight()
{
    const QDBusMessage most = keyboardLightCall(QStringLiteral("GetMaxBrightness"));
    const QDBusMessage now = keyboardLightCall(QStringLiteral("GetBrightness"));
    m_keyboardLightMax = most.type() == QDBusMessage::ReplyMessage && !most.arguments().isEmpty() ? most.arguments().constFirst().toInt() : 0;
    m_keyboardLight = now.type() == QDBusMessage::ReplyMessage && !now.arguments().isEmpty() ? now.arguments().constFirst().toInt() : 0;
    Q_EMIT keyboardLightChanged();
}

void Machine::setKeyboardLight(int brightness)
{
    m_keyboardLight = qBound(0, brightness, m_keyboardLightMax);
    keyboardLightCall(QStringLiteral("SetBrightness"), {m_keyboardLight});
    Q_EMIT keyboardLightChanged();
}
