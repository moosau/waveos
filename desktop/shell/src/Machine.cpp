#include "SystemFacts.h"
#include <QSysInfo>
#include "Machine.h"

#include "VolumeOsd.h"

#include <KConfigGroup>
#include <KGlobalAccel>
#include <KWindowEffects>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QStyleHints>
#include <QAction>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QtConcurrent/QtConcurrentRun>
#include <QRegularExpression>
#include <QScreen>
#include <QStandardPaths>

#include <csignal>
#include <pwd.h>
#include <unistd.h>

namespace
{
// The system's own tools and services, and what each is used for here.
const QString settingsApp = QStringLiteral("waveos-settings");
const QString audio = QStringLiteral("wpctl");
const QString audioOutput = QStringLiteral("@DEFAULT_AUDIO_SINK@");
// PipeWire's PulseAudio service, which lists the outputs as JSON and sets the default by
// name, as Settings' Sound does (settings/src/Sound.cpp).
const QString pulse = QStringLiteral("pactl");
const QString power = QStringLiteral("systemctl");
// Gives the terminal the system's light or dark (windows/konsole/waveos-terminal-look).
const QString terminalLook = QStringLiteral("waveos-terminal-look");

struct Service {
    QString name;
    QString path;
    QString interface;
};
const Service screenLock{QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("/ScreenSaver"), QStringLiteral("org.freedesktop.ScreenSaver")};
// Asks "are you sure" before ending the session, and then ends it.
const Service leaving{QStringLiteral("org.kde.LogoutPrompt"), QStringLiteral("/LogoutPrompt"), QStringLiteral("org.kde.LogoutPrompt")};

// Where the desktop keeps the picture it is showing, and the key it is under.
const QString desktopSettings = QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc");
const QString pictureKey = QStringLiteral("Image=");
const QString fileScheme = QStringLiteral("file://");
// The picture is judged on a small copy of it: this size, its top rows being what lies
// under the menu bar, and it counts as light above this brightness (0 to 1): the
// brightness at which dark text on it is easier to read than white.
const QSize judgedSize(64, 36);
const int judgedRows = 2;
const qreal brightAbove = 0.5;

// How often the status shown in the menu bar is read again, and how long a tool is given.
const int refreshInterval = 3000;
const int toolTimeout = 1500;

void ask(const Service &service, const QString &method)
{
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(service.name, service.path, service.interface, method));
}

