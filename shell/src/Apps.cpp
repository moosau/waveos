#include "Apps.h"

#include <QCollator>
#include <QDir>
#include <QFile>
#include <QHash>
#include <QProcess>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QtEnvironmentVariables>
#include <QVariantMap>

#include <algorithm>

namespace
{
const QString entriesFolder = QStringLiteral("applications");
const QString entryType = QStringLiteral("*.desktop");
const QString mainSection = QStringLiteral("[Desktop Entry]");
// What starts an app from its launcher entry.
const QString launcher = QStringLiteral("gio");
const QString launch = QStringLiteral("launch");

const QString idKey = QStringLiteral("id");
const QString nameKey = QStringLiteral("name");
const QString iconKey = QStringLiteral("icon");
const QString aboutKey = QStringLiteral("about");
const QString entryKey = QStringLiteral("entry");
const QString wordsKey = QStringLiteral("words");
const QString kindKey = QStringLiteral("kind");

// The settings Search keeps: the apps started last, and how the Applications view
// shows them.
const QString settingsOrganisation = QStringLiteral("waveos");
const QString settingsName = QStringLiteral("search");
const QString recentKey = QStringLiteral("recent");
const QString gridKey = QStringLiteral("grid");
// The suggested row is one row of the grid of seven.
constexpr int suggestedCount = 7;
// How many of the apps started last are remembered.
constexpr int recentKept = 20;
// What fills the suggested row while few apps have been started: the apps the Dock
// pins (desktop/layout.js) and the Files, then a few everyone has, as their entries
// are named here; those that are not installed are passed over.
const QStringList &dockApps()
{
    static const QStringList ids{
        QStringLiteral("org.waveos.Files.desktop"),
        QStringLiteral("firefox_firefox.desktop"),
        QStringLiteral("firefox.desktop"),
        QStringLiteral("org.kde.konsole.desktop"),
        QStringLiteral("org.waveos.TextEdit.desktop"),
        QStringLiteral("org.waveos.Store.desktop"),
        QStringLiteral("waveos-settings.desktop"),
        QStringLiteral("org.kde.gwenview.desktop"),
        QStringLiteral("org.kde.elisa.desktop"),
        QStringLiteral("org.waveos.Calculator.desktop"),
    };
    return ids;
}

// The kinds of app the Applications view can be narrowed to, the design reference's, in its order.
const QString productivityKind = QStringLiteral("Productivity & Finance");
const QString utilitiesKind = QStringLiteral("Utilities");
const QString entertainmentKind = QStringLiteral("Entertainment");
const QString socialKind = QStringLiteral("Social");
const QString readingKind = QStringLiteral("Information & Reading");
const QString creativityKind = QStringLiteral("Creativity");
const QString otherKind = QStringLiteral("Other");
const QStringList &kindOrder()
{
    static const QStringList order{productivityKind, utilitiesKind, entertainmentKind, socialKind, readingKind, creativityKind};
    return order;
}

// The categories of the desktop standard that make an app of a kind. The narrow ones
// are looked at first: a web browser is "Network;WebBrowser", and is for reading,
// where a chat app is "Network;Chat", and is social.
const QHash<QString, QString> &narrowCategories()
{
    static const QHash<QString, QString> map{
        {QStringLiteral("WebBrowser"), readingKind},
        {QStringLiteral("News"), readingKind},
        {QStringLiteral("Dictionary"), readingKind},
        {QStringLiteral("Documentation"), readingKind},
        {QStringLiteral("Literature"), readingKind},
        {QStringLiteral("Viewer"), readingKind},
        {QStringLiteral("Chat"), socialKind},
        {QStringLiteral("InstantMessaging"), socialKind},
        {QStringLiteral("Email"), socialKind},
        {QStringLiteral("IRCClient"), socialKind},
        {QStringLiteral("VideoConference"), socialKind},
        {QStringLiteral("Telephony"), socialKind},
        {QStringLiteral("Finance"), productivityKind},
        {QStringLiteral("ProjectManagement"), productivityKind},
        {QStringLiteral("Calendar"), productivityKind},
        {QStringLiteral("ContactManagement"), productivityKind},
        {QStringLiteral("TerminalEmulator"), utilitiesKind},
        {QStringLiteral("FileManager"), utilitiesKind},
        {QStringLiteral("Game"), entertainmentKind},
    };
    return map;
}
const QHash<QString, QString> &wideCategories()
{
    static const QHash<QString, QString> map{
        {QStringLiteral("Office"), productivityKind},
        {QStringLiteral("Utility"), utilitiesKind},
        {QStringLiteral("System"), utilitiesKind},
        {QStringLiteral("Settings"), utilitiesKind},
        {QStringLiteral("Development"), utilitiesKind},
        {QStringLiteral("AudioVideo"), entertainmentKind},
        {QStringLiteral("Audio"), entertainmentKind},
        {QStringLiteral("Video"), entertainmentKind},
        {QStringLiteral("Network"), socialKind},
        {QStringLiteral("Education"), readingKind},
        {QStringLiteral("Science"), readingKind},
        {QStringLiteral("Graphics"), creativityKind},
    };
    return map;
}

QString kindOf(const QString &categories)
{
    QStringList named = categories.split(QLatin1Char(';'), Qt::SkipEmptyParts);
    for (QString &category : named) {
        category = category.trimmed();
    }
    for (const auto *map : {&narrowCategories(), &wideCategories()}) {
        for (const QString &category : std::as_const(named)) {
            const auto found = map->constFind(category);
            if (found != map->constEnd()) {
                return found.value();
            }
        }
    }
    return otherKind;
}

// How well an app answers what was typed; a lower rank is listed first.
enum Rank {
    NameStarts,
    WordStarts,
    NameHolds,
    AboutHolds,
    NoMatch,
};

// The main section of a launcher entry, as its keys and values.
QHash<QString, QString> readEntry(const QString &path)
{
    QHash<QString, QString> values;
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return values;
    }
    bool inMain = false;
    const QStringList lines = QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'));
    for (const QString &raw : lines) {
        const QString line = raw.trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            inMain = line == mainSection;
            continue;
        }
        const int equals = line.indexOf(QLatin1Char('='));
        if (inMain && equals > 0 && !line.startsWith(QLatin1Char('#'))) {
            values.insert(line.left(equals).trimmed(), line.mid(equals + 1).trimmed());
        }
    }
    return values;
}

