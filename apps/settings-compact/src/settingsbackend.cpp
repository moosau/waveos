#include "settingsbackend.h"
#include "waveosprefs.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QProcess>
#include <QScreen>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTime>
#include <QUrl>

SettingsBackend::SettingsBackend(WaveOSPrefs *prefs, QObject *parent)
    : QObject(parent)
    , m_prefs(prefs)
{
    m_lastDark = dark();
    connect(m_prefs, &WaveOSPrefs::themeModeChanged, this, [this]() {
        const bool d = dark();
        if (d != m_lastDark) {
            m_lastDark = d;
            emit darkChanged();
        }
    });

    m_shell = new QDBusInterface(QStringLiteral("org.waveos.FallbackShell"), QStringLiteral("/waveos"),
                                 QStringLiteral("org.waveos.FallbackShell"), QDBusConnection::sessionBus(), this);

    m_stateTimer.setInterval(2000);
    connect(&m_stateTimer, &QTimer::timeout, this, &SettingsBackend::refreshSystemState);
    m_stateTimer.start();

    m_autoThemeTimer.setInterval(60000);
    connect(&m_autoThemeTimer, &QTimer::timeout, this, [this]() {
        const bool d = dark();
        if (d != m_lastDark) {
            m_lastDark = d;
            emit darkChanged();
        }
    });
    m_autoThemeTimer.start();

    QTimer::singleShot(150, this, &SettingsBackend::refreshSystemState);
    QTimer::singleShot(250, this, &SettingsBackend::refreshSystemInfo);
}

bool SettingsBackend::dark() const
{
    const QString mode = m_prefs->themeMode();
    if (mode == QLatin1String("dark"))
        return true;
    if (mode == QLatin1String("light"))
        return false;
    const int h = QTime::currentTime().hour();
    return h >= 19 || h < 7;
}

QString SettingsBackend::userName() const
{
    const QString env = qEnvironmentVariable("USER");
    return env.isEmpty() ? QDir::home().dirName() : env;
}

QString SettingsBackend::hostName() const
{
    return QSysInfo::machineHostName();
}

void SettingsBackend::callShell(const QString &method, const QVariantList &args) const
{
    if (!m_shell || !m_shell->isValid())
        return;
    QDBusMessage msg = QDBusMessage::createMethodCall(QStringLiteral("org.waveos.FallbackShell"), QStringLiteral("/waveos"),
                                                      QStringLiteral("org.waveos.FallbackShell"), method);
    msg.setArguments(args);
    QDBusConnection::sessionBus().asyncCall(msg);
}

QVariantMap SettingsBackend::shellState() const
{
    if (!m_shell || !m_shell->isValid())
        return {};
    const QDBusMessage reply = m_shell->call(QStringLiteral("systemState"));
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
        return {};
    const QVariant v = reply.arguments().at(0);
    if (v.metaType().id() == qMetaTypeId<QDBusArgument>())
        return qdbus_cast<QVariantMap>(v.value<QDBusArgument>());
    return v.toMap();
}

void SettingsBackend::refreshSystemState()
{
    const QVariantMap s = shellState();
    if (s.isEmpty())
        return;
    bool changed = false;
    const double vol = s.value(QStringLiteral("volume")).toDouble();
    const bool muted = s.value(QStringLiteral("muted")).toBool();
    if (!qFuzzyCompare(vol + 0.0001, m_volume + 0.0001)) { m_volume = vol; changed = true; }
    if (muted != m_muted) { m_muted = muted; changed = true; }
    const bool wifi = s.value(QStringLiteral("wifiEnabled")).toBool();
    if (wifi != m_wifiEnabled) { m_wifiEnabled = wifi; changed = true; }
    const QString netName = s.value(QStringLiteral("networkName")).toString();
    QString netType = s.value(QStringLiteral("networkType")).toString();
    if (netType.isEmpty())
        netType = QStringLiteral("none");
    if (netName != m_networkName) { m_networkName = netName; changed = true; }
    if (netType != m_networkType) { m_networkType = netType; changed = true; }
    const bool bt = s.value(QStringLiteral("bluetoothEnabled")).toBool();
    const bool btAvail = s.value(QStringLiteral("bluetoothAvailable")).toBool();
    if (bt != m_bluetoothEnabled) { m_bluetoothEnabled = bt; changed = true; }
    if (btAvail != m_bluetoothAvailable) { m_bluetoothAvailable = btAvail; changed = true; }

    if (changed)
        emit systemChanged();
}

