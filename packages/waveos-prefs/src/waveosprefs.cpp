#include "waveosprefs.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QStandardPaths>
#include <QTime>

QString WaveOSPrefs::filePath()
{
    return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation)
        + QStringLiteral("/waveos/prefs.json");
}

WaveOSPrefs::WaveOSPrefs(QObject *parent)
    : QObject(parent)
{
    m_reloadTimer.setSingleShot(true);
    m_reloadTimer.setInterval(120);
    connect(&m_reloadTimer, &QTimer::timeout, this, &WaveOSPrefs::reload);
    load();
    const QString path = filePath();
    const QFileInfo fi(path);
    m_watcher.addPath(fi.absolutePath());
    if (fi.exists())
        m_watcher.addPath(path);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this](const QString &) {
        if (!m_watcher.files().contains(filePath()) && QFileInfo::exists(filePath()))
            m_watcher.addPath(filePath());
        scheduleReload();
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &) {
        if (!m_watcher.files().contains(filePath()) && QFileInfo::exists(filePath()))
            m_watcher.addPath(filePath());
        scheduleReload();
    });
}

void WaveOSPrefs::scheduleReload()
{
    m_reloadTimer.start();
}

QJsonObject WaveOSPrefs::toJson() const
{
    QJsonObject o;
    o[QStringLiteral("themeMode")] = m_themeMode;
    o[QStringLiteral("accentName")] = m_accentName;
    o[QStringLiteral("wallpaper")] = m_wallpaper;
    o[QStringLiteral("reducedTransparency")] = m_reducedTransparency;
    o[QStringLiteral("reducedMotion")] = m_reducedMotion;
    o[QStringLiteral("brightness")] = m_brightness;
    o[QStringLiteral("dnd")] = m_dnd;
    o[QStringLiteral("bannerTimeoutMs")] = m_bannerTimeoutMs;
    o[QStringLiteral("dockSize")] = m_dockSize;
    o[QStringLiteral("dockMagnification")] = m_dockMagnification;
    o[QStringLiteral("dockMagnifyAmount")] = m_dockMagnifyAmount;
    o[QStringLiteral("dockPosition")] = m_dockPosition;
    o[QStringLiteral("dockShowIndicators")] = m_dockShowIndicators;
    o[QStringLiteral("dockAnimateLaunch")] = m_dockAnimateLaunch;
    o[QStringLiteral("dockShowFolders")] = m_dockShowFolders;
    o[QStringLiteral("menuClock24h")] = m_menuClock24h;
    o[QStringLiteral("menuShowDate")] = m_menuShowDate;
    o[QStringLiteral("menuShowWeekday")] = m_menuShowWeekday;
    o[QStringLiteral("menuShowSearch")] = m_menuShowSearch;
    o[QStringLiteral("menuShowVolume")] = m_menuShowVolume;
    o[QStringLiteral("menuShowNetwork")] = m_menuShowNetwork;
    return o;
}

void WaveOSPrefs::load()
{
    QFile f(filePath());
    if (!f.open(QIODevice::ReadOnly)) {
        // Publish defaults so other components can read them too.
        if (!m_loading) {
            m_loading = true;
            save();
            m_loading = false;
        }
        return;
    }
    const QByteArray bytes = f.readAll();
    m_lastWritten = bytes;
    const QJsonObject o = QJsonDocument::fromJson(bytes).object();
    m_loading = true;
    applyJson(o);
    m_loading = false;
}

void WaveOSPrefs::reload()
{
    QFile f(filePath());
    if (!f.open(QIODevice::ReadOnly))
        return;
    const QByteArray bytes = f.readAll();
    if (bytes == m_lastWritten)
        return;
    const QJsonObject o = QJsonDocument::fromJson(bytes).object();
    if (o.isEmpty())
        return;
    m_lastWritten = bytes;
    m_loading = true;
    applyJson(o);
    m_loading = false;
}