bool isTrue(const QString &value)
{
    return value.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0;
}

// An entry can be for some desktops only, named in a list; this session names its own.
bool forThisDesktop(const QHash<QString, QString> &entry)
{
    const QStringList here = qEnvironmentVariable("XDG_CURRENT_DESKTOP").split(QLatin1Char(':'), Qt::SkipEmptyParts);
    const auto names = [&](const QString &key) {
        return entry.value(key).split(QLatin1Char(';'), Qt::SkipEmptyParts);
    };
    const auto anyHere = [&](const QStringList &desktops) {
        return std::any_of(desktops.begin(), desktops.end(), [&](const QString &desktop) {
            return here.contains(desktop);
        });
    };
    const QStringList only = names(QStringLiteral("OnlyShowIn"));
    return (only.isEmpty() || anyHere(only)) && !anyHere(names(QStringLiteral("NotShowIn")));
}

Rank rank(const QVariantMap &app, const QString &text)
{
    const QString name = app.value(nameKey).toString();
    if (name.startsWith(text, Qt::CaseInsensitive)) {
        return NameStarts;
    }
    const QStringList words = name.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    for (const QString &word : words) {
        if (word.startsWith(text, Qt::CaseInsensitive)) {
            return WordStarts;
        }
    }
    if (name.contains(text, Qt::CaseInsensitive)) {
        return NameHolds;
    }
    return app.value(wordsKey).toString().contains(text, Qt::CaseInsensitive) ? AboutHolds : NoMatch;
}
}

Apps::Apps(QObject *parent)
    : QObject(parent)
{
    const QSettings settings(settingsOrganisation, settingsName);
    m_recent = settings.value(recentKey).toStringList();
    // A grid of icons unless the list was chosen: the design reference shows every app as icons.
    m_grid = settings.value(gridKey, true).toBool();
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &Apps::read);
    read();
}

QVariantList Apps::suggested() const
{
    QVariantList row;
    QSet<QString> taken;
    const auto add = [&](const QVariant &app) {
        const QString id = app.toMap().value(idKey).toString();
        if (row.size() < suggestedCount && !taken.contains(id)) {
            taken.insert(id);
            row.append(app);
        }
    };
    const auto addId = [&](const QString &id) {
        for (const QVariant &app : m_apps) {
            if (app.toMap().value(idKey).toString() == id) {
                add(app);
                return;
            }
        }
    };
    // The apps started last; until there are enough of them, the Dock's apps (the
    // design reference's row, with little history, is its Dock's apps too); then any.
    for (const QString &id : m_recent) {
        addId(id);
    }
    for (const QString &id : dockApps()) {
        addId(id);
    }
    for (const QVariant &app : m_apps) {
        add(app);
    }
    return row;
}

bool Apps::grid() const
{
    return m_grid;
}