// The picture on the desktop, as a file.
QString wallpaperFile()
{
    QFile settings(QStandardPaths::locate(QStandardPaths::GenericConfigLocation, desktopSettings));
    if (!settings.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    const QStringList lines = QString::fromUtf8(settings.readAll()).split(QLatin1Char('\n'));
    for (const QString &line : lines) {
        if (!line.startsWith(pictureKey)) {
            continue;
        }
        const QString picture = line.mid(pictureKey.size()).remove(fileScheme);
        if (!QFileInfo(picture).isDir()) {
            return picture;
        }
        // A wallpaper with several sizes: any of them does for judging its brightness.
        const QFileInfoList sizes = QDir(picture + QStringLiteral("/contents/images")).entryInfoList(QDir::Files);
        return sizes.isEmpty() ? QString() : sizes.constFirst().absoluteFilePath();
    }
    return {};
}

bool brightAlongTop(const QString &file)
{
    QImageReader reader(file);
    const QImage picture = reader.read();
    if (picture.isNull()) {
        return false;
    }
    // The desktop crops the picture to fill the screen, centred. Judge the part that is
    // actually shown behind the bar, not the whole picture squashed into the sample size.
    const QSize screen = QGuiApplication::primaryScreen() ? QGuiApplication::primaryScreen()->geometry().size()
                                                          : QSize(16, 10);
    const qreal screenAspect = qreal(screen.width()) / qMax(1, screen.height());
    const qreal pictureAspect = qreal(picture.width()) / qMax(1, picture.height());
    QRect visible(0, 0, picture.width(), picture.height());
    if (pictureAspect > screenAspect) {
        const int width = qRound(picture.height() * screenAspect);
        visible = QRect((picture.width() - width) / 2, 0, width, picture.height());
    } else if (pictureAspect < screenAspect) {
        const int height = qRound(picture.width() / screenAspect);
        visible = QRect(0, (picture.height() - height) / 2, picture.width(), height);
    }
    const QImage shown = picture.copy(visible).scaled(judgedSize, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    qreal sum = 0;
    for (int y = 0; y < judgedRows; ++y) {
        for (int x = 0; x < shown.width(); ++x) {
            sum += qGray(shown.pixel(x, y)) / 255.0;
        }
    }
    return sum / (judgedRows * shown.width()) > brightAbove;
}

// What kind of output it is, for its sign in Control Center: by the bus it is on and the
// port it plays through.
QString outputKind(const QJsonObject &device)
{
    const QJsonObject props = device.value(QStringLiteral("properties")).toObject();
    const QString where = (device.value(QStringLiteral("name")).toString() + QLatin1Char(' ')
                           + device.value(QStringLiteral("active_port")).toString() + QLatin1Char(' ')
                           + props.value(QStringLiteral("device.form_factor")).toString()).toLower();
    if (props.value(QStringLiteral("device.bus")).toString() == QLatin1String("bluetooth")
        || props.value(QStringLiteral("device.api")).toString() == QLatin1String("bluez5")) {
        return QStringLiteral("bluetooth");
    }
    if (where.contains(QLatin1String("headphone")) || where.contains(QLatin1String("headset"))) {
        return QStringLiteral("headphones");
    }
    if (where.contains(QLatin1String("hdmi")) || where.contains(QLatin1String("displayport"))) {
        return QStringLiteral("display");
    }
    if (props.value(QStringLiteral("device.bus")).toString() == QLatin1String("usb")) {
        return QStringLiteral("usb");
    }
    return QStringLiteral("speaker");
}

QString output(const QString &program, const QStringList &arguments)
{
    QProcess process;
    process.start(program, arguments);
    if (!process.waitForFinished(toolTimeout)) {
        process.kill();
        return {};
    }
    return QString::fromUtf8(process.readAllStandardOutput()).trimmed();
}
}

Machine::Machine(QObject *parent)
    : QObject(parent)
{
    silenceKdeVolumeOsd();
    // The terminal cannot follow the system's appearance by itself: it is told, now and
    // whenever the appearance changes, by Settings or by the time of day.
    const auto followAppearance = [](Qt::ColorScheme scheme) {
        QProcess::startDetached(terminalLook, {scheme == Qt::ColorScheme::Dark ? QStringLiteral("dark") : QStringLiteral("light")});
    };
    connect(QGuiApplication::styleHints(), &QStyleHints::colorSchemeChanged, this, followAppearance);
    followAppearance(QGuiApplication::styleHints()->colorScheme());
    // Volume keys used to belong to the service just unloaded. Take them, and change the
    // volume here, so they still work without that service drawing its own bubble. The
    // key is given outright each time (NoAutoloading): asked for only as a default, KDE
    // keeps what it stored instead, and it had stored nothing for these, from when the
    // key was still taken by that service, so the keys did nothing.
    auto bind = [this](const QString &name, const QString &text, QKeySequence key, void (Machine::*slot)()) {
        auto *action = new QAction(text, this);
        action->setObjectName(name);
        KGlobalAccel::stealShortcutSystemwide(key);
        KGlobalAccel::self()->setDefaultShortcut(action, {key}, KGlobalAccel::NoAutoloading);
        KGlobalAccel::self()->setShortcut(action, {key}, KGlobalAccel::NoAutoloading);
        connect(action, &QAction::triggered, this, [this, slot] { (this->*slot)(); });
    };
    bind(QStringLiteral("waveos-volume-up"), QStringLiteral("Increase Volume"), Qt::Key_VolumeUp, &Machine::raiseVolume);
    bind(QStringLiteral("waveos-volume-down"), QStringLiteral("Decrease Volume"), Qt::Key_VolumeDown, &Machine::lowerVolume);
    bind(QStringLiteral("waveos-volume-mute"), QStringLiteral("Mute"), Qt::Key_VolumeMute, &Machine::toggleMute);
    // The system menu's keys, as its entries show them (MenuBar.qml): WaveOS writes them
    // with Ctrl where the design reference shows its Command key. Two cannot be had that
    // way. Force Quit would be Ctrl+Alt+Shift+Esc, but that is the system's Secure
    // Attention Key, which systemd-logind takes before anything else sees it and answers
    // with the login screen; so it is Ctrl+Alt+Esc, and does what Force Quit does: it
    // opens the Force Quit Applications window (ForceQuit.qml). Lock Screen is Ctrl+Alt+Q
    // in place of the design reference's combination, which would be Control twice.
    // Meta+L, KDE's own key for locking, still locks as well.
    bind(QStringLiteral("waveos-force-quit"), QStringLiteral("Force Quit Applications"),
         Qt::CTRL | Qt::ALT | Qt::Key_Escape, &Machine::forceQuitWanted);
    bind(QStringLiteral("waveos-lock"), QStringLiteral("Lock Screen"), Qt::CTRL | Qt::ALT | Qt::Key_Q, &Machine::lock);
    bind(QStringLiteral("waveos-log-out"), QStringLiteral("Log Out"), Qt::CTRL | Qt::SHIFT | Qt::Key_Q, &Machine::logOut);

    m_refresh.setInterval(refreshInterval);
    connect(&m_refresh, &QTimer::timeout, this, &Machine::readStatus);
    m_refresh.start();
    readStatus();
}

void Machine::readStatus()
{
    if (m_reading) return;
    m_reading = true;
    const auto revision = m_audioRevision;
    QtConcurrent::run([] { return output(audio, {QStringLiteral("get-volume"), audioOutput}); })
        .then(this, [this, revision](const QString &sound) {
            m_reading = false;
            if (revision != m_audioRevision) return;
            const auto level = QRegularExpression(QStringLiteral("([0-9.]+)")).match(sound);
            const qreal volume = level.hasMatch() ? level.captured(1).toDouble() : 0;
            const bool muted = sound.contains(QStringLiteral("MUTED"));

            const QString wallpaper = wallpaperFile();
            const bool wallpaperBright = wallpaper == m_wallpaper ? m_wallpaperBright : brightAlongTop(wallpaper);
            m_wallpaper = wallpaper;

            if (volume != m_volume || muted != m_muted || wallpaperBright != m_wallpaperBright) {
                m_wallpaperBright = wallpaperBright;
                m_volume = volume;
                m_muted = muted;
                Q_EMIT statusChanged();
            }
        });
}

qreal Machine::volume() const
{
    return m_volume;
}

bool Machine::muted() const
{
    return m_muted;
}

bool Machine::wallpaperBright() const
{
    return m_wallpaperBright;
}

QVariantList Machine::outputs() const
{
    return m_outputs;
}

QString Machine::currentOutput() const
{
    return m_output;
}

void Machine::readOutputs()
{
    // Both lists at once, in the background, so that opening Sound never waits on them.
    auto *list = new QProcess(this);
    connect(list, &QProcess::finished, this, [this, list] {
        list->deleteLater();
        QVariantList outputs;
        const QJsonArray devices = QJsonDocument::fromJson(list->readAllStandardOutput()).array();
        for (const QJsonValue &value : devices) {
            const QJsonObject device = value.toObject();
            const QString name = device.value(QStringLiteral("name")).toString();
            QString description = device.value(QStringLiteral("description")).toString();
            outputs.append(QVariantMap{
                {QStringLiteral("name"), name},
                {QStringLiteral("description"), description.isEmpty() ? name : description},
                {QStringLiteral("kind"), outputKind(device)},
            });
        }
        if (outputs != m_outputs) {
            m_outputs = outputs;
            Q_EMIT outputsChanged();
        }
    });
    list->start(pulse, {QStringLiteral("-f"), QStringLiteral("json"), QStringLiteral("list"), QStringLiteral("sinks")});

    auto *chosen = new QProcess(this);
    connect(chosen, &QProcess::finished, this, [this, chosen] {
        chosen->deleteLater();
        const QString name = QString::fromUtf8(chosen->readAllStandardOutput()).trimmed();
        if (name != m_output) {
            ++m_audioRevision;
            m_output = name;
            Q_EMIT outputsChanged();
        }
    });
    chosen->start(pulse, {QStringLiteral("get-default-sink")});
}

void Machine::setOutput(const QString &name)
{
    if (name.isEmpty() || name == m_output) {
        return;
    }
    // Shown chosen at once; the volume is then the new output's.
    ++m_audioRevision;
    m_output = name;
    Q_EMIT outputsChanged();
    auto *set = new QProcess(this);
    connect(set, &QProcess::finished, this, [this, set] {
        set->deleteLater();
        readStatus();
    });
    set->start(pulse, {QStringLiteral("set-default-sink"), name});
}

void Machine::setVolume(qreal volume)
{
    volume = qBound(0.0, volume, 1.0);
    if (qFuzzyCompare(volume, m_volume)) {
        return;
    }
    ++m_audioRevision;
    m_volume = volume;
    QProcess::startDetached(audio, {QStringLiteral("set-volume"), audioOutput, QString::number(volume, 'f', 2)});
    Q_EMIT statusChanged();
}

void Machine::raiseVolume()
{
    setVolume(m_volume + 0.05);
    volumeFeedback();
}

void Machine::lowerVolume()
{
    setVolume(m_volume - 0.05);
    volumeFeedback();
}

void Machine::volumeFeedback() const
{
    // Settings > Sound's "Play feedback when volume is changed", off unless it is turned on.
    KSharedConfigPtr prefs = KSharedConfig::openConfig(QStringLiteral("waveosshellrc"));
    prefs->reparseConfiguration();
    if (m_muted || !prefs->group(QStringLiteral("Sound")).readEntry("VolumeFeedback", false)) {
        return;
    }
    // The sound theme's own volume sound, or the one KDE's theme has, played as alerts are
    // (at the alert volume, through the device alerts play through).
    const QString theme = KSharedConfig::openConfig(QStringLiteral("kdeglobals"))->group(QStringLiteral("Sound")).readEntry("Theme", QStringLiteral("ocean"));
    for (const QString &each : {theme, QStringLiteral("ocean"), QStringLiteral("freedesktop")}) {
        const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("sounds/%1/stereo/audio-volume-change.oga").arg(each));
        if (!path.isEmpty()) {
            QProcess::startDetached(QStringLiteral("pw-play"), {QStringLiteral("--media-role"), QStringLiteral("Notification"), path});
            return;
        }
    }
}

