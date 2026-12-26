#include "Design.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QTime>

#include <utility>

namespace
{
// WaveOS's accent presets, Light and Dark, matching KitTokens.accentPresets.
const QHash<QString, std::pair<QString, QString>> &accentPresets()
{
    static const QHash<QString, std::pair<QString, QString>> presets = {
        { QStringLiteral("blue"),     { QStringLiteral("#007AFF"), QStringLiteral("#0A84FF") } },
        { QStringLiteral("purple"),   { QStringLiteral("#AF52DE"), QStringLiteral("#BF5AF2") } },
        { QStringLiteral("pink"),     { QStringLiteral("#FF2D55"), QStringLiteral("#FF375F") } },
        { QStringLiteral("red"),      { QStringLiteral("#FF3B30"), QStringLiteral("#FF453A") } },
        { QStringLiteral("orange"),   { QStringLiteral("#FF9500"), QStringLiteral("#FF9F0A") } },
        { QStringLiteral("yellow"),   { QStringLiteral("#FFCC00"), QStringLiteral("#FFD60A") } },
        { QStringLiteral("green"),    { QStringLiteral("#28CD41"), QStringLiteral("#30D158") } },
        { QStringLiteral("graphite"), { QStringLiteral("#8E8E93"), QStringLiteral("#98989D") } },
    };
    return presets;
}
}

QString Design::prefsPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation)
        + QStringLiteral("/WaveOS/prefs.json");
}

bool Design::autoIsDark()
{
    // WaveOS's automatic appearance: dark from 19:00 to 07:00 local time.
    const int hour = QTime::currentTime().hour();
    return hour >= 19 || hour < 7;
}

QColor Design::presetAccent(const QString &name, bool dark)
{
    const auto &presets = accentPresets();
    const auto it = presets.constFind(name);
    const auto &pair = it != presets.constEnd() ? it.value() : presets.value(QStringLiteral("blue"));
    return QColor(dark ? pair.second : pair.first);
}

Design::Design(QObject *parent)
    : QObject(parent)
{
    // Start from the KDE settings so a machine without prefs.json behaves as before.
    m_dark = m_appearance.dark();
    m_accent = m_appearance.accent();

    connect(&m_appearance, &Appearance::darkChanged, this, [this] {
        if (!m_usePrefs) {
            sync(false);
        }
    });
    connect(&m_appearance, &Appearance::accentChanged, this, [this] {
        if (!m_usePrefs) {
            sync(false);
        }
    });
    connect(&m_appearance, &Appearance::scrollBarsChanged, this, &Design::scrollBarsChanged);
    connect(&m_appearance, &Appearance::sidebarIconSizeChanged, this, &Design::sidebarSizeChanged);

    // prefs.json is written by WaveOSPrefs or the Settings app, usually with a rename, so
    // watch the folder as well as the file and also poll quietly: a missed notification
    // then costs at most two seconds.
    m_reloadTimer.setSingleShot(true);
    m_reloadTimer.setInterval(120);
    connect(&m_reloadTimer, &QTimer::timeout, this, &Design::reloadPrefs);

    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this](const QString &) {
        ensureWatched();
        scheduleReload();
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &) {
        ensureWatched();
        scheduleReload();
    });

    m_pollTimer.setInterval(2000);
    connect(&m_pollTimer, &QTimer::timeout, this, &Design::reloadPrefs);
    m_pollTimer.start();

    // "auto" follows the clock; check often enough that the change at 07:00 and 19:00 is
    // noticed within half a minute.
    m_autoTimer.setInterval(30000);
    connect(&m_autoTimer, &QTimer::timeout, this, [this] {
        if (m_usePrefs && m_themeMode == QLatin1String("auto")) {
            sync(false);
        }
    });
    m_autoTimer.start();

    reloadPrefs();
    ensureWatched();
}

void Design::ensureWatched()
{
    const QString path = prefsPath();
    const QFileInfo fi(path);
    if (fi.exists() && !m_watcher.files().contains(fi.absoluteFilePath())) {
        m_watcher.addPath(fi.absoluteFilePath());
    }
    const QString dir = fi.absolutePath();
    if (QFileInfo::exists(dir) && !m_watcher.directories().contains(dir)) {
        m_watcher.addPath(dir);
    }
}