void Apps::setGrid(bool grid)
{
    if (grid == m_grid) {
        return;
    }
    m_grid = grid;
    QSettings(settingsOrganisation, settingsName).setValue(gridKey, grid);
    Q_EMIT gridChanged();
}

void Apps::read()
{
    const QStringList folders = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, entriesFolder, QStandardPaths::LocateDirectory);
    if (!folders.isEmpty() && m_watcher.directories() != folders) {
        m_watcher.addPaths(folders);
    }

    QVariantList apps;
    QSet<QString> seen;
    for (const QString &folder : folders) {
        const QFileInfoList entries = QDir(folder).entryInfoList({entryType}, QDir::Files);
        for (const QFileInfo &file : entries) {
            // The first entry of a name stands for the app, even if it only hides it.
            if (seen.contains(file.fileName())) {
                continue;
            }
            seen.insert(file.fileName());

            const QHash<QString, QString> entry = readEntry(file.absoluteFilePath());
            if (entry.value(QStringLiteral("Type")) != QStringLiteral("Application") || isTrue(entry.value(QStringLiteral("NoDisplay")))
                || isTrue(entry.value(QStringLiteral("Hidden"))) || !forThisDesktop(entry)) {
                continue;
            }
            const QString about = entry.value(QStringLiteral("GenericName"), entry.value(QStringLiteral("Comment")));
            apps.append(QVariantMap{
                {idKey, file.fileName()},
                {nameKey, entry.value(QStringLiteral("Name"))},
                {iconKey, entry.value(QStringLiteral("Icon"))},
                {aboutKey, about},
                {entryKey, file.absoluteFilePath()},
                // Everything else a search can find it by.
                {wordsKey, about + QLatin1Char(' ') + entry.value(QStringLiteral("Keywords"))},
                {kindKey, kindOf(entry.value(QStringLiteral("Categories")))},
            });
        }
    }

    QCollator byName;
    byName.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(apps.begin(), apps.end(), [&](const QVariant &one, const QVariant &other) {
        return byName.compare(one.toMap().value(nameKey).toString(), other.toMap().value(nameKey).toString()) < 0;
    });
    m_apps = apps;
    Q_EMIT changed();
    Q_EMIT suggestedChanged();
}

QVariantList Apps::all() const
{
    return m_apps;
}

QStringList Apps::kinds() const
{
    QSet<QString> had;
    for (const QVariant &app : m_apps) {
        had.insert(app.toMap().value(kindKey).toString());
    }
    QStringList names;
    for (const QString &kind : kindOrder()) {
        if (had.contains(kind)) {
            names.append(kind);
        }
    }
    if (had.contains(otherKind)) {
        names.append(otherKind);
    }
    return names;
}

QVariantList Apps::matching(const QString &text) const
{
    const QString wanted = text.trimmed();
    if (wanted.isEmpty()) {
        return {};
    }
    // Already by name; a stable sort by rank keeps that order within each rank.
    QList<std::pair<Rank, QVariant>> found;
    for (const QVariant &app : m_apps) {
        const Rank how = rank(app.toMap(), wanted);
        if (how != NoMatch) {
            found.append({how, app});
        }
    }
    std::stable_sort(found.begin(), found.end(), [](const auto &one, const auto &other) {
        return one.first < other.first;
    });
    QVariantList apps;
    for (const auto &match : found) {
        apps.append(match.second);
    }
    return apps;
}

void Apps::forgetRecent()
{
    m_recent.clear();
    QSettings(settingsOrganisation, settingsName).remove(recentKey);
    Q_EMIT suggestedChanged();
}

void Apps::start(const QVariantMap &app)
{
    const QString entry = app.value(entryKey).toString();
    if (entry.isEmpty()) {
        return;
    }
    const QString id = app.value(idKey).toString();
    if (!id.isEmpty()) {
        m_recent.removeAll(id);
        m_recent.prepend(id);
        while (m_recent.size() > recentKept) {
            m_recent.removeLast();
        }
        QSettings(settingsOrganisation, settingsName).setValue(recentKey, m_recent);
        Q_EMIT suggestedChanged();
    }
    // On the second screen, the ordinary launch finds the copy already open on the
    // main one and hands the window to it.
    if (qEnvironmentVariableIsSet("WAVEOS_SECOND_DESKTOP")) {
        QProcess::startDetached(QStringLiteral("/usr/libexec/waveos-screens-launch"), {entry});
        return;
    }
    QProcess::startDetached(launcher, {launch, entry});
}

void Apps::run(const QString &program, const QStringList &arguments) const
{
    QProcess::startDetached(program, arguments);
}
