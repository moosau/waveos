#include "Store.h"
#include "Snapd.h"

#include <AppStreamQt/developer.h>
#include <AppStreamQt/icon.h>
#include <AppStreamQt/image.h>
#include <AppStreamQt/launchable.h>
#include <AppStreamQt/pool.h>
#include <AppStreamQt/release.h>
#include <AppStreamQt/release-list.h>
#include <AppStreamQt/screenshot.h>

#include <PackageKit/Daemon>
#include <PackageKit/Details>
#include <PackageKit/Transaction>

#include <KIO/ApplicationLauncherJob>
#include <KService>

#include <QClipboard>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QLocale>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QUrlQuery>

#include <algorithm>

using PackageKit::Daemon;
using PackageKit::Transaction;

namespace
{
const QString debPrefix = QStringLiteral("deb:");
const QString snapPrefix = QStringLiteral("snap:");
const QString systemKey = QStringLiteral("system");
// Where AppStream keeps the catalogue's icons, by the catalogue they came with and their
// size; the largest there is is taken.
const QString iconRoot = QStringLiteral("/var/lib/swcatalog/icons");
const QStringList iconSizes{QStringLiteral("128x128"), QStringLiteral("64x64@2"), QStringLiteral("64x64"), QStringLiteral("48x48")};
// Where snapd puts the launcher entries of installed snaps.
const QString snapEntries = QStringLiteral("/var/lib/snapd/desktop/applications");
// How old the package lists may be before the Store refreshes them on its own: a day.
constexpr uint staleAfter = 24 * 60 * 60;
// Where the number of updates the Updates page lists is left for the shell, whose system
// menu shows it on Store… ("3 updates"): ~/.cache/waveos/store-updates, the number
// alone. Written whenever the updates have been looked for, and by a quiet run the shell
// starts when the number is a day old (waveos-store --count-updates).
QString updateCountFile()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos/store-updates");
}
// How often a snap being installed is asked how far it has got.
constexpr int changePollMs = 400;

// AppStream's description markup as Qt's StyledText draws it: paragraphs, lists, emphasis.
QString styled(QString markup)
{
    markup.replace(QStringLiteral("<em>"), QStringLiteral("<i>")).replace(QStringLiteral("</em>"), QStringLiteral("</i>"));
    markup.replace(QStringLiteral("<code>"), QStringLiteral("<tt>")).replace(QStringLiteral("</code>"), QStringLiteral("</tt>"));
    return markup.trimmed();
}

// Plain text (a snap's description) as StyledText: escaped, its blank lines paragraphs.
QString styledPlain(const QString &text)
{
    QStringList paragraphs;
    for (const QString &paragraph : text.split(QRegularExpression(QStringLiteral("\\n\\s*\\n")), Qt::SkipEmptyParts)) {
        QString escaped = paragraph.trimmed().toHtmlEscaped();
        // The store's descriptions are Markdown: its bold marks go.
        escaped.remove(QStringLiteral("**"));
        escaped.replace(QLatin1Char('\n'), QStringLiteral("<br>"));
        paragraphs << QStringLiteral("<p>%1</p>").arg(escaped);
    }
    return paragraphs.join(QString());
}

// A screenshot's picture nearest to a width, preferring one not smaller.
QString imageNear(const AppStream::Screenshot &shot, uint width)
{
    QString best;
    uint bestWidth = 0;
    QString source;
    for (const AppStream::Image &image : shot.images()) {
        if (image.kind() == AppStream::Image::KindSource) {
            source = image.url().toString();
            continue;
        }
        const uint w = image.width();
        const bool better = best.isEmpty() || (w >= width && (bestWidth < width || w < bestWidth))
                            || (w < width && bestWidth < width && w > bestWidth);
        if (better) {
            best = image.url().toString();
            bestWidth = w;
        }
    }
    return best.isEmpty() ? source : best;
}

// What PackageKit was doing, as the app's page might say it.
QString words(Transaction::Error error, const QString &details)
{
    QString text = details.trimmed();
    if (error == Transaction::ErrorNotAuthorized) {
        return QStringLiteral("You need to enter an administrator’s password to do this.");
    }
    if (error == Transaction::ErrorTransactionCancelled) {
        return QStringLiteral("It was cancelled.");
    }
    if (error == Transaction::ErrorNoNetwork) {
        return QStringLiteral("There is no connection to the internet.");
    }
    // apt's own lines, of which the last is what went wrong.
    const QStringList lines = text.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    return lines.isEmpty() ? QStringLiteral("Something went wrong.") : lines.mid(qMax(0, lines.size() - 3)).join(QLatin1Char(' '));
}
}

Store::Store(QObject *parent, bool quiet)
    : QObject(parent)
    , m_snapd(new Snapd(this))
    , m_quiet(quiet)
{
    // What is asked of PackageKit may ask for a password: its polkit check is allowed to
    // bring up the session's agent, as Discover's is, and it speaks the user's language.
    // A quiet store, run with no window, never brings up anything.
    Daemon::setHints({quiet ? QStringLiteral("interactive=false") : QStringLiteral("interactive=true"),
                      QStringLiteral("locale=") + QLocale::system().name() + QStringLiteral(".UTF-8")});
    loadCatalogue();
    readInstalled();
    readSnaps();
    if (canInstall()) {
        readUpdates();
    }
    // The lists of what there is to install are refreshed in the background, once the
    // window is up, and the updates read again after. A quiet store asks snapd once and
    // takes the package lists as the system's daily refresh left them.
    if (quiet) {
        if (Snapd::available()) {
            checkSnapUpdates();
        } else {
            m_snapKnown = true;
        }
        return;
    }
    QTimer::singleShot(1500, this, [this] {
        checkUpdatesNow(false);
    });
}

Store::~Store() = default;

bool Store::canInstall() const
{
    return Daemon::isRunning() || QFile::exists(QStringLiteral("/usr/libexec/packagekitd"));
}

bool Store::hasSnaps() const
{
    return Snapd::available();
}

void Store::touch()
{
    ++m_revision;
    Q_EMIT revisionChanged();
}

// ---- the catalogue -------------------------------------------------------------------