void WaveOSPrefs::applyJson(const QJsonObject &o)
{
    const QString oldTheme = m_themeMode;

    if (o.contains(QStringLiteral("themeMode"))) {
        const QString v = o.value(QStringLiteral("themeMode")).toString(QStringLiteral("light"));
        if (v != m_themeMode && (v == QLatin1String("light") || v == QLatin1String("dark") || v == QLatin1String("auto"))) {
            m_themeMode = v;
            emit themeModeChanged();
        }
    }
    if (o.contains(QStringLiteral("accentName"))) {
        const QString v = o.value(QStringLiteral("accentName")).toString(m_accentName);
        if (v != m_accentName) { m_accentName = v; emit accentNameChanged(); }
    }
    if (o.contains(QStringLiteral("wallpaper"))) {
        const QString v = o.value(QStringLiteral("wallpaper")).toString(m_wallpaper);
        if (v != m_wallpaper) { m_wallpaper = v; emit wallpaperChanged(); }
    }
    if (o.contains(QStringLiteral("reducedTransparency"))) {
        const bool v = o.value(QStringLiteral("reducedTransparency")).toBool(m_reducedTransparency);
        if (v != m_reducedTransparency) { m_reducedTransparency = v; emit reducedTransparencyChanged(); }
    }
    if (o.contains(QStringLiteral("reducedMotion"))) {
        const bool v = o.value(QStringLiteral("reducedMotion")).toBool(m_reducedMotion);
        if (v != m_reducedMotion) { m_reducedMotion = v; emit reducedMotionChanged(); }
    }
    if (o.contains(QStringLiteral("brightness"))) {
        const double v = qBound(0.15, o.value(QStringLiteral("brightness")).toDouble(m_brightness), 1.0);
        if (!qFuzzyCompare(v, m_brightness)) { m_brightness = v; emit brightnessChanged(); }
    }
    if (o.contains(QStringLiteral("dnd"))) {
        const bool v = o.value(QStringLiteral("dnd")).toBool(m_dnd);
        if (v != m_dnd) { m_dnd = v; emit dndChanged(); }
    }
    if (o.contains(QStringLiteral("bannerTimeoutMs"))) {
        const int v = qBound(1500, o.value(QStringLiteral("bannerTimeoutMs")).toInt(m_bannerTimeoutMs), 30000);
        if (v != m_bannerTimeoutMs) { m_bannerTimeoutMs = v; emit bannerTimeoutMsChanged(); }
    }
    if (o.contains(QStringLiteral("dockSize"))) {
        const int v = qBound(36, o.value(QStringLiteral("dockSize")).toInt(m_dockSize), 68);
        if (v != m_dockSize) { m_dockSize = v; emit dockSizeChanged(); }
    }
    if (o.contains(QStringLiteral("dockMagnification"))) {
        const bool v = o.value(QStringLiteral("dockMagnification")).toBool(m_dockMagnification);
        if (v != m_dockMagnification) { m_dockMagnification = v; emit dockMagnificationChanged(); }
    }
    if (o.contains(QStringLiteral("dockMagnifyAmount"))) {
        const double v = qBound(0.0, o.value(QStringLiteral("dockMagnifyAmount")).toDouble(m_dockMagnifyAmount), 0.6);
        if (!qFuzzyCompare(v + 0.0001, m_dockMagnifyAmount + 0.0001)) { m_dockMagnifyAmount = v; emit dockMagnifyAmountChanged(); }
    }
    if (o.contains(QStringLiteral("dockPosition"))) {
        const QString v = o.value(QStringLiteral("dockPosition")).toString(m_dockPosition);
        if ((v == QLatin1String("bottom") || v == QLatin1String("left") || v == QLatin1String("right")) && v != m_dockPosition) {
            m_dockPosition = v; emit dockPositionChanged();
        }
    }
    if (o.contains(QStringLiteral("dockShowIndicators"))) {
        const bool v = o.value(QStringLiteral("dockShowIndicators")).toBool(m_dockShowIndicators);
        if (v != m_dockShowIndicators) { m_dockShowIndicators = v; emit dockShowIndicatorsChanged(); }
    }
    if (o.contains(QStringLiteral("dockAnimateLaunch"))) {
        const bool v = o.value(QStringLiteral("dockAnimateLaunch")).toBool(m_dockAnimateLaunch);
        if (v != m_dockAnimateLaunch) { m_dockAnimateLaunch = v; emit dockAnimateLaunchChanged(); }
    }
    if (o.contains(QStringLiteral("dockShowFolders"))) {
        const bool v = o.value(QStringLiteral("dockShowFolders")).toBool(m_dockShowFolders);
        if (v != m_dockShowFolders) { m_dockShowFolders = v; emit dockShowFoldersChanged(); }
    }
    if (o.contains(QStringLiteral("menuClock24h"))) {
        const bool v = o.value(QStringLiteral("menuClock24h")).toBool(m_menuClock24h);
        if (v != m_menuClock24h) { m_menuClock24h = v; emit menuClock24hChanged(); }
    }
    if (o.contains(QStringLiteral("menuShowDate"))) {
        const bool v = o.value(QStringLiteral("menuShowDate")).toBool(m_menuShowDate);
        if (v != m_menuShowDate) { m_menuShowDate = v; emit menuShowDateChanged(); }
    }
    if (o.contains(QStringLiteral("menuShowWeekday"))) {
        const bool v = o.value(QStringLiteral("menuShowWeekday")).toBool(m_menuShowWeekday);
        if (v != m_menuShowWeekday) { m_menuShowWeekday = v; emit menuShowWeekdayChanged(); }
    }
    if (o.contains(QStringLiteral("menuShowSearch"))) {
        const bool v = o.value(QStringLiteral("menuShowSearch")).toBool(m_menuShowSearch);
        if (v != m_menuShowSearch) { m_menuShowSearch = v; emit menuShowSearchChanged(); }
    }
    if (o.contains(QStringLiteral("menuShowVolume"))) {
        const bool v = o.value(QStringLiteral("menuShowVolume")).toBool(m_menuShowVolume);
        if (v != m_menuShowVolume) { m_menuShowVolume = v; emit menuShowVolumeChanged(); }
    }
    if (o.contains(QStringLiteral("menuShowNetwork"))) {
        const bool v = o.value(QStringLiteral("menuShowNetwork")).toBool(m_menuShowNetwork);
        if (v != m_menuShowNetwork) { m_menuShowNetwork = v; emit menuShowNetworkChanged(); }
    }

    if (m_themeMode != oldTheme)
        applySystemTheme();
}