void Machine::toggleMute()
{
    setMuted(!m_muted);
}

void Machine::setMuted(bool muted)
{
    if (muted == m_muted) {
        return;
    }
    ++m_audioRevision;
    m_muted = muted;
    QProcess::startDetached(audio, {QStringLiteral("set-mute"), audioOutput, muted ? QStringLiteral("1") : QStringLiteral("0")});
    Q_EMIT statusChanged();
}

void Machine::openSettings(const QString &pane)
{
    QProcess::startDetached(settingsApp, pane.isEmpty() ? QStringList() : QStringList{QStringLiteral("--pane"), pane});
}

QString Machine::fullName() const
{
    if (const passwd *me = getpwuid(getuid())) {
        const QString name = QString::fromLocal8Bit(me->pw_gecos).section(QLatin1Char(','), 0, 0).trimmed();
        return name.isEmpty() ? QString::fromLocal8Bit(me->pw_name) : name;
    }
    return qEnvironmentVariable("USER");
}

void Machine::forceQuit(int pid)
{
    // Never the shell itself, or anything not the account's own (kill refuses those).
    if (pid > 1 && pid != getpid()) {
        ::kill(pid, SIGKILL);
    }
}

void Machine::openStore()
{
    // WaveOS's own Store (store/); KDE's Discover only where it is not installed yet.
    if (!QProcess::startDetached(QStringLiteral("waveos-store"), {})) {
        QProcess::startDetached(QStringLiteral("plasma-discover"), {});
    }
}

void Machine::lock()
{
    ask(screenLock, QStringLiteral("Lock"));
}

void Machine::sleep()
{
    QProcess::startDetached(power, {QStringLiteral("suspend")});
}

void Machine::restart()
{
    ask(leaving, QStringLiteral("promptReboot"));
}

void Machine::shutDown()
{
    ask(leaving, QStringLiteral("promptShutDown"));
}

void Machine::logOut()
{
    ask(leaving, QStringLiteral("promptLogout"));
}

void Machine::blurBehind(QWindow *window, bool on)
{
    if (window) {
        KWindowEffects::enableBlurBehind(window, on);
    }
}

QVariantMap Machine::systemDetails() const
{
    return {
        {QStringLiteral("host"), QSysInfo::machineHostName()},
        {QStringLiteral("processor"), SystemFacts::processor()},
        {QStringLiteral("memory"), SystemFacts::memory()},
        {QStringLiteral("kernel"), QSysInfo::kernelVersion()},
        {QStringLiteral("release"), SystemFacts::systemVersion()},
    };
}