void Store::loadCatalogue()
{
    m_pool = new AppStream::Pool(this);
    // The system's catalogue and the metadata installed apps carry; not apps' launcher
    // entries on their own, which are not in any store.
    AppStream::Pool::Flags flags = AppStream::Pool::FlagLoadOsCatalog;
    flags |= AppStream::Pool::FlagLoadOsMetainfo;
    m_pool->setFlags(flags);
    connect(m_pool, &AppStream::Pool::loadFinished, this, [this](bool success) {
        if (!success) {
            qWarning("The software catalogue could not be read: %s", qPrintable(m_pool->lastError()));
        }
        const AppStream::ComponentBox box = m_pool->componentsByKind(AppStream::Component::KindDesktopApp);
        for (const AppStream::Component &component : box) {
            if (component.packageNames().isEmpty() || component.name().isEmpty() || component.isIgnored()) {
                continue;
            }
            // A second entry of an app that starts it as root is not an app of its own.
            if (component.name().contains(QStringLiteral("(as root)")) || component.categories().contains(QStringLiteral("Settings"))) {
                continue;
            }
            const QString id = component.id();
            const auto there = m_apps.constFind(id);
            // The same app from two catalogues (the release's and its updates'): the one
            // with more said about it.
            if (there != m_apps.constEnd() && there->screenshotsAll().size() >= component.screenshotsAll().size()) {
                continue;
            }
            m_apps.insert(id, component);
        }
        for (auto it = m_apps.constBegin(); it != m_apps.constEnd(); ++it) {
            for (const QString &package : it->packageNames()) {
                m_idByPackage.insert(package, it.key());
            }
            m_ordered << it.key();
        }
        // Those with screenshots, a description and an icon first; among them, those with
        // the longest history of releases (the catalogue says nothing of how popular an app
        // is; an app released many times is an established one); then by name.
        QHash<QString, int> weights;
        QHash<QString, int> histories;
        for (const QString &id : std::as_const(m_ordered)) {
            const AppStream::Component &c = m_apps[id];
            weights.insert(id, (c.screenshotsAll().isEmpty() ? 0 : 4) + (c.description().isEmpty() ? 0 : 2)
                                   + (iconOf(c).isEmpty() ? 0 : 1));
            histories.insert(id, qMin(int(c.releasesPlain().size()), 20));
        }
        std::sort(m_ordered.begin(), m_ordered.end(), [&](const QString &a, const QString &b) {
            if (weights[a] != weights[b]) {
                return weights[a] > weights[b];
            }
            if (histories[a] != histories[b]) {
                return histories[a] > histories[b];
            }
            return m_apps[a].name().compare(m_apps[b].name(), Qt::CaseInsensitive) < 0;
        });
        m_ready = true;
        Q_EMIT readyChanged();
        rebuildUpdateRows();
        touch();
    });
    m_pool->loadAsync();
}

QString Store::iconOf(const AppStream::Component &component) const
{
    QString remote;
    for (const AppStream::Icon &icon : component.icons()) {
        if (icon.kind() == AppStream::Icon::KindCached) {
            for (const QString &size : iconSizes) {
                const QString path = iconRoot + QLatin1Char('/') + component.origin() + QLatin1Char('/') + size + QLatin1Char('/') + icon.name();
                if (QFile::exists(path)) {
                    return QUrl::fromLocalFile(path).toString();
                }
            }
            const QString given = icon.url().toLocalFile();
            if (!given.isEmpty() && QFile::exists(given)) {
                return QUrl::fromLocalFile(given).toString();
            }
        } else if (icon.kind() == AppStream::Icon::KindLocal) {
            const QString path = icon.url().toLocalFile();
            if (QFile::exists(path)) {
                return QUrl::fromLocalFile(path).toString();
            }
        } else if (icon.kind() == AppStream::Icon::KindRemote && remote.isEmpty()) {
            remote = icon.url().toString();
        } else if (icon.kind() == AppStream::Icon::KindStock) {
            return QStringLiteral("image://icon/") + icon.name();
        }
    }
    return remote;
}

bool Store::isInstalled(const AppStream::Component &component) const
{
    for (const QString &package : component.packageNames()) {
        if (m_installed.contains(package)) {
            return true;
        }
    }
    return false;
}

QVariantMap Store::brief(const AppStream::Component &component) const
{
    QStringList shots;
    for (const AppStream::Screenshot &shot : component.screenshotsAll()) {
        if (shot.mediaKind() != AppStream::Screenshot::MediaKindImage) {
            continue;
        }
        const QString url = imageNear(shot, 752);
        if (!url.isEmpty()) {
            shots << url;
        }
    }
    QString developer = component.developer().name();
    return {
        {QStringLiteral("key"), debPrefix + component.id()},
        {QStringLiteral("kind"), QStringLiteral("deb")},
        {QStringLiteral("name"), component.name()},
        {QStringLiteral("summary"), component.summary()},
        {QStringLiteral("icon"), iconOf(component)},
        {QStringLiteral("developer"), developer},
        {QStringLiteral("package"), component.packageNames().value(0)},
        {QStringLiteral("screenshot"), shots.value(0)},
        {QStringLiteral("screenshots"), shots},
        {QStringLiteral("categories"), component.categories()},
    };
}

// When each version a snap's channels hold was released (the store's answer has them):
// its version to the date.
static QVariantMap releasesOf(const QJsonObject &snap)
{
    QVariantMap releases;
    const QJsonObject channels = snap.value(QStringLiteral("channels")).toObject();
    for (auto it = channels.constBegin(); it != channels.constEnd(); ++it) {
        const QJsonObject channel = it.value().toObject();
        const QString version = channel.value(QStringLiteral("version")).toString();
        const QDateTime released = QDateTime::fromString(channel.value(QStringLiteral("released-at")).toString(), Qt::ISODate);
        if (!version.isEmpty() && released.isValid() && !releases.contains(version)) {
            releases.insert(version, released);
        }
    }
    return releases;
}

