#include "Appearance.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>
#include <QStyleHints>
#include <QTime>

#include <climits>

namespace
{
// ---- WaveOS preferences bridge ---------------------------------------------------------
// WaveOS Shell owns ~/.config/WaveOS/prefs.json. Mirroring the appearance choice there keeps
// the WaveOS shell, Menu Bar, Dock and Liquid Glass surfaces in step with Settings, while
// WaveOS's Design module reads the same file for every copied WaveOS app.
QString waveosPrefsPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation)
        + QStringLiteral("/WaveOS/prefs.json");
}

QJsonObject readWaveOSPrefs()
{
    QFile f(waveosPrefsPath());
    if (!f.open(QIODevice::ReadOnly))
        return {};
    return QJsonDocument::fromJson(f.readAll()).object();
}

void writeWaveOSPref(const QString &key, const QJsonValue &value)
{
    QJsonObject o = readWaveOSPrefs();
    if (o.value(key) == value)
        return;
    o[key] = value;
    const QString path = waveosPrefsPath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly))
        return;
    f.write(QJsonDocument(o).toJson(QJsonDocument::Indented));
    f.commit();
}

const QStringList &waveosAccentNames()
{
    static const QStringList names = {
        QStringLiteral("blue"), QStringLiteral("purple"), QStringLiteral("pink"), QStringLiteral("red"),
        QStringLiteral("orange"), QStringLiteral("yellow"), QStringLiteral("green"), QStringLiteral("graphite")
    };
    return names;
}

QColor waveosAccentLight(const QString &name)
{
    if (name == QLatin1String("purple")) return QColor(0xAF, 0x52, 0xDE);
    if (name == QLatin1String("pink")) return QColor(0xFF, 0x2D, 0x55);
    if (name == QLatin1String("red")) return QColor(0xFF, 0x3B, 0x30);
    if (name == QLatin1String("orange")) return QColor(0xFF, 0x95, 0x00);
    if (name == QLatin1String("yellow")) return QColor(0xFF, 0xCC, 0x00);
    if (name == QLatin1String("green")) return QColor(0x28, 0xCD, 0x41);
    if (name == QLatin1String("graphite")) return QColor(0x8E, 0x8E, 0x93);
    return QColor(0x00, 0x7A, 0xFF);
}

QString nearestWaveOSAccent(const QColor &c)
{
    QString best = QStringLiteral("blue");
    int bestDist = INT_MAX;
    for (const QString &name : waveosAccentNames()) {
        const QColor t = waveosAccentLight(name);
        const int dr = c.red() - t.red(), dg = c.green() - t.green(), db = c.blue() - t.blue();
        const int d = dr * dr + dg * dg + db * db;
        if (d < bestDist) {
            bestDist = d;
            best = name;
        }
    }
    return best;
}

// What changes the look of the whole desktop, and the two looks it has, by the id each
// is installed under (system/fixed-look names them WaveOS Light and WaveOS Dark).
const QString applyTheme = QStringLiteral("plasma-apply-lookandfeel");
const QString lightTheme = QStringLiteral("org.kde.breeze.desktop");
const QString darkTheme = QStringLiteral("org.kde.breezedark.desktop");
// What gives every app the accent colour.
const QString applyColors = QStringLiteral("plasma-apply-colorscheme");

KSharedConfigPtr globals()
{
    return KSharedConfig::openConfig(QStringLiteral("kdeglobals"));
}
}

Appearance::Appearance(QObject *parent)
    : QObject(parent)
{
    // The appearance in use, and any change of it made elsewhere while this runs.
    const QStyleHints *hints = QGuiApplication::styleHints();
    m_dark = hints->colorScheme() == Qt::ColorScheme::Dark;
    connect(hints, &QStyleHints::colorSchemeChanged, this, [this](Qt::ColorScheme scheme) {
        const bool dark = scheme == Qt::ColorScheme::Dark;
        if (dark != m_dark) {
            m_dark = dark;
            Q_EMIT darkChanged();
        }
    });

    readSettings();
    m_watcher = KConfigWatcher::create(globals());
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group) {
        if (group.name() == QLatin1String("KDE") || group.name() == QLatin1String("General") || group.name() == QLatin1String("WaveOS")) {
            readSettings();
        }
    });

    const QString prefs = waveosPrefsPath();
    m_waveosWatcher.addPath(QFileInfo(prefs).absolutePath());
    if (QFileInfo::exists(prefs))
        m_waveosWatcher.addPath(prefs);
    auto waveosChanged = [this, prefs]() {
        if (!m_waveosWatcher.files().contains(prefs) && QFileInfo::exists(prefs))
            m_waveosWatcher.addPath(prefs);
        readSettings();
    };
    connect(&m_waveosWatcher, &QFileSystemWatcher::fileChanged, this, [waveosChanged](const QString &) { waveosChanged(); });
    connect(&m_waveosWatcher, &QFileSystemWatcher::directoryChanged, this, [waveosChanged](const QString &) { waveosChanged(); });
}