void SettingsBackend::refreshSystemInfo()
{
    QVariantMap info;
    if (m_shell && m_shell->isValid()) {
        const QDBusMessage reply = m_shell->call(QStringLiteral("systemInfo"));
        if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
            const QVariant v = reply.arguments().at(0);
            if (v.metaType().id() == qMetaTypeId<QDBusArgument>())
                info = qdbus_cast<QVariantMap>(v.value<QDBusArgument>());
            else
                info = v.toMap();
        }
    }
    if (info.isEmpty()) {
        info[QStringLiteral("os")] = QSysInfo::prettyProductName();
        info[QStringLiteral("kernel")] = QSysInfo::kernelVersion();
        info[QStringLiteral("qt")] = QString::fromLatin1(qVersion());
    }
    info[QStringLiteral("hostname")] = hostName();
    info[QStringLiteral("user")] = userName();
    if (info != m_systemInfo) {
        m_systemInfo = info;
        emit systemInfoChanged();
    }

    QVariantMap scr;
    if (QScreen *screen = QGuiApplication::primaryScreen()) {
        const QRect g = screen->geometry();
        scr[QStringLiteral("name")] = screen->name();
        scr[QStringLiteral("resolution")] = QStringLiteral("%1 × %2").arg(g.width()).arg(g.height());
        scr[QStringLiteral("refreshRate")] = QString::number(screen->refreshRate(), 'f', 1) + QStringLiteral(" Hz");
        scr[QStringLiteral("scale")] = QString::number(screen->devicePixelRatio(), 'f', 1) + QStringLiteral("×");
        scr[QStringLiteral("physicalSizeMm")] = QStringLiteral("%1 × %2 mm")
            .arg(qRound(screen->physicalSize().width())).arg(qRound(screen->physicalSize().height()));
    }
    if (scr != m_screenInfo) {
        m_screenInfo = scr;
        emit screenInfoChanged();
    }
}

void SettingsBackend::setVolume(double v)
{
    v = qBound(0.0, v, 1.0);
    m_volume = v;
    callShell(QStringLiteral("applyVolume"), {v});
    emit systemChanged();
    QTimer::singleShot(250, this, &SettingsBackend::refreshSystemState);
}

void SettingsBackend::toggleMute()
{
    m_muted = !m_muted;
    callShell(QStringLiteral("muteToggle"));
    emit systemChanged();
    QTimer::singleShot(300, this, &SettingsBackend::refreshSystemState);
}

void SettingsBackend::setWifiEnabled(bool on)
{
    m_wifiEnabled = on;
    callShell(QStringLiteral("applyWifi"), {on});
    emit systemChanged();
    QTimer::singleShot(700, this, &SettingsBackend::refreshSystemState);
}

void SettingsBackend::setBluetoothEnabled(bool on)
{
    m_bluetoothEnabled = on;
    callShell(QStringLiteral("applyBluetooth"), {on});
    emit systemChanged();
    QTimer::singleShot(900, this, &SettingsBackend::refreshSystemState);
}

