#include "shellbackend.h"
#include "waveosprefs.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTextStream>
#include <QTime>
#include <QUrl>
#include <QtMath>

#include <algorithm>
#include <cmath>

namespace {

QString readTextFile(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};
    return QString::fromUtf8(f.readAll()).trimmed();
}

// Tiny recursive-descent arithmetic evaluator for Spotlight's inline calculator.
class ExprParser
{
public:
    explicit ExprParser(const QString &s) : m_s(s) {}

    double parse()
    {
        m_pos = 0;
        m_ok = true;
        const double v = parseExpr();
        skipSpace();
        if (m_pos != m_s.size())
            m_ok = false;
        return v;
    }
    bool ok() const { return m_ok && !std::isnan(m_value) && std::isfinite(m_value); }
    double value() const { return m_value; }

private:
    void skipSpace() { while (m_pos < m_s.size() && m_s.at(m_pos).isSpace()) ++m_pos; }
    QChar peek() { skipSpace(); return m_pos < m_s.size() ? m_s.at(m_pos) : QChar(); }

    double parseExpr()
    {
        double v = parseTerm();
        while (m_ok) {
            const QChar c = peek();
            if (c == '+') { ++m_pos; v += parseTerm(); }
            else if (c == '-') { ++m_pos; v -= parseTerm(); }
            else break;
        }
        m_value = v;
        return v;
    }
    double parseTerm()
    {
        double v = parsePower();
        while (m_ok) {
            const QChar c = peek();
            if (c == '*') { ++m_pos; v *= parsePower(); }
            else if (c == '/') {
                ++m_pos;
                const double d = parsePower();
                if (std::abs(d) < 1e-12) { m_ok = false; return 0; }
                v /= d;
            } else if (c == '%') { ++m_pos; v = std::fmod(v, parsePower()); }
            else break;
        }
        return v;
    }
    double parsePower()
    {
        double v = parseUnary();
        if (peek() == '^') {
            ++m_pos;
            v = std::pow(v, parsePower());
        }
        return v;
    }
    double parseUnary()
    {
        const QChar c = peek();
        if (c == '-') { ++m_pos; return -parseUnary(); }
        if (c == '+') { ++m_pos; return parseUnary(); }
        return parsePrimary();
    }
    double parsePrimary()
    {
        skipSpace();
        if (m_pos >= m_s.size()) { m_ok = false; return 0; }
        if (m_s.at(m_pos) == '(') {
            ++m_pos;
            const double v = parseExpr();
            if (peek() != ')') { m_ok = false; return v; }
            ++m_pos;
            return v;
        }
        const int start = m_pos;
        while (m_pos < m_s.size() && (m_s.at(m_pos).isDigit() || m_s.at(m_pos) == '.'))
            ++m_pos;
        if (m_pos == start) { m_ok = false; return 0; }
        bool ok = false;
        const double v = m_s.mid(start, m_pos - start).toDouble(&ok);
        if (!ok) m_ok = false;
        return v;
    }

    QString m_s;
    int m_pos = 0;
    bool m_ok = true;
    double m_value = 0;
};

} // namespace

ShellBackend::ShellBackend(WaveOSPrefs *prefs, QObject *parent)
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
    connect(m_prefs, &WaveOSPrefs::brightnessChanged, this, &ShellBackend::brightnessChanged);
    m_autoThemeTimer.setInterval(60000);
    connect(&m_autoThemeTimer, &QTimer::timeout, this, [this]() {
        const bool d = dark();
        if (d != m_lastDark) {
            m_lastDark = d;
            emit darkChanged();
        }
    });
    m_autoThemeTimer.start();

    loadApps();

    m_systemTimer.setInterval(15000);
    connect(&m_systemTimer, &QTimer::timeout, this, &ShellBackend::refreshSystem);
    m_systemTimer.start();

    m_mediaTimer.setInterval(2500);
    connect(&m_mediaTimer, &QTimer::timeout, this, &ShellBackend::refreshMedia);
    m_mediaTimer.start();

    QTimer::singleShot(400, this, &ShellBackend::refreshSystem);
    QTimer::singleShot(600, this, &ShellBackend::refreshMedia);
}

QVariantMap ShellBackend::entryToMap(const AppEntry &e) const
{
    QVariantMap m;
    m[QStringLiteral("id")] = e.id;
    m[QStringLiteral("desktopId")] = e.desktopId;
    m[QStringLiteral("name")] = e.name;
    m[QStringLiteral("comment")] = e.comment;
    m[QStringLiteral("icon")] = e.icon;
    m[QStringLiteral("exec")] = e.exec;
    m[QStringLiteral("matches")] = e.matches;
    m[QStringLiteral("categories")] = e.categories;
    m[QStringLiteral("pinned")] = e.pinned;
    m[QStringLiteral("terminal")] = e.terminal;
    return m;
}