void WaveOSPrefs::save()
{
    const QString path = filePath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    const QByteArray bytes = QJsonDocument(toJson()).toJson(QJsonDocument::Indented);
    if (bytes == m_lastWritten && QFileInfo::exists(path))
        return;
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return;
    f.write(bytes);
    f.close();
    m_lastWritten = bytes;
    if (!m_watcher.files().contains(path) && QFileInfo::exists(path))
        m_watcher.addPath(path);
}

void WaveOSPrefs::applySystemTheme()
{
    // Keep GTK / portal apps in step with the shell appearance. Auto mode
    // follows a dark 19:00-07:00 schedule.
    bool dark = m_themeMode == QLatin1String("dark");
    if (m_themeMode == QLatin1String("auto")) {
        const int h = QTime::currentTime().hour();
        dark = h >= 19 || h < 7;
    }
    QProcess::startDetached(QStringLiteral("gsettings"),
                            {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.interface"),
                             QStringLiteral("color-scheme"), dark ? QStringLiteral("prefer-dark") : QStringLiteral("default")});
    QProcess::startDetached(QStringLiteral("gsettings"),
                            {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.interface"),
                             QStringLiteral("gtk-theme"), dark ? QStringLiteral("Yaru-dark") : QStringLiteral("Yaru")});
}

void WaveOSPrefs::reset()
{
    m_themeMode = QStringLiteral("light");
    m_accentName = QStringLiteral("blue");
    m_wallpaper = QStringLiteral("golden-gate");
    m_reducedTransparency = false;
    m_reducedMotion = false;
    m_brightness = 1.0;
    m_dnd = false;
    m_bannerTimeoutMs = 5000;
    m_dockSize = 52;
    m_dockMagnification = true;
    m_dockMagnifyAmount = 0.34;
    m_dockPosition = QStringLiteral("bottom");
    m_dockShowIndicators = true;
    m_dockAnimateLaunch = true;
    m_dockShowFolders = true;
    m_menuClock24h = false;
    m_menuShowDate = false;
    m_menuShowWeekday = true;
    m_menuShowSearch = true;
    m_menuShowVolume = true;
    m_menuShowNetwork = true;
    save();
    applySystemTheme();
    emit themeModeChanged();
    emit accentNameChanged();
    emit wallpaperChanged();
    emit reducedTransparencyChanged();
    emit reducedMotionChanged();
    emit brightnessChanged();
    emit dndChanged();
    emit bannerTimeoutMsChanged();
    emit dockSizeChanged();
    emit dockMagnificationChanged();
    emit dockMagnifyAmountChanged();
    emit dockPositionChanged();
    emit dockShowIndicatorsChanged();
    emit dockAnimateLaunchChanged();
    emit dockShowFoldersChanged();
    emit menuClock24hChanged();
    emit menuShowDateChanged();
    emit menuShowWeekdayChanged();
    emit menuShowSearchChanged();
    emit menuShowVolumeChanged();
    emit menuShowNetworkChanged();
}

