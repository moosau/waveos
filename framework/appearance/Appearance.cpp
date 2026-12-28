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
#include <QLockFile>
#include <QTimer>
#include <QStandardPaths>
#include <QStyleHints>
#include <QTime>

#include "Accents.h"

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
    const auto path = waveosPrefsPath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    QLockFile lock(path + QStringLiteral(".lock"));
    if (!lock.tryLock(500)) {
        qWarning("Could not lock WaveOS preferences");
        return;
    }
    QFile existing(path);
    QJsonObject o;
    if (existing.exists()) {
        if (!existing.open(QIODevice::ReadOnly))
            return;
        const auto doc = QJsonDocument::fromJson(existing.readAll());
        if (!doc.isObject()) {
            qWarning("Leaving malformed WaveOS preferences intact");
            return;
        }
        o = doc.object();
    }
    if (o.value(key) == value)
        return;
    o[key] = value;
    QSaveFile f(path);
    const auto bytes = QJsonDocument(o).toJson(QJsonDocument::Indented);
    if (!f.open(QIODevice::WriteOnly) || f.write(bytes) != bytes.size() || !f.commit())
        qWarning("Could not save WaveOS preferences");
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
    connect(hints, &QStyleHints::colorSchemeChanged, this, &Appearance::readSettings);
    auto *clock = new QTimer(this);
    connect(clock, &QTimer::timeout, this, [this] {
        if (m_automatic) readSettings();
    });
    clock->start(30000);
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
    bool automatic = config->group(QStringLiteral("KDE")).readEntry("AutomaticLookAndFeel", false);
    // None chosen is transparent, which the looks take for "the default blue". (An invalid
    // QColor would reach QML as opaque black.)
    // KConfigCore alone has no QColor serializer. Read the canonical KDE
    // channels directly so the QML module also works outside a Plasma process.
    const auto general = config->group(QStringLiteral("General"));
    const auto encoded = general.readEntry("AccentColor", QString());
    QColor accent(encoded);
    if (encoded.contains(QLatin1Char(','))) {
        const auto channels = general.readEntry("AccentColor", QList<int>());
        if (channels.size() == 3 || channels.size() == 4)
            accent = QColor(channels.at(0), channels.at(1), channels.at(2), channels.value(3, 255));
    }
    if (!accent.isValid()) {
        accent = QColor(Qt::transparent);
    }
    // Resolve once per key before emitting any signals. A partial JSON file
    // must leave unrelated desktop values alone.
    const auto prefs = readWaveOSPrefs();
    const auto mode = prefs.value(QStringLiteral("themeMode")).toString();
    bool dark = QGuiApplication::styleHints()->colorScheme() == Qt::ColorScheme::Dark;
    if (mode == QLatin1String("auto") || mode == QLatin1String("light") || mode == QLatin1String("dark")) {
        automatic = mode == QLatin1String("auto");
        const int hour = QTime::currentTime().hour();
        dark = automatic ? (hour >= 19 || hour < 7) : mode == QLatin1String("dark");
    }
    const auto name = prefs.value(QStringLiteral("accentName")).toString();
    if (!name.isEmpty() && name == QLatin1String(Accents::named(name).key))
        accent = QColor(QString::fromLatin1(Accents::named(name).light));
    if (dark != m_dark) {
        m_dark = dark;
        Q_EMIT darkChanged();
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
    const auto icons = own.readEntry("IconStyle", QStringLiteral("default"));
    if (m_iconStyle != icons) {
        m_iconStyle = icons;
        Q_EMIT iconStyleChanged();
    }
    const auto widgets = own.readEntry("WidgetStyle", QStringLiteral("automatic"));
    if (m_widgetStyle != widgets) {
        m_widgetStyle = widgets;
        Q_EMIT widgetStyleChanged();
    }
    const bool show = own.readEntry("DesktopWidgets", true);
    if (m_desktopWidgets != show) {
        m_desktopWidgets = show;
        Q_EMIT desktopWidgetsChanged();
    }
    const int opacity = qBound(0, own.readEntry("GlassOpacity", 0), 100);
    if (m_glassOpacity != opacity) {
        m_glassOpacity = opacity;
        Q_EMIT glassOpacityChanged();
    }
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
    config->group(QStringLiteral("General")).writeEntry("AccentColor", QList<int>{accent.red(), accent.green(), accent.blue()}, KConfigBase::Persistent | KConfigBase::Notify);
    config->sync();
    // Has every app, KDE's and WaveOS's, take it at once.
    QProcess::startDetached(applyColors, {QStringLiteral("--accent-color"), accent.name()});
    writeWaveOSPref(QStringLiteral("accentName"), QString::fromLatin1(Accents::nearest(accent).key));
    Q_EMIT accentChanged();
}

void Appearance::setIconStyle(const QString &style)
{
    if (m_iconStyle == style || !QStringList{QStringLiteral("default"), QStringLiteral("dark"), QStringLiteral("clear"), QStringLiteral("tinted")}.contains(style))
        return;
    writeOwn("IconStyle", style);
    readSettings();
}

void Appearance::setWidgetStyle(const QString &style)
{
    if (m_widgetStyle == style || !QStringList{QStringLiteral("automatic"), QStringLiteral("full"), QStringLiteral("monochrome")}.contains(style))
        return;
    writeOwn("WidgetStyle", style);
    readSettings();
}

void Appearance::setDesktopWidgets(bool visible)
{
    if (m_desktopWidgets == visible)
        return;
    writeOwn("DesktopWidgets", visible ? QStringLiteral("true") : QStringLiteral("false"));
    readSettings();
}

void Appearance::setGlassOpacity(int percent)
{
    percent = qBound(0, percent, 100);
    if (m_glassOpacity == percent)
        return;
    writeOwn("GlassOpacity", QString::number(percent));
    readSettings();
}