QVariantMap Store::snapBrief(const QJsonObject &snap) const
{
    QString icon = snap.value(QStringLiteral("icon")).toString();
    QStringList shots;
    for (const QJsonValue &value : snap.value(QStringLiteral("media")).toArray()) {
        const QJsonObject media = value.toObject();
        const QString type = media.value(QStringLiteral("type")).toString();
        if (type == QLatin1String("icon") && icon.isEmpty()) {
            icon = media.value(QStringLiteral("url")).toString();
        } else if (type == QLatin1String("screenshot")) {
            shots << media.value(QStringLiteral("url")).toString();
        }
    }
    // An installed snap's own icon is served by snapd, which a picture cannot be loaded
    // from; the store's is asked for instead.
    if (icon.startsWith(QLatin1Char('/'))) {
        icon.clear();
    }
    const QString name = snap.value(QStringLiteral("name")).toString();
    const QString title = snap.value(QStringLiteral("title")).toString();
    const QJsonObject publisher = snap.value(QStringLiteral("publisher")).toObject();
    QString website;
    const QJsonArray sites = snap.value(QStringLiteral("links")).toObject().value(QStringLiteral("website")).toArray();
    if (!sites.isEmpty()) {
        website = sites.first().toString();
    } else {
        website = snap.value(QStringLiteral("website")).toString();
    }
    const QJsonArray contacts = snap.value(QStringLiteral("links")).toObject().value(QStringLiteral("contact")).toArray();
    return {
        {QStringLiteral("key"), snapPrefix + name},
        {QStringLiteral("kind"), QStringLiteral("snap")},
        {QStringLiteral("name"), title.isEmpty() ? name : title},
        {QStringLiteral("summary"), snap.value(QStringLiteral("summary")).toString()},
        {QStringLiteral("icon"), icon},
        {QStringLiteral("developer"), publisher.value(QStringLiteral("display-name")).toString()},
        {QStringLiteral("package"), name},
        {QStringLiteral("screenshot"), shots.value(0)},
        {QStringLiteral("screenshots"), shots},
        {QStringLiteral("description"), styledPlain(snap.value(QStringLiteral("description")).toString())},
        {QStringLiteral("version"), snap.value(QStringLiteral("version")).toString()},
        {QStringLiteral("license"), snap.value(QStringLiteral("license")).toString()},
        {QStringLiteral("homepage"), website},
        {QStringLiteral("support"), contacts.isEmpty() ? QString() : contacts.first().toString()},
        {QStringLiteral("size"), snap.value(QStringLiteral("download-size")).toDouble()},
        {QStringLiteral("confinement"), snap.value(QStringLiteral("confinement")).toString()},
        {QStringLiteral("source"), QStringLiteral("Snap Store")},
        {QStringLiteral("releases"), releasesOf(snap)},
    };
}

QString Store::componentFor(const QString &name) const
{
    if (name.startsWith(debPrefix)) {
        const QString id = name.mid(debPrefix.size());
        return m_apps.contains(id) ? id : QString();
    }
    if (m_apps.contains(name)) {
        return name;
    }
    if (m_apps.contains(name + QStringLiteral(".desktop"))) {
        return name + QStringLiteral(".desktop");
    }
    return m_idByPackage.value(name);
}

QVariantMap Store::app(const QString &key) const
{
    if (key.startsWith(snapPrefix)) {
        return m_snapInfo.value(key.mid(snapPrefix.size()));
    }
    const QString id = componentFor(key);
    if (id.isEmpty()) {
        return {};
    }
    const AppStream::Component &component = m_apps[id];
    QVariantMap map = brief(component);
    map.insert(QStringLiteral("description"), styled(component.description()));
    map.insert(QStringLiteral("homepage"), component.url(AppStream::Component::UrlKindHomepage).toString());
    map.insert(QStringLiteral("support"), component.url(AppStream::Component::UrlKindHelp).toString());
    map.insert(QStringLiteral("bugtracker"), component.url(AppStream::Component::UrlKindBugtracker).toString());
    map.insert(QStringLiteral("license"), component.projectLicense());
    map.insert(QStringLiteral("languages"), component.languages().size());
    map.insert(QStringLiteral("packages"), component.packageNames());
    // Which part of Ubuntu's archive: "ubuntu-resolute-universe" is Ubuntu's universe.
    const QString origin = component.origin();
    const QString part = origin.section(QLatin1Char('-'), -1);
    map.insert(QStringLiteral("source"), part.isEmpty() || part == origin ? QStringLiteral("Ubuntu") : QStringLiteral("Ubuntu ") + part);
    map.insert(QStringLiteral("installedVersion"), m_installed.value(component.packageNames().value(0)));

    // The screenshots at the two sizes the page wants: the carousel's and full size.
    QVariantList shots;
    for (const AppStream::Screenshot &shot : component.screenshotsAll()) {
        if (shot.mediaKind() != AppStream::Screenshot::MediaKindImage) {
            continue;
        }
        shots << QVariantMap{
            {QStringLiteral("url"), imageNear(shot, 1248)},
            {QStringLiteral("caption"), shot.caption()},
        };
    }
    map.insert(QStringLiteral("gallery"), shots);

    // The newest release: its version, date and what it says it brings.
    const QList<AppStream::Release> releases = component.releasesPlain().entries();
    if (!releases.isEmpty()) {
        const AppStream::Release &release = releases.first();
        map.insert(QStringLiteral("version"), release.version());
        map.insert(QStringLiteral("released"), release.timestamp());
        map.insert(QStringLiteral("releaseNotes"), styled(release.description()));
        QVariantList history;
        for (const AppStream::Release &r : releases.mid(0, 6)) {
            history << QVariantMap{{QStringLiteral("version"), r.version()},
                                   {QStringLiteral("released"), r.timestamp()},
                                   {QStringLiteral("notes"), styled(r.description())}};
        }
        map.insert(QStringLiteral("releases"), history);
    }
    return map;
}

QVariantList Store::apps(const QStringList &names) const
{
    QVariantList out;
    for (const QString &name : names) {
        if (name.startsWith(snapPrefix)) {
            const QVariantMap snap = m_snapInfo.value(name.mid(snapPrefix.size()));
            if (!snap.isEmpty()) {
                out << snap;
            }
            continue;
        }
        const QString id = componentFor(name);
        if (!id.isEmpty()) {
            out << brief(m_apps[id]);
        }
    }
    return out;
}