void SettingsBackend::sendTestNotification()
{
    QDBusMessage msg = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("/org/freedesktop/Notifications"),
        QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("Notify"));
    QVariantList args;
    args << QStringLiteral("WaveOS Settings") << uint(0) << QStringLiteral("preferences-system")
         << QStringLiteral("Test Notification")
         << QStringLiteral("Notifications are delivered by WaveOS Shell and kept in Notification Center.")
         << QStringList() << QVariantMap() << -1;
    msg.setArguments(args);
    QDBusConnection::sessionBus().asyncCall(msg);
}

void SettingsBackend::clearNotifications()
{
    callShell(QStringLiteral("clearAllNotifications"));
}

void SettingsBackend::checkUpdates()
{
    if (m_updatesProc)
        return;
    m_updatesChecking = true;
    m_updatesText = QStringLiteral("Checking for updates…");
    m_updatesList.clear();
    emit updatesChanged();

    auto *p = new QProcess(this);
    m_updatesProc = p;
    connect(p, &QProcess::errorOccurred, this, [this, p](QProcess::ProcessError) {
        if (m_updatesProc != p)
            return;
        m_updatesProc = nullptr;
        m_updatesChecking = false;
        m_updatesText = QStringLiteral("Could not check for updates");
        emit updatesChanged();
        p->deleteLater();
    });
    connect(p, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished), this,
            [this, p](int exitCode, QProcess::ExitStatus) {
        if (m_updatesProc != p)
            return;
        m_updatesProc = nullptr;
        m_updatesChecking = false;
        m_updatesList.clear();
        if (exitCode == 0) {
            const QString out = QString::fromUtf8(p->readAllStandardOutput());
            for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                const QString trimmed = line.trimmed();
                if (trimmed.isEmpty() || trimmed.startsWith(QLatin1String("Listing")))
                    continue;
                const QString pkg = trimmed.section(QLatin1Char('/'), 0, 0);
                const QString origin = trimmed.section(QLatin1Char(' '), 1, 1).section(QLatin1Char(' '), 0, 0);
                QVariantMap item;
                item[QStringLiteral("name")] = pkg;
                item[QStringLiteral("detail")] = trimmed.section(QLatin1Char(' '), 1).simplified();
                Q_UNUSED(origin);
                m_updatesList.append(item);
            }
            if (m_updatesList.isEmpty())
                m_updatesText = QStringLiteral("Your system is up to date");
            else
                m_updatesText = QStringLiteral("%1 package update%2 available via APT")
                    .arg(m_updatesList.size()).arg(m_updatesList.size() == 1 ? QString() : QStringLiteral("s"));
            while (m_updatesList.size() > 8)
                m_updatesList.removeLast();
        } else {
            m_updatesText = QStringLiteral("Could not check for updates");
        }
        emit updatesChanged();
        p->deleteLater();
    });
    p->start(QStringLiteral("apt"), {QStringLiteral("list"), QStringLiteral("--upgradable")});
}

QString SettingsBackend::wallpaperUrl(const QString &id) const
{
    const QString suffix = id == QLatin1String("golden-gate-dusk")
        ? QStringLiteral("wallpaper-golden-gate.jpg") : QStringLiteral("wallpaper-golden-gate.jpg");
    const QStringList candidates = {
        QStringLiteral("/usr/share/waveos-fallback/") + suffix,
        QStringLiteral("/usr/local/share/waveos-fallback/") + suffix,
        QDir::homePath() + QStringLiteral("/waveos/packages/waveos-fallback-shell/assets/") + suffix,
        QCoreApplication::applicationDirPath() + QStringLiteral("/../../../packages/waveos-fallback-shell/assets/") + suffix
    };
    for (const QString &c : candidates) {
        const QFileInfo fi(c);
        if (fi.exists())
            return QUrl::fromLocalFile(fi.canonicalFilePath()).toString();
    }
    return {};
}

QString SettingsBackend::currentWallpaperUrl() const
{
    return wallpaperUrl(m_prefs->wallpaper());
}

void SettingsBackend::showPane(const QString &id)
{
    m_initialPane = id;
    emit paneRequested(id);
    emit raiseRequested();
}