void WaveOSPrefs::setThemeMode(const QString &v)
{
    if (v == m_themeMode || (v != QLatin1String("light") && v != QLatin1String("dark") && v != QLatin1String("auto")))
        return;
    m_themeMode = v;
    save();
    applySystemTheme();
    emit themeModeChanged();
}

void WaveOSPrefs::setBrightness(double v)
{
    v = qBound(0.15, v, 1.0);
    if (qFuzzyCompare(v, m_brightness))
        return;
    m_brightness = v;
    save();
    emit brightnessChanged();
}

void WaveOSPrefs::setBannerTimeoutMs(int v)
{
    v = qBound(1500, v, 30000);
    if (v == m_bannerTimeoutMs)
        return;
    m_bannerTimeoutMs = v;
    save();
    emit bannerTimeoutMsChanged();
}

void WaveOSPrefs::setDockSize(int v)
{
    v = qBound(36, v, 68);
    if (v == m_dockSize)
        return;
    m_dockSize = v;
    save();
    emit dockSizeChanged();
}

void WaveOSPrefs::setDockMagnifyAmount(double v)
{
    v = qBound(0.0, v, 0.6);
    if (qFuzzyCompare(v + 0.0001, m_dockMagnifyAmount + 0.0001))
        return;
    m_dockMagnifyAmount = v;
    save();
    emit dockMagnifyAmountChanged();
}

#define WAVEOS_PREF_SETTER(Ret, Name, Member, Sig) \
    void WaveOSPrefs::set##Name(Ret v) { \
        if (Member == v) return; \
        Member = v; \
        save(); \
        emit Sig(); \
    }

WAVEOS_PREF_SETTER(QString, AccentName, m_accentName, accentNameChanged)
WAVEOS_PREF_SETTER(QString, Wallpaper, m_wallpaper, wallpaperChanged)
WAVEOS_PREF_SETTER(bool, ReducedTransparency, m_reducedTransparency, reducedTransparencyChanged)
WAVEOS_PREF_SETTER(bool, ReducedMotion, m_reducedMotion, reducedMotionChanged)
WAVEOS_PREF_SETTER(bool, Dnd, m_dnd, dndChanged)
WAVEOS_PREF_SETTER(bool, DockMagnification, m_dockMagnification, dockMagnificationChanged)
WAVEOS_PREF_SETTER(QString, DockPosition, m_dockPosition, dockPositionChanged)
WAVEOS_PREF_SETTER(bool, DockShowIndicators, m_dockShowIndicators, dockShowIndicatorsChanged)
WAVEOS_PREF_SETTER(bool, DockAnimateLaunch, m_dockAnimateLaunch, dockAnimateLaunchChanged)
WAVEOS_PREF_SETTER(bool, DockShowFolders, m_dockShowFolders, dockShowFoldersChanged)
WAVEOS_PREF_SETTER(bool, MenuClock24h, m_menuClock24h, menuClock24hChanged)
WAVEOS_PREF_SETTER(bool, MenuShowDate, m_menuShowDate, menuShowDateChanged)
WAVEOS_PREF_SETTER(bool, MenuShowWeekday, m_menuShowWeekday, menuShowWeekdayChanged)
WAVEOS_PREF_SETTER(bool, MenuShowSearch, m_menuShowSearch, menuShowSearchChanged)
WAVEOS_PREF_SETTER(bool, MenuShowVolume, m_menuShowVolume, menuShowVolumeChanged)
WAVEOS_PREF_SETTER(bool, MenuShowNetwork, m_menuShowNetwork, menuShowNetworkChanged)

#undef WAVEOS_PREF_SETTER