QVariantList Store::inCategories(const QStringList &categories, int limit, const QStringList &except) const
{
    QVariantList out;
    for (const QString &id : m_ordered) {
        const AppStream::Component &component = m_apps[id];
        if (except.contains(debPrefix + id)) {
            continue;
        }
        const QStringList theirs = component.categories();
        const bool in = std::any_of(categories.begin(), categories.end(), [&](const QString &c) {
            return theirs.contains(c);
        });
        if (!in || iconOf(component).isEmpty()) {
            continue;
        }
        out << brief(component);
        if (limit > 0 && out.size() >= limit) {
            break;
        }
    }
    return out;
}

QVariantList Store::search(const QString &text, int limit) const
{
    const QString term = text.trimmed();
    if (term.isEmpty() || !m_pool) {
        return {};
    }
    // AppStream's own search, which weighs names over summaries over descriptions; its
    // matches kept only if they are apps here.
    QList<AppStream::Component> found;
    for (const AppStream::Component &component : m_pool->search(term)) {
        if (m_apps.contains(component.id())) {
            found << m_apps[component.id()];
        }
    }
    // Names that begin with what was typed first, then AppStream's order.
    std::stable_sort(found.begin(), found.end(), [&](const AppStream::Component &a, const AppStream::Component &b) {
        const bool aa = a.name().startsWith(term, Qt::CaseInsensitive);
        const bool bb = b.name().startsWith(term, Qt::CaseInsensitive);
        return aa && !bb;
    });
    QVariantList out;
    QSet<QString> seen;
    for (const AppStream::Component &component : std::as_const(found)) {
        if (seen.contains(component.id())) {
            continue;
        }
        seen.insert(component.id());
        out << brief(component);
        if (out.size() >= limit) {
            break;
        }
    }
    return out;
}

QStringList Store::suggestions(const QString &text, int limit) const
{
    const QString term = text.trimmed().toLower();
    if (term.isEmpty()) {
        return {};
    }
    QStringList first;
    QStringList second;
    for (const QString &id : m_ordered) {
        const QString name = m_apps[id].name().toLower();
        if (name.startsWith(term)) {
            if (!first.contains(name)) {
                first << name;
            }
        } else if (name.contains(QLatin1Char(' ') + term) && !second.contains(name)) {
            second << name;
        }
        if (first.size() >= limit) {
            break;
        }
    }
    QStringList out{term};
    for (const QString &name : first + second) {
        if (out.size() >= limit) {
            break;
        }
        if (!out.contains(name)) {
            out << name;
        }
    }
    return out;
}

void Store::searchSnaps(const QString &text)
{
    if (!Snapd::available() || text.trimmed().isEmpty()) {
        Q_EMIT snapsFound(text, {});
        return;
    }
    const QString path = QStringLiteral("/v2/find?q=") + QString::fromUtf8(QUrl::toPercentEncoding(text.trimmed()));
    m_snapd->get(path, [this, text](const Snapd::Reply &reply) {
        QVariantList found;
        for (const QJsonValue &value : reply.json.object().value(QStringLiteral("result")).toArray()) {
            const QJsonObject snap = value.toObject();
            if (snap.value(QStringLiteral("type")).toString() != QLatin1String("app")) {
                continue;
            }
            const QVariantMap map = snapBrief(snap);
            m_snapInfo.insert(map.value(QStringLiteral("package")).toString(), map);
            found << map;
        }
        Q_EMIT snapsFound(text, found);
    });
}

QString Store::keyForLink(const QString &link) const
{
    QString rest = link;
    if (rest.startsWith(QStringLiteral("snap:"))) {
        rest = rest.mid(5);
        while (rest.startsWith(QLatin1Char('/'))) {
            rest.remove(0, 1);
        }
        return rest.isEmpty() ? QString() : snapPrefix + rest;
    }
    if (rest.startsWith(QStringLiteral("appstream:"))) {
        rest = rest.mid(10);
        while (rest.startsWith(QLatin1Char('/'))) {
            rest.remove(0, 1);
        }
    }
    const QString id = componentFor(rest);
    return id.isEmpty() ? QString() : debPrefix + id;
}

// ---- what is installed and what has updates ------------------------------------------

void Store::readInstalled()
{
    if (!canInstall()) {
        return;
    }
    Transaction *t = Daemon::getPackages(Transaction::FilterInstalled);
    auto *found = new QHash<QString, QString>;
    connect(t, &Transaction::package, this, [found](Transaction::Info, const QString &id, const QString &) {
        found->insert(Transaction::packageName(id), Transaction::packageVersion(id));
    });
    connect(t, &Transaction::finished, this, [this, found](Transaction::Exit, uint) {
        m_installed = *found;
        delete found;
        rebuildUpdateRows();
        touch();
    });
}

void Store::readSnaps()
{
    if (!Snapd::available()) {
        return;
    }
    m_snapd->get(QStringLiteral("/v2/snaps"), [this](const Snapd::Reply &reply) {
        m_snapsInstalled.clear();
        m_snapRuntimes.clear();
        for (const QJsonValue &value : reply.json.object().value(QStringLiteral("result")).toArray()) {
            const QJsonObject snap = value.toObject();
            if (snap.value(QStringLiteral("type")).toString() != QLatin1String("app")) {
                continue;
            }
            const QString name = snap.value(QStringLiteral("name")).toString();
            if (snap.value(QStringLiteral("apps")).toArray().isEmpty()) {
                m_snapRuntimes.insert(name);
            }
            m_snapsInstalled.insert(name, snap.value(QStringLiteral("version")).toString());
            if (!m_snapInfo.contains(name)) {
                m_snapInfo.insert(name, snapBrief(snap));
                // What the store says of it, for its icon and screenshots.
                m_snapd->get(QStringLiteral("/v2/find?name=") + name, [this, name](const Snapd::Reply &found) {
                    const QJsonArray result = found.json.object().value(QStringLiteral("result")).toArray();
                    if (!result.isEmpty()) {
                        m_snapInfo.insert(name, snapBrief(result.first().toObject()));
                        rebuildUpdateRows();
                        touch();
                    }
                });
            }
        }
        rebuildUpdateRows();
        touch();
    });
}

bool Store::isSnapRuntime(const QString &name) const
{
    // Before the installed snaps are read, by their names: the platforms, bases and
    // themes apps are built on.
    static const QRegularExpression runtime(QStringLiteral("^(gnome-\\d|kf[56]-|core\\d*$|bare$|mesa-|gtk[23]?-common-themes$|gpu-2404|snapd)"));
    return m_snapRuntimes.contains(name) || runtime.match(name).hasMatch();
}