void Appearance::readSettings()
{
    const KSharedConfigPtr config = globals();
    config->reparseConfiguration();
    const bool automatic = config->group(QStringLiteral("KDE")).readEntry("AutomaticLookAndFeel", false);
    // None chosen is transparent, which the looks take for "the default blue". (An invalid
    // QColor would reach QML as opaque black.)
    QColor accent = config->group(QStringLiteral("General")).readEntry("AccentColor", QColor());
    if (!accent.isValid()) {
        accent = QColor(Qt::transparent);
    }
    if (automatic != m_automatic) {
        m_automatic = automatic;
        Q_EMIT automaticChanged();
    }
    if (accent != m_accent) {
        m_accent = accent;
        Q_EMIT accentChanged();
    }
    const KConfigGroup own = config->group(QStringLiteral("WaveOS"));
    const QString scrollBars = own.readEntry("ScrollBars", QStringLiteral("automatic"));
    if (scrollBars != m_scrollBars) {
        m_scrollBars = scrollBars;
        Q_EMIT scrollBarsChanged();
    }
    const QString sidebar = own.readEntry("SidebarIconSize", QStringLiteral("medium"));
    if (sidebar != m_sidebarIconSize) {
        m_sidebarIconSize = sidebar;
        Q_EMIT sidebarIconSizeChanged();
    }

    // WaveOS preferences win when present (they are what WaveOS Shell & WaveOS Settings edit).
    const QJsonObject prefs = readWaveOSPrefs();
    if (prefs.contains(QStringLiteral("themeMode"))) {
        const QString mode = prefs.value(QStringLiteral("themeMode")).toString(QStringLiteral("light"));
        const bool autoMode = mode == QLatin1String("auto");
        bool darkValue = mode == QLatin1String("dark");
        if (autoMode) {
            const int h = QTime::currentTime().hour();
            darkValue = h >= 19 || h < 7;
        }
        if (autoMode != m_automatic) {
            m_automatic = autoMode;
            Q_EMIT automaticChanged();
        }
        if (darkValue != m_dark) {
            m_dark = darkValue;
            Q_EMIT darkChanged();
        }
    }
    if (prefs.contains(QStringLiteral("accentName"))) {
        const QString name = prefs.value(QStringLiteral("accentName")).toString(QStringLiteral("blue"));
        if (waveosAccentNames().contains(name)) {
            const QColor accent = waveosAccentLight(name);
            if (accent != m_accent) {
                m_accent = accent;
                Q_EMIT accentChanged();
            }
        }
    }
}

void Appearance::writeOwn(const char *key, const QString &value)
{
    KSharedConfigPtr config = globals();
    config->group(QStringLiteral("WaveOS")).writeEntry(key, value, KConfigBase::Persistent | KConfigBase::Notify);
    config->sync();
}

QString Appearance::scrollBars() const
{
    return m_scrollBars;
}

void Appearance::setScrollBars(const QString &when)
{
    if (when == m_scrollBars) {
        return;
    }
    m_scrollBars = when;
    writeOwn("ScrollBars", when);
    Q_EMIT scrollBarsChanged();
}

QString Appearance::sidebarIconSize() const
{
    return m_sidebarIconSize;
}

void Appearance::setSidebarIconSize(const QString &size)
{
    if (size == m_sidebarIconSize) {
        return;
    }
    m_sidebarIconSize = size;
    writeOwn("SidebarIconSize", size);
    Q_EMIT sidebarIconSizeChanged();
}

bool Appearance::dark() const
{
    return m_dark;
}

void Appearance::setDark(bool dark)
{
    setAutomatic(false);
    if (dark == m_dark) {
        return;
    }
    m_dark = dark;
    writeWaveOSPref(QStringLiteral("themeMode"), dark ? QStringLiteral("dark") : QStringLiteral("light"));
    // A look brings its colour scheme; the accent is given again once it has.
    QString command = applyTheme + QStringLiteral(" -a ") + (dark ? darkTheme : lightTheme);
    // None chosen is transparent (see readSettings), which must not be handed on: its
    // name is #000000, and KDE would make black the accent, writing its colours broken.
    if (hasAccent()) {
        command += QStringLiteral(" && ") + applyColors + QStringLiteral(" --accent-color '") + m_accent.name() + QStringLiteral("'");
    }
    QProcess::startDetached(QStringLiteral("sh"), {QStringLiteral("-c"), command});
    Q_EMIT darkChanged();
}

bool Appearance::automatic() const
{
    return m_automatic;
}

void Appearance::setAutomatic(bool automatic)
{
    if (automatic == m_automatic) {
        return;
    }
    KSharedConfigPtr config = globals();
    KConfigGroup group = config->group(QStringLiteral("KDE"));
    const auto flags = KConfigBase::Persistent | KConfigBase::Notify;
    // Plasma's own switcher (lookandfeelautoswitcher) puts on one of these two by the time
    // of day, with KDE's day and night times (KNightTime).
    group.writeEntry("DefaultLightLookAndFeel", lightTheme, flags);
    group.writeEntry("DefaultDarkLookAndFeel", darkTheme, flags);
    group.writeEntry("AutomaticLookAndFeel", automatic, flags);
    config->sync();
    m_automatic = automatic;
    writeWaveOSPref(QStringLiteral("themeMode"), automatic ? QStringLiteral("auto")
                                                          : (m_dark ? QStringLiteral("dark") : QStringLiteral("light")));
    Q_EMIT automaticChanged();
}

QColor Appearance::accent() const
{
    return m_accent;
}

void Appearance::setAccent(const QColor &accent)
{
    // Transparent is no accent, not one to apply (see setDark).
    if (!accent.isValid() || accent.alpha() == 0 || accent == m_accent) {
        return;
    }
    m_accent = accent;
    // Kept where KDE keeps it, which the tool below does not write: so it is still the
    // accent after a restart, and after the look changes between light and dark.
    KSharedConfigPtr config = globals();
    config->group(QStringLiteral("General")).writeEntry("AccentColor", accent, KConfigBase::Persistent | KConfigBase::Notify);
    config->sync();
    // Has every app, KDE's and WaveOS's, take it at once.
    QProcess::startDetached(applyColors, {QStringLiteral("--accent-color"), accent.name()});
    writeWaveOSPref(QStringLiteral("accentName"), nearestWaveOSAccent(accent));
    Q_EMIT accentChanged();
}