void Design::scheduleReload()
{
    m_reloadTimer.start();
}

void Design::reloadPrefs()
{
    const QString path = prefsPath();
    QFile file(path);
    const bool present = file.exists() && file.open(QIODevice::ReadOnly);
    const QByteArray bytes = present ? file.readAll() : QByteArray();

    if (!present) {
        if (m_prefsFilePresent || m_usePrefs) {
            m_prefsFilePresent = false;
            m_usePrefs = false;
            m_lastPrefsBytes.clear();
            m_themeMode = QStringLiteral("light");
            m_accentNameValue = QStringLiteral("blue");
            m_reducedMotionValue = false;
            m_reducedTransparencyValue = false;
        }
        ensureWatched();
        sync(false);
        return;
    }

    // A file with no readable JSON (caught mid-write) is left alone until it is whole.
    const QJsonObject o = QJsonDocument::fromJson(bytes).object();
    if (o.isEmpty()) {
        ensureWatched();
        sync(false);
        return;
    }
    if (m_usePrefs && bytes == m_lastPrefsBytes) {
        ensureWatched();
        return;
    }

    m_prefsFilePresent = true;
    m_lastPrefsBytes = bytes;
    m_usePrefs = true;

    const QString theme = o.value(QStringLiteral("themeMode")).toString(QStringLiteral("light"));
    m_themeMode = (theme == QLatin1String("dark") || theme == QLatin1String("auto"))
        ? theme : QStringLiteral("light");
    const QString accent = o.value(QStringLiteral("accentName")).toString(QStringLiteral("blue"));
    m_accentNameValue = accentPresets().contains(accent) ? accent : QStringLiteral("blue");
    m_reducedMotionValue = o.value(QStringLiteral("reducedMotion")).toBool(false);
    m_reducedTransparencyValue = o.value(QStringLiteral("reducedTransparency")).toBool(false);

    ensureWatched();
    sync(false);
}

void Design::sync(bool forceEmit)
{
    const bool oldDark = m_dark;
    const QColor oldAccent = m_accent;
    const QString oldAccentName = m_emittedAccentName;
    const bool oldReducedMotion = m_emittedReducedMotion;
    const bool oldReducedTransparency = m_emittedReducedTransparency;

    bool dark;
    QColor accent;
    if (m_usePrefs) {
        dark = m_themeMode == QLatin1String("dark")
            || (m_themeMode == QLatin1String("auto") && autoIsDark());
        accent = presetAccent(m_accentNameValue, dark);
    } else {
        dark = m_appearance.dark();
        accent = m_appearance.accent();
    }
    const QString name = m_usePrefs ? m_accentNameValue : QStringLiteral("blue");
    const bool reducedMotion = m_usePrefs && m_reducedMotionValue;
    const bool reducedTransparency = m_usePrefs && m_reducedTransparencyValue;

    m_dark = dark;
    m_accent = accent;
    m_emittedAccentName = name;
    m_emittedReducedMotion = reducedMotion;
    m_emittedReducedTransparency = reducedTransparency;

    if (forceEmit || dark != oldDark) {
        Q_EMIT darkChanged();
    }
    if (forceEmit || accent != oldAccent) {
        Q_EMIT accentChanged();
    }
    if (forceEmit || name != oldAccentName) {
        Q_EMIT accentNameChanged();
    }
    if (forceEmit || reducedMotion != oldReducedMotion) {
        Q_EMIT reducedMotionChanged();
    }
    if (forceEmit || reducedTransparency != oldReducedTransparency) {
        Q_EMIT reducedTransparencyChanged();
    }
}

bool Design::dark() const
{
    return m_dark;
}

QColor Design::accent() const
{
    return m_accent;
}

QString Design::accentName() const
{
    return m_usePrefs ? m_accentNameValue : QStringLiteral("blue");
}

bool Design::reducedMotion() const
{
    return m_usePrefs && m_reducedMotionValue;
}

bool Design::reducedTransparency() const
{
    return m_usePrefs && m_reducedTransparencyValue;
}

bool Design::scrollBarsAlways() const
{
    return m_appearance.scrollBars() == QLatin1String("always");
}

int Design::sidebarSize() const
{
    const QString size = m_appearance.sidebarIconSize();
    return size == QLatin1String("small") ? Small : size == QLatin1String("large") ? Large : Medium;
}