void Store::checkUpdates()
{
    checkUpdatesNow(true);
}

void Store::checkUpdatesNow(bool force)
{
    if (canInstall()) {
        // The package lists from the archive first; whatever comes of that, the updates.
        // Refreshing them holds the package manager for as long as it takes, and everything
        // asked of it in the meantime waits: on its own, the Store refreshes them only
        // once they are a day old, as the system's own check does.
        ++m_checking;
        Q_EMIT updatesChanged();
        auto *age = new QDBusPendingCallWatcher(Daemon::getTimeSinceAction(Transaction::RoleRefreshCache), this);
        connect(age, &QDBusPendingCallWatcher::finished, this, [this, force](QDBusPendingCallWatcher *watcher) {
            const QDBusPendingReply<uint> reply = *watcher;
            watcher->deleteLater();
            if (!force && !reply.isError() && reply.value() < staleAfter) {
                --m_checking;
                readUpdates();
                return;
            }
            Transaction *refresh = Daemon::refreshCache(false);
            connect(refresh, &Transaction::finished, this, [this](Transaction::Exit, uint) {
                --m_checking;
                readUpdates();
            });
        });
    }
    if (Snapd::available()) {
        checkSnapUpdates();
    }
}

void Store::checkSnapUpdates()
{
    ++m_checking;
    Q_EMIT updatesChanged();
    m_snapd->get(QStringLiteral("/v2/find?select=refresh"), [this](const Snapd::Reply &reply) {
        --m_checking;
        m_snapKnown = true;
        m_snapUpdates.clear();
        m_snapSystemUpdates.clear();
        for (const QJsonValue &value : reply.json.object().value(QStringLiteral("result")).toArray()) {
            const QJsonObject snap = value.toObject();
            const QVariantMap map = snapBrief(snap);
            const QString name = map.value(QStringLiteral("package")).toString();
            // Only apps are listed as apps; snapd itself, the bases and the themes
            // are the system's, and go with its row.
            if (snap.value(QStringLiteral("type")).toString() != QLatin1String("app")) {
                m_snapSystemUpdates << name;
                continue;
            }
            // What is known of it already (its store title and icon) is kept: the refresh's
            // answer gives little more than its name.
            QVariantMap update = m_snapInfo.value(name, map);
            update.insert(QStringLiteral("version"), map.value(QStringLiteral("version")));
            // When the version it updates to was released, on its channel.
            const QJsonObject channels = snap.value(QStringLiteral("channels")).toObject();
            const QString tracking = snap.value(QStringLiteral("tracking-channel")).toString();
            QJsonObject channel = channels.value(tracking.isEmpty() ? QStringLiteral("latest/stable") : tracking).toObject();
            if (channel.isEmpty()) {
                for (auto c = channels.constBegin(); c != channels.constEnd(); ++c) {
                    if (c.value().toObject().value(QStringLiteral("version")) == snap.value(QStringLiteral("version"))) {
                        channel = c.value().toObject();
                        break;
                    }
                }
            }
            update.insert(QStringLiteral("released"), QDateTime::fromString(channel.value(QStringLiteral("released-at")).toString(), Qt::ISODate));
            m_snapUpdates.insert(name, update);
        }
        rebuildUpdateRows();
        touch();
    });
}

void Store::readUpdates()
{
    ++m_checking;
    Q_EMIT updatesChanged();
    Transaction *t = Daemon::getUpdates();
    auto *found = new QHash<QString, QString>;
    connect(t, &Transaction::package, this, [found](Transaction::Info info, const QString &id, const QString &) {
        if (info != Transaction::InfoBlocked) {
            found->insert(Transaction::packageName(id), id);
        }
    });
    connect(t, &Transaction::finished, this, [this, found](Transaction::Exit, uint) {
        --m_checking;
        m_debKnown = true;
        m_debUpdates = *found;
        delete found;
        // What the updates of apps say of themselves.
        QStringList ids;
        for (auto it = m_debUpdates.constBegin(); it != m_debUpdates.constEnd(); ++it) {
            if (!appForUpdate(it.key()).isEmpty()) {
                ids << it.value();
            }
        }
        if (!ids.isEmpty()) {
            Transaction *details = Daemon::getUpdatesDetails(ids);
            connect(details, &Transaction::updateDetail, this,
                    [this](const QString &id, const QStringList &, const QStringList &, const QStringList &, const QStringList &,
                           const QStringList &, Transaction::Restart, const QString &text, const QString &changelog,
                           Transaction::UpdateState, const QDateTime &issued, const QDateTime &updated) {
                        m_updateNotes.insert(Transaction::packageName(id),
                                             {{QStringLiteral("text"), text.isEmpty() ? changelog : text},
                                              {QStringLiteral("date"), updated.isValid() ? updated : issued}});
                    });
            connect(details, &Transaction::finished, this, [this](Transaction::Exit, uint) {
                rebuildUpdateRows();
            });
        }
        rebuildUpdateRows();
        touch();
    });
}

QString Store::appForUpdate(const QString &package) const
{
    const QString id = m_idByPackage.value(package);
    if (id.isEmpty() || !m_apps.contains(id)) {
        return {};
    }
    // Apps the system keeps out of sight (KDE's Discover, which the Store stands in
    // for) are updated with the system, not listed.
    if (id.startsWith(QStringLiteral("org.kde.discover"))) {
        return {};
    }
    return id;
}

