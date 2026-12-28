#include "Design.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QTime>

#include <utility>

#include "Accents.h"

QVariantList Design::accentChoices() const
{
    QVariantList choices;
    for (const auto &preset : Accents::presets) {
        QString label = QString::fromLatin1(preset.key);
        label[0] = label[0].toUpper();
        choices.append(QVariantMap{{QStringLiteral("name"), label}, {QStringLiteral("color"), QString::fromLatin1(preset.swatch)}});
    }
    return choices;
}

QString Design::accentSwatch(const QColor &color) const
{
    return QString::fromLatin1(Accents::nearest(color).swatch);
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
    const auto &preset = Accents::named(name);
    return QColor(QString::fromLatin1(dark ? preset.dark : preset.light));
}

Design::Design(QObject *parent)
    : QObject(parent)
{
    // Start from the KDE settings so a machine without prefs.json behaves as before.
    m_dark = m_appearance.dark();
    m_accent = m_appearance.accent();

    connect(&m_appearance, &Appearance::darkChanged, this, [this] { sync(false); });
    connect(&m_appearance, &Appearance::accentChanged, this, [this] { sync(false); });
    connect(&m_appearance, &Appearance::scrollBarsChanged, this, &Design::scrollBarsChanged);
    connect(&m_appearance, &Appearance::sidebarIconSizeChanged, this, &Design::sidebarSizeChanged);

    // Production Settings and Setup use KDE's global animation switch.
    const auto config = KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
    const auto updateMotion = [this, config] {
        m_motionConfigured = config->group(QStringLiteral("KDE")).hasKey("AnimationDurationFactor");
        m_systemReducedMotion = config->group(QStringLiteral("KDE")).readEntry("AnimationDurationFactor", 1.0) == 0.0;
    };
    const auto updateColors = [this, config] {
        const auto group = config->group(QStringLiteral("WaveOS"));
        const bool contrast = group.readEntry("IncreaseContrast", false);
        if (contrast != m_increaseContrast) {
            m_increaseContrast = contrast;
            Q_EMIT increaseContrastChanged();
            sync(false);
        }
        const auto readColor = [&group](const char *key) {
            const QColor color(group.readEntry(key, QString()));
            return color.isValid() ? color : QColor(Qt::transparent);
        };
        const QColor highlight = readColor("TextHighlight");
        const QColor folder = readColor("FolderColor");
        if (highlight != m_highlight || folder != m_folder) {
            m_highlight = highlight;
            m_folder = folder;
            Q_EMIT customColorsChanged();
        }
    };
    updateColors();
    updateMotion();
    m_globalsWatcher = KConfigWatcher::create(config);
    connect(m_globalsWatcher.data(), &KConfigWatcher::configChanged, this, [this, updateMotion, updateColors](const KConfigGroup &group) {
        if (group.name() == QLatin1String("WaveOS"))
            updateColors();
        if (group.name() == QLatin1String("KDE")) {
            updateMotion();
            sync(false);
        }
    });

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
    const auto doc = QJsonDocument::fromJson(bytes);
    const auto o = doc.object();
    if (!doc.isObject()) {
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

    m_themeMode = o.value(QStringLiteral("themeMode")).toString();
    const auto accent = o.value(QStringLiteral("accentName")).toString();
    m_accentNameValue = accent == QLatin1String(Accents::named(accent).key) ? accent : QString();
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

    const bool dark = m_usePrefs && m_themeMode == QLatin1String("auto") ? autoIsDark()
        : m_usePrefs && m_themeMode == QLatin1String("dark") ? true
        : m_usePrefs && m_themeMode == QLatin1String("light") ? false : m_appearance.dark();
    const QColor accent = m_usePrefs && !m_accentNameValue.isEmpty()
        ? presetAccent(m_accentNameValue, dark) : m_appearance.accent();
    const QString name = accentName();
    const bool reducedMotion = this->reducedMotion();
    const bool reducedTransparency = this->reducedTransparency();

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
    return m_usePrefs && !m_accentNameValue.isEmpty() ? m_accentNameValue
        : m_appearance.accent().alpha() ? QString::fromLatin1(Accents::nearest(m_appearance.accent()).key) : QStringLiteral("blue");
}

bool Design::reducedMotion() const
{
    return m_motionConfigured ? m_systemReducedMotion : (m_usePrefs && m_reducedMotionValue);
}

bool Design::reducedTransparency() const
{
    return m_increaseContrast || (m_usePrefs && m_reducedTransparencyValue);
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