void ShellBackend::loadApps()
{
    m_allEntries.clear();
    m_pinnedCache.clear();
    m_appsCache.clear();

    const QString galleryInstalled = QStandardPaths::findExecutable(QStringLiteral("waveos-gallery"));
    QString galleryExec = galleryInstalled;
    if (galleryExec.isEmpty())
        galleryExec = QDir::homePath() + QStringLiteral("/waveos/build/apps/gallery/waveos-gallery");

    QSet<QString> builtinDesktopIds;

    auto addBuiltin = [&](AppEntry e) {
        e.pinned = true;
        builtinDesktopIds.insert(e.desktopId.toLower());
        m_allEntries.append(e);
    };

    auto hasExe = [](const char *name) {
        return !QStandardPaths::findExecutable(QString::fromLatin1(name)).isEmpty();
    };

    // First-party apps from the WaveOS suite (restyled to WaveOS Liquid Glass)
    // are preferred when installed; otherwise fall back to the stock GNOME apps.
    const QString settingsInstalled = QStandardPaths::findExecutable(QStringLiteral("waveos-settings"));
    QString settingsExec = settingsInstalled;
    if (settingsExec.isEmpty()) {
        const QString localSettings = QStandardPaths::findExecutable(QStringLiteral("waveos-settings-compact"));
        if (!localSettings.isEmpty())
            settingsExec = localSettings;
        else {
            const QString repoBuild = QDir::homePath() + QStringLiteral("/waveos/build/apps/settings-compact/waveos-settings-compact");
            settingsExec = QFileInfo::exists(repoBuild) ? repoBuild : QStringLiteral("gnome-control-center");
        }
    }

    {
        AppEntry e;
        e.id = QStringLiteral("waveos.files");
        e.desktopId = QStringLiteral("org.gnome.Nautilus");
        e.name = QStringLiteral("Files");
        e.comment = QStringLiteral("Browse files and folders");
        e.icon = QStringLiteral("waveos-files");
        e.exec = hasExe("waveos-files") ? QStringLiteral("waveos-files") : QStringLiteral("nautilus --new-window");
        e.matches = {QStringLiteral("org.gnome.Nautilus"), QStringLiteral("nautilus"), QStringLiteral("waveos-files")};
        e.categories = {QStringLiteral("System"), QStringLiteral("FileManager")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.launchpad");
        e.desktopId = QStringLiteral("waveos-launchpad");
        e.name = QStringLiteral("Applications");
        e.comment = QStringLiteral("See all applications at a glance");
        e.icon = QStringLiteral("waveos-launchpad");
        e.exec = QString();
        e.matches = {};
        e.categories = {QStringLiteral("System")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.browser");
        e.desktopId = QStringLiteral("firefox");
        e.name = QStringLiteral("Browser");
        e.comment = QStringLiteral("Browse the web with Firefox");
        e.icon = QStringLiteral("waveos-browser");
        e.exec = QStringLiteral("firefox");
        e.matches = {QStringLiteral("firefox"), QStringLiteral("org.mozilla.firefox"), QStringLiteral("firefox-esr")};
        e.categories = {QStringLiteral("Network"), QStringLiteral("WebBrowser")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.photos");
        e.desktopId = QStringLiteral("org.gnome.Loupe");
        e.name = QStringLiteral("Photos");
        e.comment = QStringLiteral("View and browse images");
        e.icon = QStringLiteral("waveos-photos");
        e.exec = hasExe("waveos-photos") ? QStringLiteral("waveos-photos") : QStringLiteral("loupe");
        e.matches = {QStringLiteral("loupe"), QStringLiteral("org.gnome.Loupe"), QStringLiteral("eog"), QStringLiteral("org.gnome.eog"), QStringLiteral("waveos-photos")};
        e.categories = {QStringLiteral("Graphics"), QStringLiteral("Photography")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.calendar");
        e.desktopId = QStringLiteral("org.gnome.Calendar");
        e.name = QStringLiteral("Calendar");
        e.comment = QStringLiteral("Plan events and appointments");
        e.icon = QStringLiteral("waveos-calendar");
        e.exec = hasExe("waveos-calendar") ? QStringLiteral("waveos-calendar") : QStringLiteral("gnome-calendar");
        e.matches = {QStringLiteral("gnome-calendar"), QStringLiteral("org.gnome.Calendar"), QStringLiteral("waveos-calendar")};
        e.categories = {QStringLiteral("Office")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.notes");
        e.desktopId = QStringLiteral("org.gnome.TextEditor");
        e.name = QStringLiteral("Notes");
        e.comment = QStringLiteral("Write notes and edit text");
        e.icon = QStringLiteral("waveos-notes");
        e.exec = hasExe("waveos-notes") ? QStringLiteral("waveos-notes") : QStringLiteral("gnome-text-editor");
        e.matches = {QStringLiteral("org.gnome.TextEditor"), QStringLiteral("gnome-text-editor"), QStringLiteral("gedit"), QStringLiteral("waveos-notes")};
        e.categories = {QStringLiteral("Utility")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.calculator");
        e.desktopId = QStringLiteral("org.gnome.Calculator");
        e.name = QStringLiteral("Calculator");
        e.comment = QStringLiteral("Perform calculations");
        e.icon = QStringLiteral("waveos-calculator");
        e.exec = hasExe("waveos-calculator") ? QStringLiteral("waveos-calculator") : QStringLiteral("gnome-calculator");
        e.matches = {QStringLiteral("gnome-calculator"), QStringLiteral("org.gnome.Calculator"), QStringLiteral("waveos-calculator")};
        e.categories = {QStringLiteral("Utility")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.terminal");
        e.desktopId = QStringLiteral("org.gnome.Terminal");
        e.name = QStringLiteral("Terminal");
        e.comment = QStringLiteral("Run commands in a terminal");
        e.icon = QStringLiteral("waveos-terminal");
        e.exec = hasExe("waveos-console") ? QStringLiteral("waveos-console") : QStringLiteral("gnome-terminal");
        e.matches = {QStringLiteral("gnome-terminal-server"), QStringLiteral("org.gnome.Terminal"),
                     QStringLiteral("gnome-terminal"), QStringLiteral("xterm"), QStringLiteral("kgx"), QStringLiteral("waveos-console")};
        e.categories = {QStringLiteral("System"), QStringLiteral("TerminalEmulator")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.gallery");
        e.desktopId = QStringLiteral("waveos-gallery");
        e.name = QStringLiteral("WaveOS Gallery");
        e.comment = QStringLiteral("Liquid Glass optics and design system gallery");
        e.icon = QStringLiteral("waveos-gallery");
        e.exec = galleryExec;
        e.matches = {QStringLiteral("waveos-gallery")};
        e.categories = {QStringLiteral("Graphics")};
        addBuiltin(e);
    }
    {
        AppEntry e;
        e.id = QStringLiteral("waveos.settings");
        e.desktopId = QStringLiteral("org.waveos.SettingsCompact");
        e.name = QStringLiteral("Settings");
        e.comment = QStringLiteral("Configure WaveOS preferences");
        e.icon = QStringLiteral("waveos-settings");
        e.exec = settingsExec;
        e.matches = {QStringLiteral("waveos-settings-compact"), QStringLiteral("org.waveos.SettingsCompact"),
                     QStringLiteral("waveos-settings"), QStringLiteral("waveos.settings"),
                     QStringLiteral("gnome-control-center"), QStringLiteral("org.gnome.Settings"),
                     QStringLiteral("org.gnome.ControlCenter")};
        e.categories = {QStringLiteral("Settings")};
        addBuiltin(e);
    }
    if (hasExe("waveos-music")) {
        AppEntry e;
        e.id = QStringLiteral("waveos.music");
        e.desktopId = QStringLiteral("waveos-music");
        e.name = QStringLiteral("Music");
        e.comment = QStringLiteral("Play your music library");
        e.icon = QStringLiteral("waveos-music");
        e.exec = QStringLiteral("waveos-music");
        e.matches = {QStringLiteral("waveos-music")};
        e.categories = {QStringLiteral("AudioVideo")};
        addBuiltin(e);
    }
    if (hasExe("waveos-textedit")) {
        AppEntry e;
        e.id = QStringLiteral("waveos.textedit");
        e.desktopId = QStringLiteral("waveos-textedit");
        e.name = QStringLiteral("TextEdit");
        e.comment = QStringLiteral("Edit plain and rich text documents");
        e.icon = QStringLiteral("waveos-editor");
        e.exec = QStringLiteral("waveos-textedit");
        e.matches = {QStringLiteral("waveos-textedit")};
        e.categories = {QStringLiteral("Utility")};
        addBuiltin(e);
    }
    if (hasExe("waveos-store")) {
        AppEntry e;
        e.id = QStringLiteral("waveos.store");
        e.desktopId = QStringLiteral("waveos-store");
        e.name = QStringLiteral("Store");
        e.comment = QStringLiteral("Browse and install applications");
        e.icon = QStringLiteral("waveos-store");
        e.exec = QStringLiteral("waveos-store");
        e.matches = {QStringLiteral("waveos-store")};
        e.categories = {QStringLiteral("System")};
        addBuiltin(e);
    }

    const QStringList dirs = {
        QDir::homePath() + QStringLiteral("/.local/share/applications"),
        QStringLiteral("/usr/local/share/applications"),
        QStringLiteral("/usr/share/applications"),
        QStringLiteral("/var/lib/flatpak/exports/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/flatpak/exports/share/applications")
    };
    for (const QString &d : dirs)
        scanDesktopDir(d, builtinDesktopIds);

    std::sort(m_allEntries.begin(), m_allEntries.end(), [](const AppEntry &a, const AppEntry &b) {
        return a.name.compare(b.name, Qt::CaseInsensitive) < 0;
    });

    for (const AppEntry &e : std::as_const(m_allEntries))
        m_appsCache.append(entryToMap(e));

    static const QStringList pinnedOrder = {
        QStringLiteral("waveos.files"), QStringLiteral("waveos.launchpad"), QStringLiteral("waveos.browser"),
        QStringLiteral("waveos.photos"), QStringLiteral("waveos.calendar"), QStringLiteral("waveos.notes"),
        QStringLiteral("waveos.calculator"), QStringLiteral("waveos.music"), QStringLiteral("waveos.textedit"),
        QStringLiteral("waveos.store"), QStringLiteral("waveos.terminal"), QStringLiteral("waveos.gallery"),
        QStringLiteral("waveos.settings")
    };
    for (const QString &id : pinnedOrder) {
        for (const AppEntry &e : std::as_const(m_allEntries)) {
            if (e.id == id) {
                m_pinnedCache.append(entryToMap(e));
                break;
            }
        }
    }
    emit appsChanged();
}

void ShellBackend::scanDesktopDir(const QString &path, QSet<QString> &seenDesktopIds)
{
    QDir dir(path);
    if (!dir.exists())
        return;
    const QStringList files = dir.entryList({QStringLiteral("*.desktop")}, QDir::Files);
    for (const QString &file : files) {
        const QString desktopId = file.chopped(8);
        if (seenDesktopIds.contains(desktopId.toLower()))
            continue;
        QFile f(dir.filePath(file));
        if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
            continue;
        QString name, comment, exec, icon, type, startupWmClass, categories;
        bool noDisplay = false, hidden = false, terminal = false;
        bool inDesktopEntry = false;
        QTextStream in(&f);
        while (!in.atEnd()) {
            const QString line = in.readLine().trimmed();
            if (line.startsWith('[') && line.endsWith(']')) {
                inDesktopEntry = line == QLatin1String("[Desktop Entry]");
                continue;
            }
            if (!inDesktopEntry || line.startsWith('#') || !line.contains('='))
                continue;
            const int eq = line.indexOf('=');
            QString key = line.left(eq).trimmed();
            const QString value = line.mid(eq + 1).trimmed();
            if (key.contains('['))
                continue;
            if (key == QLatin1String("Name")) name = value;
            else if (key == QLatin1String("Comment")) comment = value;
            else if (key == QLatin1String("Exec")) exec = value;
            else if (key == QLatin1String("Icon")) icon = value;
            else if (key == QLatin1String("Type")) type = value;
            else if (key == QLatin1String("StartupWMClass")) startupWmClass = value;
            else if (key == QLatin1String("Categories")) categories = value;
            else if (key == QLatin1String("NoDisplay")) noDisplay = value.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0;
            else if (key == QLatin1String("Hidden")) hidden = value.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0;
            else if (key == QLatin1String("Terminal")) terminal = value.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0;
        }
        if (type != QLatin1String("Application") || noDisplay || hidden || name.isEmpty() || exec.isEmpty())
            continue;

        // Strip desktop-entry field codes (%U, %F, %i, ...). %% -> %.
        exec.replace(QStringLiteral("%%"), QStringLiteral("%\u0001"));
        static const QRegularExpression fieldCode(QStringLiteral("\\s*%[fFuUdDnNickvm]"));
        exec.remove(fieldCode);
        exec.replace(QStringLiteral("%\u0001"), QStringLiteral("%"));
        exec = exec.trimmed();
        if (exec.isEmpty())
            continue;

        AppEntry e;
        e.id = QStringLiteral("desktop:") + desktopId;
        e.desktopId = desktopId;
        e.name = name;
        e.comment = comment;
        e.icon = icon.isEmpty() ? QStringLiteral("application-x-executable") : icon;
        e.exec = exec;
        e.terminal = terminal;
        e.categories = categories.split(';', Qt::SkipEmptyParts);
        e.matches << desktopId;
        if (!startupWmClass.isEmpty())
            e.matches << startupWmClass;
        seenDesktopIds.insert(desktopId.toLower());
        m_allEntries.append(e);
    }
}

const ShellBackend::AppEntry *ShellBackend::findEntry(const QString &id) const
{
    for (const AppEntry &e : m_allEntries) {
        if (e.id == id || e.desktopId == id)
            return &e;
    }
    return nullptr;
}

QVariantMap ShellBackend::findApp(const QString &id) const
{
    const AppEntry *e = findEntry(id);
    return e ? entryToMap(*e) : QVariantMap();
}

QVariantList ShellBackend::pinnedApps() const
{
    return m_pinnedCache;
}

bool ShellBackend::dark() const
{
    const QString mode = m_prefs->themeMode();
    if (mode == QLatin1String("dark"))
        return true;
    if (mode == QLatin1String("light"))
        return false;
    const int h = QTime::currentTime().hour();
    return h >= 19 || h < 7;
}

void ShellBackend::setDark(bool dark)
{
    if (this->dark() == dark)
        return;
    m_prefs->setThemeMode(dark ? QStringLiteral("dark") : QStringLiteral("light"));
}

void ShellBackend::toggleDark()
{
    setDark(!dark());
}

double ShellBackend::brightness() const
{
    return m_prefs->brightness();
}

void ShellBackend::setBrightness(double value)
{
    m_prefs->setBrightness(qBound(0.15, value, 1.0));
}

void ShellBackend::setVolume(double value)
{
    value = qBound(0.0, value, 1.5);
    m_volume = value;
    runCommand(QStringLiteral("wpctl"),
               {QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@"),
                QString::number(value * 100.0, 'f', 0) + QLatin1Char('%')});
    emit volumeChanged();
}

void ShellBackend::toggleMute()
{
    runCommand(QStringLiteral("wpctl"),
               {QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), QStringLiteral("toggle")});
    m_muted = !m_muted;
    emit volumeChanged();
    QTimer::singleShot(250, this, &ShellBackend::refreshSystem);
}

void ShellBackend::setWifiEnabled(bool enabled)
{
    runCommand(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi"),
                                         enabled ? QStringLiteral("on") : QStringLiteral("off")}, 4000);
    m_wifiEnabled = enabled;
    emit systemChanged();
    QTimer::singleShot(600, this, &ShellBackend::refreshSystem);
}

void ShellBackend::setBluetoothEnabled(bool enabled)
{
    runCommand(QStringLiteral("bluetoothctl"), {QStringLiteral("power"),
                                                enabled ? QStringLiteral("on") : QStringLiteral("off")}, 3000);
    m_bluetoothEnabled = enabled;
    emit systemChanged();
    QTimer::singleShot(800, this, &ShellBackend::refreshSystem);
}

QString ShellBackend::runCommand(const QString &program, const QStringList &args, int timeoutMs)
{
    QProcess p;
    p.setProcessChannelMode(QProcess::MergedChannels);
    p.start(program, args);
    if (!p.waitForStarted(700))
        return {};
    if (!p.waitForFinished(timeoutMs)) {
        p.kill();
        p.waitForFinished(200);
    }
    return QString::fromUtf8(p.readAll()).trimmed();
}

void ShellBackend::refreshSystem()
{
    bool changed = false;

    {
        const QString out = runCommand(QStringLiteral("wpctl"),
                                       {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@")}, 900);
        if (!out.isEmpty()) {
            static const QRegularExpression volRe(QStringLiteral("Volume:\\s*([0-9.]+)"));
            const auto m = volRe.match(out);
            if (m.hasMatch()) {
                const double v = m.captured(1).toDouble();
                const bool muted = out.contains(QLatin1String("MUTED"));
                if (!qFuzzyCompare(v + 0.0001, m_volume + 0.0001) || muted != m_muted) {
                    m_volume = v;
                    m_muted = muted;
                    emit volumeChanged();
                }
            }
        }
    }

    {
        const QString radio = runCommand(QStringLiteral("nmcli"),
                                         {QStringLiteral("radio"), QStringLiteral("wifi")}, 1500);
        if (!radio.isEmpty()) {
            const bool en = radio.compare(QLatin1String("enabled"), Qt::CaseInsensitive) == 0;
            if (en != m_wifiEnabled) { m_wifiEnabled = en; changed = true; }
        }
        const QString out = runCommand(QStringLiteral("nmcli"),
                                       {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("NAME,TYPE"),
                                        QStringLiteral("connection"), QStringLiteral("show"), QStringLiteral("--active")}, 1800);
        QString netName, netType = QStringLiteral("none");
        if (!out.isEmpty()) {
            const QStringList lines = out.split('\n', Qt::SkipEmptyParts);
            for (const QString &line : lines) {
                const int idx = line.lastIndexOf(':');
                if (idx <= 0)
                    continue;
                const QString name = line.left(idx);
                const QString type = line.mid(idx + 1);
                if (type.contains(QLatin1String("loopback")) || type == QLatin1String("loopback"))
                    continue;
                if (type.contains(QLatin1String("wireless"))) {
                    netName = name;
                    netType = QStringLiteral("wifi");
                    break;
                }
                if (netName.isEmpty()) {
                    netName = name;
                    netType = QStringLiteral("ethernet");
                }
            }
        }
        if (netName != m_networkName || netType != m_networkType) {
            m_networkName = netName;
            m_networkType = netType;
            changed = true;
        }
    }

    {
        const QString out = runCommand(QStringLiteral("bluetoothctl"), {QStringLiteral("show")}, 1100);
        if (out.contains(QLatin1String("No default controller")) || out.isEmpty()) {
            if (m_bluetoothAvailable) { m_bluetoothAvailable = false; m_bluetoothEnabled = false; changed = true; }
        } else {
            const bool avail = out.contains(QLatin1String("Controller ")) || out.contains(QLatin1String("Powered:"));
            const bool en = out.contains(QLatin1String("Powered: yes"));
            if (avail != m_bluetoothAvailable || en != m_bluetoothEnabled) {
                m_bluetoothAvailable = avail;
                m_bluetoothEnabled = avail && en;
                changed = true;
            }
        }
    }

    if (changed)
        emit systemChanged();
}

void ShellBackend::refreshMedia()
{
    QString svc;
    if (auto *iface = QDBusConnection::sessionBus().interface()) {
        const QStringList names = iface->registeredServiceNames().value();
        for (const QString &n : names) {
            if (n.startsWith(QLatin1String("org.mpris.MediaPlayer2.")) && !n.contains(QLatin1String(".instance"))) {
                svc = n;
                break;
            }
        }
    }
    if (svc.isEmpty()) {
        if (m_hasMedia || !m_mediaTitle.isEmpty()) {
            m_hasMedia = false;
            m_mediaPlaying = false;
            m_mediaTitle.clear();
            m_mediaArtist.clear();
            m_mediaService.clear();
            emit mediaChanged();
        }
        return;
    }

    QDBusInterface player(svc, QStringLiteral("/org/mpris/MediaPlayer2"),
                          QStringLiteral("org.mpris.MediaPlayer2.Player"), QDBusConnection::sessionBus());
    if (!player.isValid())
        return;

    const QString status = player.property("PlaybackStatus").toString();
    const QVariant metaVar = player.property("Metadata");
    QVariantMap meta;
    if (metaVar.metaType().id() == qMetaTypeId<QDBusArgument>())
        meta = qdbus_cast<QVariantMap>(metaVar.value<QDBusArgument>());
    else
        meta = metaVar.toMap();
    const QString title = meta.value(QStringLiteral("xesam:title")).toString();
    const QStringList artists = meta.value(QStringLiteral("xesam:artist")).toStringList();
    const QString artist = artists.join(QStringLiteral(", "));
    const bool playing = status == QLatin1String("Playing");
    const bool has = !title.isEmpty();

    if (has != m_hasMedia || playing != m_mediaPlaying || title != m_mediaTitle
        || artist != m_mediaArtist || svc != m_mediaService) {
        m_hasMedia = has;
        m_mediaPlaying = playing;
        m_mediaTitle = title;
        m_mediaArtist = artist;
        m_mediaService = svc;
        emit mediaChanged();
    }
}

void ShellBackend::mediaPlayPause()
{
    if (m_mediaService.isEmpty())
        return;
    QDBusMessage msg = QDBusMessage::createMethodCall(m_mediaService, QStringLiteral("/org/mpris/MediaPlayer2"),
                                                      QStringLiteral("org.mpris.MediaPlayer2.Player"),
                                                      QStringLiteral("PlayPause"));
    QDBusConnection::sessionBus().asyncCall(msg);
    QTimer::singleShot(350, this, &ShellBackend::refreshMedia);
}

void ShellBackend::mediaNext()
{
    if (m_mediaService.isEmpty())
        return;
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(
        m_mediaService, QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.mpris.MediaPlayer2.Player"), QStringLiteral("Next")));
    QTimer::singleShot(350, this, &ShellBackend::refreshMedia);
}

void ShellBackend::mediaPrevious()
{
    if (m_mediaService.isEmpty())
        return;
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(
        m_mediaService, QStringLiteral("/org/mpris/MediaPlayer2"),
        QStringLiteral("org.mpris.MediaPlayer2.Player"), QStringLiteral("Previous")));
    QTimer::singleShot(350, this, &ShellBackend::refreshMedia);
}

QString ShellBackend::userName() const
{
    const QString env = qEnvironmentVariable("USER");
    return env.isEmpty() ? QDir::home().dirName() : env;
}

void ShellBackend::launchExec(const QString &execLine)
{
    const QString trimmed = execLine.trimmed();
    if (trimmed.isEmpty())
        return;
    QStringList args = QProcess::splitCommand(trimmed);
    if (args.isEmpty())
        return;
    const QString program = args.takeFirst();
    if (program == QLatin1String("waveos-fallback-shell") || program == QLatin1String("kwin_wayland"))
        return;
    // gnome-control-center only starts when it believes it is running inside
    // GNOME/Unity, so present that identity to it while keeping WaveOS as the
    // shell's own XDG_CURRENT_DESKTOP.
    if (program == QLatin1String("gnome-control-center")) {
        QStringList envArgs = {QStringLiteral("XDG_CURRENT_DESKTOP=GNOME"), program};
        envArgs << args;
        if (!QProcess::startDetached(QStringLiteral("env"), envArgs))
            qWarning("waveos-fallback-shell: failed to launch '%s'", qPrintable(trimmed));
        return;
    }
    if (!QProcess::startDetached(program, args)) {
        qWarning("waveos-fallback-shell: failed to launch '%s'", qPrintable(trimmed));
    }
}

void ShellBackend::launchApp(const QString &id)
{
    if (id == QLatin1String("waveos.launchpad")) {
        emit launcherRequested();
        return;
    }
    // Only applications in the shell's own registry can be started over D-Bus (or QML).
    // Never treat a caller-supplied id as a command line: any session-bus client can
    // call launchApp.
    const AppEntry *e = findEntry(id);
    if (!e) {
        qWarning("waveos-fallback-shell: launchApp: unknown application id '%s'", qPrintable(id));
        return;
    }
    if (e->terminal) {
        QStringList args = QProcess::splitCommand(e->exec);
        if (!args.isEmpty()) {
            const QString prog = args.takeFirst();
            QStringList termArgs = {QStringLiteral("--")};
            termArgs << prog << args;
            QProcess::startDetached(QStringLiteral("gnome-terminal"), termArgs);
            return;
        }
    }
    launchExec(e->exec);
}

QVariantMap ShellBackend::appForWindow(const QString &appId, const QString &resourceName) const
{
    const QString a = appId.trimmed().toLower();
    const QString r = resourceName.trimmed().toLower();

    auto matches = [&](const AppEntry &e) {
        for (const QString &m : e.matches) {
            const QString ml = m.toLower();
            if (ml == a || ml == r || ml + QStringLiteral(".desktop") == a)
                return true;
        }
        const QString d = e.desktopId.toLower();
        if (!d.isEmpty() && (d == a || d == r || QStringLiteral("desktop:") + d == a))
            return true;
        // Executable basename match
        const QStringList parts = QProcess::splitCommand(e.exec);
        if (!parts.isEmpty()) {
            const QString base = QFileInfo(parts.first()).fileName().toLower();
            if (!base.isEmpty() && (base == a || base == r))
                return true;
        }
        return false;
    };

    // Built-ins (pinned) first
    for (const AppEntry &e : m_allEntries) {
        if (e.pinned && matches(e))
            return entryToMap(e);
    }
    for (const AppEntry &e : m_allEntries) {
        if (!e.pinned && matches(e))
            return entryToMap(e);
    }

    const QString key = !a.isEmpty() ? appId : resourceName;
    if (key.isEmpty())
        return {};
    QString pretty = key.section(QLatin1Char('.'), -1);
    pretty.replace(QLatin1Char('-'), QLatin1Char(' '));
    pretty.replace(QLatin1Char('_'), QLatin1Char(' '));
    if (!pretty.isEmpty())
        pretty[0] = pretty[0].toUpper();

    AppEntry synth;
    synth.id = QStringLiteral("win:") + key;
    synth.desktopId = key;
    synth.name = pretty;
    synth.comment = QStringLiteral("Application");
    synth.icon = QStringLiteral("application-x-executable");
    synth.exec = key;
    synth.matches = {key};
    return entryToMap(synth);
}

void ShellBackend::openFolder(const QString &kind)
{
    if (kind == QLatin1String("trash")) {
        QDesktopServices::openUrl(QUrl(QStringLiteral("trash:///")));
        return;
    }
    QString path = QDir::homePath() + QStringLiteral("/Downloads");
    if (kind == QLatin1String("home"))
        path = QDir::homePath();
    QDir().mkpath(path);
    launchExec(QStringLiteral("nautilus --new-window \"") + path + QLatin1Char('"'));
}

void ShellBackend::openPath(const QString &path)
{
    QFileInfo fi(path);
    if (!fi.exists())
        return;
    if (fi.isDir())
        launchExec(QStringLiteral("nautilus \"") + fi.absoluteFilePath() + QLatin1Char('"'));
    else
        QDesktopServices::openUrl(QUrl::fromLocalFile(fi.absoluteFilePath()));
}

QVariantList ShellBackend::searchFiles(const QString &query) const
{
    QVariantList results;
    const QString q = query.trimmed();
    if (q.isEmpty())
        return results;
    const QString home = QDir::homePath();
    const QStringList roots = {home, home + QStringLiteral("/Desktop"),
                               home + QStringLiteral("/Documents"), home + QStringLiteral("/Downloads"),
                               home + QStringLiteral("/Pictures")};
    QStringList seen;
    for (const QString &root : roots) {
        QDir dir(root);
        if (!dir.exists())
            continue;
        const QFileInfoList entries = dir.entryInfoList(QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot,
                                                        QDir::Name);
        int scanned = 0;
        for (const QFileInfo &fi : entries) {
            if (fi.isHidden() || fi.fileName().startsWith(QLatin1Char('.')))
                continue;
            if (++scanned > 600)
                break;
            if (!fi.fileName().contains(q, Qt::CaseInsensitive))
                continue;
            if (fi.isFile() && fi.suffix().compare(QLatin1String("desktop"), Qt::CaseInsensitive) == 0)
                continue;
            if (seen.contains(fi.absoluteFilePath()))
                continue;
            seen << fi.absoluteFilePath();
            QVariantMap m;
            m[QStringLiteral("name")] = fi.fileName();
            m[QStringLiteral("path")] = fi.absoluteFilePath();
            m[QStringLiteral("isDir")] = fi.isDir();
            m[QStringLiteral("parent")] = fi.absolutePath();
            results.append(m);
            if (results.size() >= 6)
                return results;
        }
    }
    return results;
}

QVariantMap ShellBackend::evaluate(const QString &expression) const
{
    QVariantMap res;
    QString s = expression.trimmed();
    while (s.endsWith(QLatin1Char('=')))
        s.chop(1);
    s = s.trimmed();

    static const QRegularExpression allowed(QStringLiteral("^[0-9+\\-*/%^().\\s]+$"));
    if (s.isEmpty() || !allowed.match(s).hasMatch() || !s.contains(QRegularExpression(QStringLiteral("[0-9]")))) {
        res[QStringLiteral("valid")] = false;
        return res;
    }
    // Require at least one operator so plain numbers / years don't flood results.
    if (!s.contains(QRegularExpression(QStringLiteral("[+\\-*/%^]")))) {
        res[QStringLiteral("valid")] = false;
        return res;
    }

    ExprParser parser(s);
    const double v = parser.parse();
    if (!parser.ok()) {
        res[QStringLiteral("valid")] = false;
        return res;
    }
    QString formatted = QString::number(v, 'g', 12);
    res[QStringLiteral("valid")] = true;
    res[QStringLiteral("value")] = formatted;
    return res;
}

void ShellBackend::copyText(const QString &text)
{
    if (QClipboard *cb = QGuiApplication::clipboard())
        cb->setText(text);
}

void ShellBackend::lockScreen()
{
    const QString sid = qEnvironmentVariable("XDG_SESSION_ID");
    if (sid.isEmpty())
        QProcess::startDetached(QStringLiteral("loginctl"), {QStringLiteral("lock-session")});
    else
        QProcess::startDetached(QStringLiteral("loginctl"), {QStringLiteral("lock-session"), sid});
}

void ShellBackend::logOut()
{
    const QString sid = qEnvironmentVariable("XDG_SESSION_ID");
    if (!sid.isEmpty()) {
        QProcess::startDetached(QStringLiteral("loginctl"), {QStringLiteral("terminate-session"), sid});
        return;
    }
    QProcess::startDetached(QStringLiteral("pkill"), {QStringLiteral("-x"), QStringLiteral("waveos-fallback-shell")});
}

void ShellBackend::suspendSystem()
{
    QProcess::startDetached(QStringLiteral("sudo"), {QStringLiteral("-n"), QStringLiteral("systemctl"),
                                                      QStringLiteral("suspend")});
}

void ShellBackend::restartSystem()
{
    QProcess::startDetached(QStringLiteral("sudo"), {QStringLiteral("-n"), QStringLiteral("systemctl"),
                                                      QStringLiteral("reboot")});
}

void ShellBackend::powerOffSystem()
{
    QProcess::startDetached(QStringLiteral("sudo"), {QStringLiteral("-n"), QStringLiteral("systemctl"),
                                                      QStringLiteral("poweroff")});
}

QVariantMap ShellBackend::systemInfo() const
{
    QVariantMap info;
    info[QStringLiteral("os")] = QSysInfo::prettyProductName();
    info[QStringLiteral("kernel")] = QSysInfo::kernelVersion();
    info[QStringLiteral("qt")] = QString::fromLatin1(qVersion());

    const QString cpuInfo = readTextFile(QStringLiteral("/proc/cpuinfo"));
    QString cpu;
    for (const QString &line : cpuInfo.split(QLatin1Char('\n'))) {
        if (line.startsWith(QLatin1String("model name"))) {
            cpu = line.section(QLatin1Char(':'), 1).trimmed();
            break;
        }
    }
    info[QStringLiteral("cpu")] = cpu.isEmpty() ? QStringLiteral("Virtual CPU") : cpu;

    const QString memInfo = readTextFile(QStringLiteral("/proc/meminfo"));
    double memGb = 0;
    for (const QString &line : memInfo.split(QLatin1Char('\n'))) {
        if (line.startsWith(QLatin1String("MemTotal:"))) {
            const QStringList parts = line.simplified().split(QLatin1Char(' '));
            if (parts.size() >= 2)
                memGb = parts.at(1).toDouble() / 1048576.0;
            break;
        }
    }
    info[QStringLiteral("memory")] = QString::number(memGb, 'f', 1) + QStringLiteral(" GB");

    const QString kwinOut = runCommand(QStringLiteral("kwin_wayland"), {QStringLiteral("--version")}, 900);
    QString kwin;
    for (const QString &line : kwinOut.split(QLatin1Char('\n'))) {
        if (line.startsWith(QLatin1String("kwin"))) {
            kwin = line.section(QLatin1Char(' '), 1).trimmed();
            break;
        }
    }
    info[QStringLiteral("kwin")] = kwin;
    info[QStringLiteral("session")] = QStringLiteral("WaveOS Shell on KWin (Wayland)");
    info[QStringLiteral("user")] = userName();
    return info;
}

void ShellBackend::applyVolume(double value) { setVolume(value); }
void ShellBackend::applyBrightness(double value) { setBrightness(value); }
void ShellBackend::applyWifi(bool enabled) { setWifiEnabled(enabled); }
void ShellBackend::applyBluetooth(bool enabled) { setBluetoothEnabled(enabled); }
void ShellBackend::muteToggle() { toggleMute(); }
void ShellBackend::clearAllNotifications() { emit clearNotificationsRequested(); }

QVariantMap ShellBackend::systemState() const
{
    QVariantMap m;
    m[QStringLiteral("volume")] = m_volume;
    m[QStringLiteral("muted")] = m_muted;
    m[QStringLiteral("wifiEnabled")] = m_wifiEnabled;
    m[QStringLiteral("networkName")] = m_networkName;
    m[QStringLiteral("networkType")] = m_networkType;
    m[QStringLiteral("bluetoothEnabled")] = m_bluetoothEnabled;
    m[QStringLiteral("bluetoothAvailable")] = m_bluetoothAvailable;
    m[QStringLiteral("brightness")] = brightness();
    m[QStringLiteral("hasMedia")] = m_hasMedia;
    m[QStringLiteral("mediaPlaying")] = m_mediaPlaying;
    return m;
}

void ShellBackend::toggleSpotlight() { emit spotlightToggleRequested(); }
void ShellBackend::openSpotlight() { emit spotlightToggleRequested(); }
void ShellBackend::toggleControlCenter() { emit controlCenterToggleRequested(); }
void ShellBackend::toggleNotificationCenter() { emit notificationCenterToggleRequested(); }
void ShellBackend::openMissionControl() { emit missionControlRequested(); }
void ShellBackend::toggleDarkMode() { toggleDark(); }