void Store::rebuildUpdateRows()
{
    QVariantList rows;
    QSet<QString> done;
    int system = 0;
    for (auto it = m_debUpdates.constBegin(); it != m_debUpdates.constEnd(); ++it) {
        const QString id = appForUpdate(it.key());
        if (id.isEmpty()) {
            ++system;
            continue;
        }
        if (done.contains(id)) {
            continue;
        }
        done.insert(id);
        const AppStream::Component &component = m_apps[id];
        const QVariantMap notes = m_updateNotes.value(it.key());
        // A Debian changelog's lines, without its own markup: its "== version ==" heading,
        // its signature line, and the stars before its entries, which become bullets.
        QStringList kept;
        for (QString line : notes.value(QStringLiteral("text")).toString().split(QLatin1Char('\n'))) {
            line = line.trimmed();
            if (line.isEmpty() || line.startsWith(QStringLiteral("==")) || line.startsWith(QStringLiteral("--"))) {
                continue;
            }
            if (line.startsWith(QLatin1Char('*')) || line.startsWith(QLatin1Char('-'))) {
                line = QStringLiteral("• ") + line.mid(1).trimmed();
            }
            kept << line;
        }
        QString text = kept.join(QLatin1Char('\n'));
        QDateTime date = notes.value(QStringLiteral("date")).toDateTime();
        const QList<AppStream::Release> releases = component.releasesPlain().entries();
        if (text.isEmpty() && !releases.isEmpty()) {
            text = QString(releases.first().description()).remove(QRegularExpression(QStringLiteral("<[^>]+>"))).simplified();
        }
        if (!date.isValid() && !releases.isEmpty()) {
            date = releases.first().timestamp();
        }
        rows << QVariantMap{
            {QStringLiteral("key"), debPrefix + id},
            {QStringLiteral("kind"), QStringLiteral("deb")},
            {QStringLiteral("name"), component.name()},
            {QStringLiteral("icon"), iconOf(component)},
            {QStringLiteral("date"), date},
            // Without the package's epoch ("4:") and Ubuntu's own revision ("-0ubuntu0.26.04.1").
            {QStringLiteral("version"), Transaction::packageVersion(it.value()).remove(QRegularExpression(QStringLiteral("^\\d+:"))).remove(QRegularExpression(QStringLiteral("-[^-]*ubuntu.*$")))},
            {QStringLiteral("notes"), text},
        };
    }
    int snapSystem = 0;
    for (auto it = m_snapUpdates.constBegin(); it != m_snapUpdates.constEnd(); ++it) {
        // A runtime goes with the system's row.
        if (isSnapRuntime(it.key())) {
            ++snapSystem;
            continue;
        }
        // Its store title and icon, once the store has said them.
        QVariantMap snap = it.value();
        const QVariantMap known = m_snapInfo.value(it.key());
        if (!known.isEmpty()) {
            snap.insert(QStringLiteral("name"), known.value(QStringLiteral("name")));
            if (!known.value(QStringLiteral("icon")).toString().isEmpty()) {
                snap.insert(QStringLiteral("icon"), known.value(QStringLiteral("icon")));
            }
            // When the version it updates to came out, from the store's channels.
            if (!snap.value(QStringLiteral("released")).toDateTime().isValid()) {
                snap.insert(QStringLiteral("released"),
                            known.value(QStringLiteral("releases")).toMap().value(snap.value(QStringLiteral("version")).toString()));
            }
        }
        const bool dated = snap.value(QStringLiteral("released")).toDateTime().isValid();
        rows << QVariantMap{
            {QStringLiteral("key"), snap.value(QStringLiteral("key"))},
            {QStringLiteral("kind"), QStringLiteral("snap")},
            {QStringLiteral("name"), snap.value(QStringLiteral("name"))},
            {QStringLiteral("icon"), snap.value(QStringLiteral("icon"))},
            {QStringLiteral("date"), snap.value(QStringLiteral("released"))},
            {QStringLiteral("version"), snap.value(QStringLiteral("version"))},
            // Under a date, the version it brings; with none, the version is the date's line
            // already, and not said twice.
            {QStringLiteral("notes"), dated ? QStringLiteral("Version %1").arg(snap.value(QStringLiteral("version")).toString()) : QString()},
        };
    }
    std::sort(rows.begin(), rows.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("name")).toString().compare(b.toMap().value(QStringLiteral("name")).toString(), Qt::CaseInsensitive) < 0;
    });
    system += m_snapSystemUpdates.size() + snapSystem;
    if (system > 0) {
        rows << QVariantMap{
            {QStringLiteral("key"), systemKey},
            {QStringLiteral("kind"), QStringLiteral("system")},
            {QStringLiteral("name"), QStringLiteral("System Components")},
            {QStringLiteral("icon"), QStringLiteral("image://icon/preferences-system")},
            {QStringLiteral("date"), QVariant()},
            {QStringLiteral("version"), QString()},
            {QStringLiteral("notes"), system == 1 ? QStringLiteral("1 package of the system has an update.")
                                                  : QStringLiteral("%1 packages of the system have updates.").arg(system)},
        };
    }
    m_updateRows = rows;
    Q_EMIT updatesChanged();
    noteUpdateCount();
}

void Store::noteUpdateCount()
{
    // Not while a look for updates is still going, nor before the catalogue is read (an
    // app's update would be counted with the system's until then): the number would be
    // one the Updates page never shows.
    if (!m_ready || m_checking > 0 || (canInstall() && !m_debKnown) || (Snapd::available() && !m_snapKnown)) {
        return;
    }
    const int count = m_updateRows.size();
    QDir().mkpath(QFileInfo(updateCountFile()).path());
    QSaveFile file(updateCountFile());
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QByteArray::number(count) + '\n');
        file.commit();
    }
    Q_EMIT updateCountNoted(count);
}

// ---- the state of one app ------------------------------------------------------------

QString Store::stateOf(const QString &key) const
{
    const auto job = m_jobs.constFind(key);
    if (job != m_jobs.constEnd()) {
        return job->action == QLatin1String("install") ? QStringLiteral("installing")
             : job->action == QLatin1String("remove") ? QStringLiteral("removing")
                                                      : QStringLiteral("updating");
    }
    if (key == systemKey) {
        return QStringLiteral("update");
    }
    if (key.startsWith(snapPrefix)) {
        const QString name = key.mid(snapPrefix.size());
        if (!Snapd::available()) {
            return QStringLiteral("unavailable");
        }
        if (m_snapUpdates.contains(name)) {
            return QStringLiteral("update");
        }
        return m_snapsInstalled.contains(name) ? QStringLiteral("installed") : QStringLiteral("available");
    }
    const QString id = componentFor(key);
    if (id.isEmpty()) {
        return QStringLiteral("unavailable");
    }
    const AppStream::Component &component = m_apps[id];
    for (const QString &package : component.packageNames()) {
        if (m_debUpdates.contains(package)) {
            return QStringLiteral("update");
        }
    }
    if (isInstalled(component)) {
        return QStringLiteral("installed");
    }
    return canInstall() ? QStringLiteral("available") : QStringLiteral("unavailable");
}

double Store::progressOf(const QString &key) const
{
    return m_jobs.value(key).progress;
}

// ---- installing, removing, updating --------------------------------------------------

void Store::install(const QString &key)
{
    if (m_jobs.contains(key)) {
        return;
    }
    if (key.startsWith(snapPrefix)) {
        runSnap(key, QStringLiteral("install"));
    } else {
        runDeb(key, QStringLiteral("install"));
    }
}

void Store::remove(const QString &key)
{
    if (m_jobs.contains(key)) {
        return;
    }
    if (key.startsWith(snapPrefix)) {
        runSnap(key, QStringLiteral("remove"));
    } else {
        runDeb(key, QStringLiteral("remove"));
    }
}

void Store::update(const QString &key)
{
    if (m_jobs.contains(key)) {
        return;
    }
    if (key.startsWith(snapPrefix)) {
        runSnap(key, QStringLiteral("update"));
    } else {
        runDeb(key, QStringLiteral("update"));
    }
}

void Store::updateAll()
{
    for (const QVariant &row : std::as_const(m_updateRows)) {
        update(row.toMap().value(QStringLiteral("key")).toString());
    }
}

void Store::cancel(const QString &key)
{
    const auto job = m_jobs.constFind(key);
    if (job == m_jobs.constEnd()) {
        return;
    }
    if (job->transaction && job->transaction->allowCancel()) {
        job->transaction->cancel();
    } else if (!job->change.isEmpty()) {
        m_snapd->post(QStringLiteral("/v2/changes/") + job->change, R"({"action":"abort"})", [](const Snapd::Reply &) {});
    }
}

void Store::runDeb(const QString &key, const QString &action)
{
    QStringList packages;
    if (key == systemKey) {
        // Every update that is not an app's.
        for (auto it = m_debUpdates.constBegin(); it != m_debUpdates.constEnd(); ++it) {
            if (appForUpdate(it.key()).isEmpty()) {
                packages << it.value();
            }
        }
        // And the snaps that are the system's (snapd, bases, themes, and the runtimes apps
        // use), refreshed by snapd on its own, beside the packages.
        QStringList systemSnaps = m_snapSystemUpdates;
        for (auto it = m_snapUpdates.constBegin(); it != m_snapUpdates.constEnd(); ++it) {
            if (isSnapRuntime(it.key())) {
                systemSnaps << it.key();
            }
        }
        if (!systemSnaps.isEmpty()) {
            QJsonArray names;
            for (const QString &name : std::as_const(systemSnaps)) {
                names.append(name);
            }
            m_snapd->post(QStringLiteral("/v2/snaps"),
                          QJsonDocument(QJsonObject{{QStringLiteral("action"), QStringLiteral("refresh")}, {QStringLiteral("snaps"), names}}).toJson(QJsonDocument::Compact),
                          [](const Snapd::Reply &) {});
            m_snapSystemUpdates.clear();
            m_snapUpdates.removeIf([this](QHash<QString, QVariantMap>::iterator entry) { return isSnapRuntime(entry.key()); });
            if (packages.isEmpty()) {
                rebuildUpdateRows();
                touch();
            }
        }
    } else {
        const QString id = componentFor(key);
        if (id.isEmpty()) {
            return;
        }
        if (action == QLatin1String("update")) {
            for (const QString &package : m_apps[id].packageNames()) {
                if (m_debUpdates.contains(package)) {
                    packages << m_debUpdates.value(package);
                }
            }
        } else {
            packages = m_apps[id].packageNames();
        }
    }
    if (packages.isEmpty()) {
        return;
    }
    m_jobs.insert(key, Job{action, -1, nullptr, {}});
    touch();

    if (action == QLatin1String("update")) {
        watchTransaction(key, Daemon::updatePackages(packages), action);
        return;
    }
    // Installing and removing go by the packages' ids, which the names are resolved to
    // first: the newest for this machine not yet installed, or the one installed.
    Transaction *resolve = Daemon::resolve(packages, action == QLatin1String("install")
        ? Transaction::Filters(Transaction::FilterNotInstalled) | Transaction::FilterArch | Transaction::FilterNewest
        : Transaction::Filters(Transaction::FilterInstalled));
    auto *ids = new QStringList;
    connect(resolve, &Transaction::package, this, [ids](Transaction::Info, const QString &id, const QString &) {
        ids->append(id);
    });
    connect(resolve, &Transaction::errorCode, this, [this, key, action](Transaction::Error error, const QString &details) {
        endJob(key, action, words(error, details));
    });
    connect(resolve, &Transaction::finished, this, [this, key, action, ids](Transaction::Exit exit, uint) {
        const QStringList found = *ids;
        delete ids;
        if (!m_jobs.contains(key)) {
            return; // it failed already
        }
        if (exit != Transaction::ExitSuccess || found.isEmpty()) {
            endJob(key, action, action == QLatin1String("install")
                ? QStringLiteral("The package manager does not have it for this computer.")
                : QStringLiteral("It is not installed."));
            return;
        }
        watchTransaction(key, action == QLatin1String("install") ? Daemon::installPackages(found)
                                                                  : Daemon::removePackages(found, false, false), action);
    });
}

void Store::watchTransaction(const QString &key, Transaction *transaction, const QString &action)
{
    m_jobs[key].transaction = transaction;
    connect(transaction, &Transaction::percentageChanged, this, [this, key, transaction] {
        if (!m_jobs.contains(key)) {
            return;
        }
        const uint percent = transaction->percentage();
        m_jobs[key].progress = percent > 100 ? -1 : percent / 100.0;
        touch();
    });
    auto *error = new QString;
    connect(transaction, &Transaction::errorCode, this, [error](Transaction::Error code, const QString &details) {
        *error = words(code, details);
    });
    connect(transaction, &Transaction::finished, this, [this, key, action, error](Transaction::Exit exit, uint) {
        QString why = *error;
        delete error;
        if (exit == Transaction::ExitSuccess) {
            why.clear();
        } else if (why.isEmpty()) {
            why = exit == Transaction::ExitCancelled ? QStringLiteral("It was cancelled.") : QStringLiteral("Something went wrong.");
        }
        endJob(key, action, why);
        // What is installed and what has updates, as the package manager now has them.
        readInstalled();
        if (action != QLatin1String("install")) {
            readUpdates();
        }
    });
}

void Store::runSnap(const QString &key, const QString &action)
{
    const QString name = key.mid(snapPrefix.size());
    QJsonObject body{{QStringLiteral("action"), action == QLatin1String("update") ? QStringLiteral("refresh") : action}};
    if (action == QLatin1String("install")
        && m_snapInfo.value(name).value(QStringLiteral("confinement")).toString() == QLatin1String("classic")) {
        body.insert(QStringLiteral("classic"), true);
    }
    m_jobs.insert(key, Job{action, -1, nullptr, {}});
    touch();
    m_snapd->post(QStringLiteral("/v2/snaps/") + name, QJsonDocument(body).toJson(QJsonDocument::Compact),
                  [this, key, action](const Snapd::Reply &reply) {
                      const QString change = reply.json.object().value(QStringLiteral("change")).toString();
                      if (!reply.error.isEmpty() || change.isEmpty()) {
                          endJob(key, action, reply.error.isEmpty() ? QStringLiteral("snapd did not take it on.") : reply.error);
                          return;
                      }
                      if (m_jobs.contains(key)) {
                          m_jobs[key].change = change;
                      }
                      followChange(key, change);
                  });
}

void Store::followChange(const QString &key, const QString &change)
{
    m_snapd->get(QStringLiteral("/v2/changes/") + change, [this, key, change](const Snapd::Reply &reply) {
        if (!m_jobs.contains(key)) {
            return;
        }
        const QString action = m_jobs[key].action;
        const QJsonObject result = reply.json.object().value(QStringLiteral("result")).toObject();
        double done = 0;
        double total = 0;
        for (const QJsonValue &task : result.value(QStringLiteral("tasks")).toArray()) {
            const QJsonObject progress = task.toObject().value(QStringLiteral("progress")).toObject();
            done += progress.value(QStringLiteral("done")).toDouble();
            total += progress.value(QStringLiteral("total")).toDouble();
        }
        m_jobs[key].progress = total > 0 ? done / total : -1;
        touch();
        if (result.value(QStringLiteral("ready")).toBool()) {
            const QString status = result.value(QStringLiteral("status")).toString();
            endJob(key, action, status == QLatin1String("Done") ? QString()
                               : result.value(QStringLiteral("err")).toString().isEmpty() ? status
                               : result.value(QStringLiteral("err")).toString());
            readSnaps();
            if (action == QLatin1String("update")) {
                m_snapUpdates.remove(key.mid(snapPrefix.size()));
                rebuildUpdateRows();
            }
            return;
        }
        if (!reply.error.isEmpty() && reply.status != 200) {
            endJob(key, action, reply.error);
            return;
        }
        QTimer::singleShot(changePollMs, this, [this, key, change] {
            followChange(key, change);
        });
    });
}

void Store::endJob(const QString &key, const QString &action, const QString &error)
{
    if (!m_jobs.contains(key)) {
        return;
    }
    m_jobs.remove(key);
    touch();
    if (error.isEmpty()) {
        Q_EMIT finished(key, action);
    } else {
        Q_EMIT failed(key, action, error);
    }
}

// ---- opening --------------------------------------------------------------------------

void Store::open(const QString &key)
{
    KService::Ptr service;
    if (key.startsWith(snapPrefix)) {
        const QString name = key.mid(snapPrefix.size());
        const QStringList entries = QDir(snapEntries).entryList({name + QStringLiteral("_*.desktop")}, QDir::Files);
        if (!entries.isEmpty()) {
            service = KService::serviceByStorageId(entries.first());
            if (!service) {
                service = KService::Ptr(new KService(snapEntries + QLatin1Char('/') + entries.first()));
            }
        }
    } else {
        const QString id = componentFor(key);
        if (id.isEmpty()) {
            return;
        }
        QStringList desktopIds = m_apps[id].launchable(AppStream::Launchable::KindDesktopId).entries();
        if (desktopIds.isEmpty()) {
            desktopIds << id;
        }
        for (const QString &desktopId : std::as_const(desktopIds)) {
            service = KService::serviceByStorageId(desktopId);
            if (service) {
                break;
            }
        }
    }
    if (!service) {
        Q_EMIT failed(key, QStringLiteral("open"), QStringLiteral("Its launcher entry could not be found."));
        return;
    }
    auto *job = new KIO::ApplicationLauncherJob(service);
    job->start();
}

void Store::openUrl(const QString &url)
{
    QDesktopServices::openUrl(QUrl(url));
}

void Store::fetchDetails(const QString &key)
{
    if (key.startsWith(snapPrefix) || !canInstall()) {
        return;
    }
    const QString id = componentFor(key);
    if (id.isEmpty()) {
        return;
    }
    const QString package = m_apps[id].packageNames().value(0);
    Transaction *resolve = Daemon::resolve(package, Transaction::Filters(Transaction::FilterNewest) | Transaction::FilterArch);
    auto *ids = new QStringList;
    connect(resolve, &Transaction::package, this, [ids](Transaction::Info, const QString &packageId, const QString &) {
        ids->append(packageId);
    });
    connect(resolve, &Transaction::finished, this, [this, key, ids](Transaction::Exit, uint) {
        const QStringList found = *ids;
        delete ids;
        if (found.isEmpty()) {
            return;
        }
        Transaction *details = Daemon::getDetails(found.first());
        connect(details, &Transaction::details, this, [this, key](const PackageKit::Details &values) {
            // PackageKit gives the size installed as "size", and newer ones the download's
            // too; the Store's Size is what it takes on the disk.
            double size = double(values.size());
            if (size <= 0) {
                size = values.value(QStringLiteral("download-size")).toDouble();
            }
            Q_EMIT detailsFetched(key, {{QStringLiteral("size"), size},
                                        {QStringLiteral("version"), Transaction::packageVersion(values.packageId())},
                                        {QStringLiteral("license"), values.license()}});
        });
    });
}

void Store::copyText(const QString &text)
{
    QGuiApplication::clipboard()->setText(text);
}
