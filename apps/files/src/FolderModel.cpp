#include "FolderModel.h"

#include "Format.h"
#include "Icons.h"

#include <KApplicationTrader>
#include <KCoreDirLister>
#include <KIO/FileSystemFreeSpaceJob>
#include <KIO/Job>
#include <KIO/UDSEntry>
#include <KService>
#include <KSycoca>

#include <QCollator>
#include <functional>
#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>
#include <QTimer>

#include <sys/stat.h>

namespace
{
// Files's names for its places, and where KIO has them.
const QString recentsScheme = QStringLiteral("recents");
const QString applicationsScheme = QStringLiteral("applications");

QUrl listingUrl(const QUrl &url)
{
    if (url.scheme() == recentsScheme) {
        return QUrl(QStringLiteral("recentlyused:/files"));
    }
    return url;
}

QUrl normalised(const QUrl &url)
{
    QUrl clean = url.adjusted(QUrl::StripTrailingSlash | QUrl::NormalizePathSegments);
    if (clean.path().isEmpty()) {
        clean.setPath(QStringLiteral("/"));
    }
    return clean;
}

QUrl parentOf(const QUrl &url)
{
    return normalised(url.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash));
}

const QCollator &collator()
{
    static QCollator made = [] {
        QCollator c;
        c.setNumericMode(true);
        c.setCaseSensitivity(Qt::CaseInsensitive);
        return c;
    }();
    return made;
}

bool isVirtualScheme(const QString &scheme)
{
    static const QStringList schemes{
        QStringLiteral("recents"), QStringLiteral("recentlyused"), QStringLiteral("applications"),
        QStringLiteral("filenamesearch"), QStringLiteral("baloosearch"), QStringLiteral("tags"),
        QStringLiteral("timeline"), QStringLiteral("remote"), QStringLiteral("activities"),
    };
    return schemes.contains(scheme);
}
}

FolderModel::FolderModel(QObject *parent)
    : QAbstractListModel(parent)
    , m_lister(new KCoreDirLister(this))
{
    // Every item is listed; the hidden ones are left out here, so that showing them does
    // not list the folder again.
    m_lister->setShowHiddenFiles(true);
    m_lister->setDelayedMimeTypes(false);

    connect(m_lister, &KCoreDirLister::itemsAdded, this, &FolderModel::addItems);
    connect(m_lister, &KCoreDirLister::itemsDeleted, this, &FolderModel::removeItems);
    connect(m_lister, &KCoreDirLister::refreshItems, this, &FolderModel::refreshItems);
    connect(m_lister, &KCoreDirLister::started, this, [this] {
        setLoading(true);
    });
    connect(m_lister, qOverload<>(&KCoreDirLister::completed), this, [this] {
        setLoading(false);
        const KFileItem root = m_lister->rootItem();
        if (!root.isNull()) {
            m_rootItem = root;
            Q_EMIT iconNameChanged();
        }
        const bool writable = !isVirtual() && !isTrash() && (m_rootItem.isNull() || m_rootItem.isWritable());
        if (writable != m_writable) {
            m_writable = writable;
            Q_EMIT writableChanged();
        }
        applyPendingSelection();
    });
    connect(m_lister, qOverload<>(&KCoreDirLister::canceled), this, [this] {
        setLoading(false);
    });
    connect(m_lister, &KCoreDirLister::listingDirCompleted, this, [this](const QUrl &dir) {
        if (m_expanding.remove(normalised(dir))) {
            scheduleRebuild();
        }
    });
    connect(m_lister, &KCoreDirLister::clear, this, [this] {
        m_dirs.clear();
        scheduleRebuild();
    });
    connect(m_lister, &KCoreDirLister::clearDir, this, [this](const QUrl &dir) {
        m_dirs.remove(normalised(dir));
        scheduleRebuild();
    });
    connect(m_lister, &KCoreDirLister::redirection, this, [this](const QUrl &from, const QUrl &to) {
        if (normalised(from) != normalised(m_listedUrl)) {
            return;
        }
        const bool alias = QUrl(m_url).scheme() == recentsScheme;
        m_dirs.insert(normalised(to), m_dirs.take(normalised(from)));
        m_listedUrl = to;
        if (!alias) {
            m_url = to.toString();
            Q_EMIT urlChanged();
            Q_EMIT redirected(m_url);
        }
    });
    connect(m_lister, &KCoreDirLister::jobError, this, [this](KIO::Job *job) {
        m_errorText = job->errorString();
        Q_EMIT errorTextChanged();
        setLoading(false);
    });
    connect(Thumbnails::self(), &Thumbnails::ready, this, [this](const QUrl &url) {
        const int row = m_rowOf.value(url, -1);
        if (row >= 0) {
            const QModelIndex at = index(row);
            Q_EMIT dataChanged(at, at, {ThumbnailRole});
        }
    });
    connect(KSycoca::self(), &KSycoca::databaseChanged, this, [this] {
        if (QUrl(m_url).scheme() == applicationsScheme) {
            listApplications();
        }
    });
}

FolderModel::~FolderModel() = default;

int FolderModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

QHash<int, QByteArray> FolderModel::roleNames() const
{
    return {
        {NameRole, "name"},
        {UrlRole, "url"},
        {IconNameRole, "iconName"},
        {IsDirRole, "isDir"},
        {SizeTextRole, "sizeText"},
        {ModifiedTextRole, "modifiedText"},
        {KindRole, "kind"},
        {LevelRole, "level"},
        {ExpandedRole, "expanded"},
        {SelectedRole, "selected"},
        {HiddenRole, "hidden"},
        {ThumbnailRole, "thumbnail"},
        {MimeTypeRole, "mimeType"},
        {IsLinkRole, "isLink"},
        {LocalPathRole, "localPath"},
        {CanThumbnailRole, "canThumbnail"},
        {ExpandingRole, "expanding"},
        {SectionRole, "section"},
        {GroupIndexRole, "groupIndex"},
        {GroupRowRole, "groupRow"},
    };
}

QVariant FolderModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_rows.size()) {
        return {};
    }
    const Entry &entry = m_rows.at(index.row());
    const KFileItem &item = entry.item;
    switch (role) {
    case Qt::DisplayRole:
    case NameRole:
        return item.text();
    case UrlRole:
        return item.url().toString();
    case IconNameRole:
        return item.iconName();
    case IsDirRole:
        return item.isDir();
    case SizeTextRole:
        return item.isDir() ? QStringLiteral("--") : Format::size(item.size());
    case ModifiedTextRole:
        return Format::date(item.time(KFileItem::ModificationTime));
    case KindRole:
        return kindOf(item);
    case LevelRole:
        return entry.level;
    case ExpandedRole:
        return m_expanded.contains(normalised(item.url()));
    case ExpandingRole:
        return m_expanding.contains(normalised(item.url()));
    case SelectedRole:
        return m_selected.contains(item.url());
    case HiddenRole:
        return item.isHidden();
    case ThumbnailRole:
        return Thumbnails::self()->source(item.url());
    case CanThumbnailRole:
        return Thumbnails::canMake(item);
    case MimeTypeRole:
        return item.mimetype();
    case IsLinkRole:
        return item.isLink();
    case LocalPathRole:
        return item.localPath();
    case SectionRole:
        return m_groupTitles.value(entry.group);
    case GroupIndexRole:
        return entry.group;
    case GroupRowRole:
        return entry.groupRow;
    }
    return {};
}

QString FolderModel::kindOf(const KFileItem &item) const
{
    if (item.isDir()) {
        return QStringLiteral("Folder");
    }
    if (item.mimetype() == QLatin1String("application/x-desktop") && QUrl(m_url).scheme() == applicationsScheme) {
        return QStringLiteral("Application");
    }
    // WaveOS's own name for the kind, where it has one ("Log File", not "Application log").
    const QString named = Format::kind(item.mimetype(), item.name());
    if (!named.isEmpty()) {
        return named;
    }
    QString comment = item.mimeComment();
    if (!comment.isEmpty()) {
        comment[0] = comment.at(0).toUpper();
    }
    return comment;
}

QString FolderModel::url() const
{
    return m_url;
}

void FolderModel::setUrl(const QString &url)
{
    if (url == m_url) {
        return;
    }
    m_url = url;
    m_selected.clear();
    m_pendingSelection.clear();
    m_expanded.clear();
    m_expanding.clear();
    m_current = QUrl();
    m_anchor = QUrl();
    m_rootItem = KFileItem();
    if (!m_errorText.isEmpty()) {
        m_errorText.clear();
        Q_EMIT errorTextChanged();
    }
    Q_EMIT urlChanged();
    Q_EMIT iconNameChanged();
    Q_EMIT selectionChanged();
    Q_EMIT currentRowChanged();
    openListing();
}

void FolderModel::openListing()
{
    m_dirs.clear();
    beginResetModel();
    m_rows.clear();
    m_rowOf.clear();
    endResetModel();
    Q_EMIT countChanged();

    const QUrl url = QUrl(m_url);
    m_writable = false;
    Q_EMIT writableChanged();
    if (m_url.isEmpty()) {
        m_lister->stop();
        return;
    }
    if (url.scheme() == applicationsScheme) {
        m_lister->stop();
        m_listedUrl = url;
        listApplications();
        return;
    }
    m_listedUrl = listingUrl(url);
    m_lister->openUrl(m_listedUrl, KCoreDirLister::NoFlags);
    updateFreeSpace();
}

void FolderModel::listApplications()
{
    // Every app that is shown in the launcher, as a folder of apps: each an item of its
    // own, its name and icon the app's, which opens the app.
    KFileItemList items;
    const KService::List apps = KApplicationTrader::query([](const KService::Ptr &service) {
        return !service->noDisplay() && service->showOnCurrentPlatform() && service->showInCurrentDesktop()
            && !service->exec().isEmpty();
    });
    QSet<QString> seen;
    for (const KService::Ptr &app : apps) {
        if (seen.contains(app->name())) {
            continue;
        }
        seen.insert(app->name());
        KIO::UDSEntry entry;
        entry.reserve(7);
        entry.fastInsert(KIO::UDSEntry::UDS_NAME, app->name());
        entry.fastInsert(KIO::UDSEntry::UDS_DISPLAY_NAME, app->name());
        entry.fastInsert(KIO::UDSEntry::UDS_ICON_NAME, app->icon().isEmpty() ? QStringLiteral("application-x-executable") : app->icon());
        entry.fastInsert(KIO::UDSEntry::UDS_MIME_TYPE, QStringLiteral("application/x-desktop"));
        entry.fastInsert(KIO::UDSEntry::UDS_FILE_TYPE, S_IFREG);
        entry.fastInsert(KIO::UDSEntry::UDS_LOCAL_PATH, app->entryPath());
        const QFileInfo info(app->entryPath());
        entry.fastInsert(KIO::UDSEntry::UDS_SIZE, info.size());
        entry.fastInsert(KIO::UDSEntry::UDS_MODIFICATION_TIME, info.lastModified().toSecsSinceEpoch());
        items.append(KFileItem(entry, QUrl::fromLocalFile(app->entryPath())));
    }
    m_dirs.insert(normalised(m_listedUrl), items);
    rebuild();
    setLoading(false);
    applyPendingSelection();
}

void FolderModel::updateFreeSpace()
{
    const QUrl url = QUrl(m_url);
    if (url.scheme() != QLatin1String("file")) {
        if (m_freeSpace != -1) {
            m_freeSpace = -1;
            Q_EMIT freeSpaceChanged();
        }
        return;
    }
    auto *job = KIO::fileSystemFreeSpace(url);
    const QString asked = m_url;
    connect(job, &KJob::result, this, [this, job, asked] {
        if (asked != m_url || job->error()) {
            return;
        }
        m_freeSpace = qint64(job->availableSize());
        Q_EMIT freeSpaceChanged();
    });
}

QString FolderModel::title() const
{
    const QUrl url(m_url);
    const QString scheme = url.scheme();
    if (scheme == recentsScheme || scheme == QLatin1String("recentlyused")) {
        return QStringLiteral("Recents");
    }
    if (scheme == applicationsScheme) {
        return QStringLiteral("Applications");
    }
    if (scheme == QLatin1String("trash")) {
        return QStringLiteral("Trash");
    }
    if (scheme == QLatin1String("remote")) {
        return QStringLiteral("Network");
    }
    if (scheme == QLatin1String("filenamesearch")) {
        return QStringLiteral("Searching");
    }
    if (scheme == QLatin1String("file")) {
        const QString path = normalised(url).path();
        if (path == QLatin1String("/")) {
            return QStringLiteral("WaveOS");
        }
        if (path == QDir::homePath()) {
            return QDir(QDir::homePath()).dirName();
        }
    }
    const QString name = normalised(url).fileName();
    return name.isEmpty() ? url.host().isEmpty() ? url.toDisplayString() : url.host() : name;
}

QString FolderModel::iconName() const
{
    const QUrl url(m_url);
    if (url.scheme() == QLatin1String("trash")) {
        return QStringLiteral("user-trash");
    }
    if (!m_rootItem.isNull()) {
        return m_rootItem.iconName();
    }
    return QStringLiteral("folder");
}

bool FolderModel::loading() const
{
    return m_loading;
}

void FolderModel::setLoading(bool loading)
{
    if (loading != m_loading) {
        m_loading = loading;
        Q_EMIT loadingChanged();
    }
}

int FolderModel::count() const
{
    return m_rows.size();
}

bool FolderModel::showHidden() const
{
    return m_showHidden;
}

void FolderModel::setShowHidden(bool show)
{
    if (show != m_showHidden) {
        m_showHidden = show;
        Q_EMIT showHiddenChanged();
        rebuild();
    }
}

int FolderModel::sortColumn() const
{
    return m_sortColumn;
}

void FolderModel::setSortColumn(int column)
{
    if (column != m_sortColumn) {
        m_sortColumn = column;
        Q_EMIT sortChanged();
        rebuild();
    }
}

int FolderModel::sortOrder() const
{
    return m_sortOrder;
}

void FolderModel::setSortOrder(int order)
{
    if (order != m_sortOrder) {
        m_sortOrder = order;
        Q_EMIT sortChanged();
        rebuild();
    }
}

bool FolderModel::foldersFirst() const
{
    return m_foldersFirst;
}

void FolderModel::setFoldersFirst(bool first)
{
    if (first != m_foldersFirst) {
        m_foldersFirst = first;
        Q_EMIT sortChanged();
        rebuild();
    }
}

QString FolderModel::filter() const
{
    return m_filter;
}

void FolderModel::setFilter(const QString &filter)
{
    if (filter != m_filter) {
        m_filter = filter;
        Q_EMIT filterChanged();
        rebuild();
    }
}

bool FolderModel::isTrash() const
{
    return QUrl(m_url).scheme() == QLatin1String("trash");
}

bool FolderModel::isVirtual() const
{
    return isVirtualScheme(QUrl(m_url).scheme());
}

bool FolderModel::writable() const
{
    return m_writable;
}

QString FolderModel::errorText() const
{
    return m_errorText;
}

qint64 FolderModel::freeSpace() const
{
    return m_freeSpace;
}

int FolderModel::groupBy() const
{
    return m_groupBy;
}

void FolderModel::setGroupBy(int groupBy)
{
    if (groupBy != m_groupBy) {
        m_groupBy = groupBy;
        Q_EMIT groupByChanged();
        rebuild();
    }
}

QVariantList FolderModel::groups() const
{
    return m_groups;
}

FolderModel::GroupKey FolderModel::groupOf(const KFileItem &item) const
{
    if (m_groupBy == 1) {
        // The kinds Files groups by, each a few kinds of file together.
        if (item.isDir()) {
            return {0, QStringLiteral("Folders")};
        }
        const QString type = item.mimetype();
        if (type == QLatin1String("application/x-desktop") || type.startsWith(QLatin1String("application/x-executable"))
            || type == QLatin1String("application/x-pie-executable") || type == QLatin1String("application/vnd.flatpak.ref")) {
            return {0, QStringLiteral("Applications")};
        }
        if (type == QLatin1String("application/pdf")) {
            return {0, QStringLiteral("PDF Documents")};
        }
        if (type.startsWith(QLatin1String("image/"))) {
            return {0, QStringLiteral("Images")};
        }
        if (type.startsWith(QLatin1String("video/"))) {
            return {0, QStringLiteral("Movies")};
        }
        if (type.startsWith(QLatin1String("audio/"))) {
            return {0, QStringLiteral("Music")};
        }
        if (type.contains(QLatin1String("presentation")) || type.contains(QLatin1String("powerpoint"))) {
            return {0, QStringLiteral("Presentations")};
        }
        if (type.contains(QLatin1String("spreadsheet")) || type.contains(QLatin1String("excel")) || type == QLatin1String("text/csv")) {
            return {0, QStringLiteral("Spreadsheets")};
        }
        static const QStringList archives{
            QStringLiteral("application/zip"), QStringLiteral("application/x-tar"), QStringLiteral("application/x-compressed-tar"),
            QStringLiteral("application/gzip"), QStringLiteral("application/x-7z-compressed"), QStringLiteral("application/x-xz"),
            QStringLiteral("application/x-xz-compressed-tar"), QStringLiteral("application/x-bzip2"),
            QStringLiteral("application/x-bzip2-compressed-tar"), QStringLiteral("application/vnd.rar"),
            QStringLiteral("application/zstd"), QStringLiteral("application/x-zstd-compressed-tar"),
            QStringLiteral("application/vnd.debian.binary-package"), QStringLiteral("application/x-cd-image"),
        };
        if (archives.contains(type)) {
            return {0, QStringLiteral("Archives")};
        }
        if (item.currentMimeType().inherits(QStringLiteral("text/plain")) || type.contains(QLatin1String("document"))
            || type == QLatin1String("application/rtf") || type == QLatin1String("application/msword")) {
            return {0, QStringLiteral("Documents")};
        }
        return {0, QStringLiteral("Other")};
    }
    // By a date: the days just gone by name, then the months of this year, then years.
    QDateTime when;
    if (m_groupBy == 2) {
        when = item.time(KFileItem::AccessTime);
        if (!when.isValid()) {
            when = item.time(KFileItem::ModificationTime);
        }
    } else if (m_groupBy == 3) {
        when = item.time(KFileItem::ModificationTime);
    } else {
        when = item.time(KFileItem::CreationTime);
        if (!when.isValid()) {
            when = item.time(KFileItem::ModificationTime);
        }
    }
    if (!when.isValid()) {
        return {100000, QStringLiteral("Earlier")};
    }
    const QDate day = when.toLocalTime().date();
    const QDate today = QDate::currentDate();
    const qint64 ago = day.daysTo(today);
    if (ago <= 0) {
        return {0, QStringLiteral("Today")};
    }
    if (ago == 1) {
        return {1, QStringLiteral("Yesterday")};
    }
    if (ago <= 7) {
        return {2, QStringLiteral("Previous 7 Days")};
    }
    if (ago <= 30) {
        return {3, QStringLiteral("Previous 30 Days")};
    }
    if (day.year() == today.year()) {
        return {4 + (today.month() - day.month()), QLocale().standaloneMonthName(day.month())};
    }
    return {100 + (today.year() - day.year()), QString::number(day.year())};
}

bool FolderModel::groupBefore(const GroupKey &a, const GroupKey &b)
{
    if (a.rank != b.rank) {
        return a.rank < b.rank;
    }
    const bool aOther = a.title == QLatin1String("Other");
    const bool bOther = b.title == QLatin1String("Other");
    if (aOther != bOther) {
        return bOther;
    }
    return collator().compare(a.title, b.title) < 0;
}

void FolderModel::addItems(const QUrl &dir, const KFileItemList &items)
{
    KFileItemList &list = m_dirs[normalised(dir)];
    list.append(items);
    scheduleRebuild();
}

void FolderModel::removeItems(const KFileItemList &items)
{
    for (const KFileItem &item : items) {
        const QUrl dir = parentOf(item.url());
        auto found = m_dirs.find(dir);
        bool removed = false;
        if (found != m_dirs.end()) {
            removed = found->removeOne(item);
            if (!removed) {
                for (int i = 0; i < found->size(); ++i) {
                    if (found->at(i).url() == item.url()) {
                        found->removeAt(i);
                        removed = true;
                        break;
                    }
                }
            }
        }
        // Listed under another name (a search's results): looked for everywhere.
        if (!removed) {
            for (auto it = m_dirs.begin(); it != m_dirs.end(); ++it) {
                for (int i = 0; i < it->size(); ++i) {
                    if (it->at(i).url() == item.url()) {
                        it->removeAt(i);
                        removed = true;
                        break;
                    }
                }
                if (removed) {
                    break;
                }
            }
        }
        m_dirs.remove(normalised(item.url()));
        m_expanded.remove(normalised(item.url()));
    }
    scheduleRebuild();
}

void FolderModel::refreshItems(const QList<QPair<KFileItem, KFileItem>> &items)
{
    QList<int> changed;
    for (const auto &pair : items) {
        bool replaced = false;
        for (auto it = m_dirs.begin(); it != m_dirs.end() && !replaced; ++it) {
            for (int i = 0; i < it->size(); ++i) {
                if (it->at(i).url() == pair.first.url()) {
                    (*it)[i] = pair.second;
                    replaced = true;
                    break;
                }
            }
        }
        // Renamed: its selection follows it.
        if (pair.first.url() != pair.second.url() && m_selected.remove(pair.first.url())) {
            m_selected.insert(pair.second.url());
        }
    }
    scheduleRebuild();
}

void FolderModel::scheduleRebuild()
{
    if (m_rebuildScheduled) {
        return;
    }
    m_rebuildScheduled = true;
    // Many items come in a few at a time: the rows are worked out once for all of them.
    QTimer::singleShot(0, this, [this] {
        m_rebuildScheduled = false;
        rebuild();
        if (!m_loading) {
            applyPendingSelection();
        }
    });
}

bool FolderModel::lessThan(const KFileItem &a, const KFileItem &b) const
{
    if (m_foldersFirst && a.isDir() != b.isDir()) {
        return a.isDir();
    }
    const bool ascending = m_sortOrder == Qt::AscendingOrder;
    int order = 0;
    switch (m_sortColumn) {
    case 1: {
        const QDateTime ta = a.time(KFileItem::ModificationTime);
        const QDateTime tb = b.time(KFileItem::ModificationTime);
        order = ta < tb ? -1 : ta > tb ? 1 : 0;
        break;
    }
    case 2: {
        const qint64 sa = a.isDir() ? -1 : qint64(a.size());
        const qint64 sb = b.isDir() ? -1 : qint64(b.size());
        order = sa < sb ? -1 : sa > sb ? 1 : 0;
        break;
    }
    case 3:
        order = collator().compare(kindOf(a), kindOf(b));
        break;
    case 4: {
        const QDateTime ta = a.time(KFileItem::AccessTime).isValid() ? a.time(KFileItem::AccessTime) : a.time(KFileItem::ModificationTime);
        const QDateTime tb = b.time(KFileItem::AccessTime).isValid() ? b.time(KFileItem::AccessTime) : b.time(KFileItem::ModificationTime);
        order = ta < tb ? -1 : ta > tb ? 1 : 0;
        break;
    }
    }
    if (order == 0) {
        order = collator().compare(a.text(), b.text());
        // Ties broken by name, always A to Z, as Files does.
        if (m_sortColumn != 0) {
            return order < 0;
        }
    }
    return ascending ? order < 0 : order > 0;
}

void FolderModel::rebuild()
{
    QList<Entry> next;
    QStringList titles;
    // The group the items being walked are in (those inside an open folder are in its).
    int group = -1;
    const QString needle = m_filter.trimmed();
    std::function<void(const QUrl &, int)> walk = [&](const QUrl &dir, int level) {
        KFileItemList items = m_dirs.value(normalised(dir));
        KFileItemList kept;
        kept.reserve(items.size());
        for (const KFileItem &item : std::as_const(items)) {
            if (!m_showHidden && item.isHidden()) {
                continue;
            }
            if (level == 0 && !needle.isEmpty() && !item.text().contains(needle, Qt::CaseInsensitive)) {
                continue;
            }
            kept.append(item);
        }
        if (level == 0 && m_groupBy != 0) {
            // In groups: by the group first, then as the folder is sorted.
            QHash<QUrl, GroupKey> keys;
            keys.reserve(kept.size());
            for (const KFileItem &item : std::as_const(kept)) {
                keys.insert(item.url(), groupOf(item));
            }
            std::stable_sort(kept.begin(), kept.end(), [this, &keys](const KFileItem &a, const KFileItem &b) {
                const GroupKey &ka = keys[a.url()];
                const GroupKey &kb = keys[b.url()];
                if (ka.rank != kb.rank || ka.title != kb.title) {
                    return groupBefore(ka, kb);
                }
                return lessThan(a, b);
            });
            for (const KFileItem &item : std::as_const(kept)) {
                const GroupKey &key = keys[item.url()];
                if (titles.isEmpty() || titles.constLast() != key.title) {
                    titles.append(key.title);
                }
                group = titles.size() - 1;
                next.append(Entry{item, level, group, 0});
                const QUrl dir = normalised(item.url());
                if (item.isDir() && m_expanded.contains(dir) && level < 16) {
                    walk(dir, level + 1);
                }
            }
            return;
        }
        std::stable_sort(kept.begin(), kept.end(), [this](const KFileItem &a, const KFileItem &b) {
            return lessThan(a, b);
        });
        for (const KFileItem &item : std::as_const(kept)) {
            next.append(Entry{item, level, group, 0});
            const QUrl key = normalised(item.url());
            if (item.isDir() && m_expanded.contains(key) && level < 16) {
                walk(key, level + 1);
            }
        }
    };
    walk(m_listedUrl, 0);

    // Where each row is in its group, and where each group starts.
    QVariantList groups;
    if (m_groupBy != 0) {
        int at = 0;
        for (int i = 0; i < next.size(); ++i) {
            if (i == 0 || next.at(i).group != next.at(i - 1).group) {
                at = 0;
                groups.append(QVariantMap{{QStringLiteral("title"), titles.value(next.at(i).group)},
                                          {QStringLiteral("first"), i},
                                          {QStringLiteral("count"), 0}});
            }
            next[i].groupRow = at++;
            QVariantMap last = groups.constLast().toMap();
            last[QStringLiteral("count")] = at;
            groups.last() = last;
        }
    }
    m_groupTitles = titles;

    const int before = m_rows.size();
    // What is the same, kept as it is, so that views keep where they were scrolled to
    // and what is selected; what came and went, said so row by row.
    QSet<QUrl> nextUrls;
    nextUrls.reserve(next.size());
    for (const Entry &entry : std::as_const(next)) {
        nextUrls.insert(entry.item.url());
    }
    bool reset = m_rows.isEmpty() || next.isEmpty();
    if (!reset) {
        // Gone.
        for (int i = m_rows.size() - 1; i >= 0;) {
            if (nextUrls.contains(m_rows.at(i).item.url())) {
                --i;
                continue;
            }
            int first = i;
            while (first > 0 && !nextUrls.contains(m_rows.at(first - 1).item.url())) {
                --first;
            }
            beginRemoveRows({}, first, i);
            m_rows.remove(first, i - first + 1);
            endRemoveRows();
            i = first - 1;
        }
        // What is left must be in the new order, or the order changed (a new sort).
        QSet<QUrl> present;
        for (const Entry &entry : std::as_const(m_rows)) {
            present.insert(entry.item.url());
        }
        int at = 0;
        for (const Entry &entry : std::as_const(next)) {
            if (!present.contains(entry.item.url())) {
                continue;
            }
            if (at >= m_rows.size() || m_rows.at(at).item.url() != entry.item.url()) {
                reset = true;
                break;
            }
            ++at;
        }
    }
    if (reset) {
        beginResetModel();
        m_rows = next;
        endResetModel();
    } else {
        int i = 0;
        QList<int> changed;
        while (i < next.size()) {
            if (i < m_rows.size() && m_rows.at(i).item.url() == next.at(i).item.url()) {
                const Entry &old = m_rows.at(i);
                if (old.level != next.at(i).level || old.group != next.at(i).group || old.groupRow != next.at(i).groupRow
                    || old.item.time(KFileItem::ModificationTime) != next.at(i).item.time(KFileItem::ModificationTime)
                    || old.item.size() != next.at(i).item.size() || old.item.text() != next.at(i).item.text()
                    || old.item.iconName() != next.at(i).item.iconName() || old.item.isDir() != next.at(i).item.isDir()) {
                    changed.append(i);
                }
                m_rows[i] = next.at(i);
                ++i;
                continue;
            }
            const QUrl stop = i < m_rows.size() ? m_rows.at(i).item.url() : QUrl();
            int k = i;
            while (k < next.size() && next.at(k).item.url() != stop) {
                ++k;
            }
            beginInsertRows({}, i, k - 1);
            for (int t = i; t < k; ++t) {
                m_rows.insert(t, next.at(t));
            }
            endInsertRows();
            i = k;
        }
        for (int row : std::as_const(changed)) {
            Q_EMIT dataChanged(index(row), index(row));
        }
    }

    m_rowOf.clear();
    m_rowOf.reserve(m_rows.size());
    for (int i = 0; i < m_rows.size(); ++i) {
        m_rowOf.insert(m_rows.at(i).item.url(), i);
    }
    // What is no longer shown is no longer selected.
    bool selectionDropped = false;
    for (auto it = m_selected.begin(); it != m_selected.end();) {
        if (!m_rowOf.contains(*it)) {
            it = m_selected.erase(it);
            selectionDropped = true;
        } else {
            ++it;
        }
    }
    if (selectionDropped) {
        Q_EMIT selectionChanged();
    }
    if (before != m_rows.size()) {
        Q_EMIT countChanged();
    }
    if (groups != m_groups) {
        m_groups = groups;
        Q_EMIT groupsChanged();
    }
    Q_EMIT currentRowChanged();
}

int FolderModel::selectionCount() const
{
    return m_selected.size();
}

int FolderModel::currentRow() const
{
    return m_rowOf.value(m_current, -1);
}

void FolderModel::setCurrentRow(int row)
{
    const QUrl url = row >= 0 && row < m_rows.size() ? m_rows.at(row).item.url() : QUrl();
    if (url != m_current) {
        m_current = url;
        Q_EMIT currentRowChanged();
    }
}

void FolderModel::select(int row, int mode)
{
    if (row < 0 || row >= m_rows.size()) {
        if (mode == 0) {
            clearSelection();
        }
        return;
    }
    const QUrl url = m_rows.at(row).item.url();
    QSet<QUrl> chosen = m_selected;
    switch (mode) {
    case 0:
        chosen = {url};
        m_anchor = url;
        break;
    case 1:
        if (chosen.contains(url)) {
            chosen.remove(url);
        } else {
            chosen.insert(url);
        }
        m_anchor = url;
        break;
    case 2: {
        int from = m_rowOf.value(m_anchor, -1);
        if (from < 0) {
            from = row;
            m_anchor = url;
        }
        chosen.clear();
        for (int i = qMin(from, row); i <= qMax(from, row); ++i) {
            chosen.insert(m_rows.at(i).item.url());
        }
        break;
    }
    case 3:
        chosen.insert(url);
        break;
    }
    const QSet<QUrl> before = m_selected;
    m_selected = chosen;
    m_current = url;
    for (const QUrl &u : (before - chosen) + (chosen - before)) {
        const int r = m_rowOf.value(u, -1);
        if (r >= 0) {
            Q_EMIT dataChanged(index(r), index(r), {SelectedRole});
        }
    }
    Q_EMIT selectionChanged();
    Q_EMIT currentRowChanged();
}

void FolderModel::selectRows(const QVariantList &rows, bool add)
{
    QSet<QUrl> chosen = add ? m_selected : QSet<QUrl>();
    for (const QVariant &value : rows) {
        const int row = value.toInt();
        if (row >= 0 && row < m_rows.size()) {
            chosen.insert(m_rows.at(row).item.url());
        }
    }
    if (chosen == m_selected) {
        return;
    }
    const QSet<QUrl> before = m_selected;
    m_selected = chosen;
    for (const QUrl &u : (before - chosen) + (chosen - before)) {
        const int r = m_rowOf.value(u, -1);
        if (r >= 0) {
            Q_EMIT dataChanged(index(r), index(r), {SelectedRole});
        }
    }
    Q_EMIT selectionChanged();
}

void FolderModel::selectAll()
{
    QVariantList rows;
    for (int i = 0; i < m_rows.size(); ++i) {
        rows.append(i);
    }
    selectRows(rows, false);
}

void FolderModel::clearSelection()
{
    selectRows({}, false);
}

bool FolderModel::isSelected(int row) const
{
    return row >= 0 && row < m_rows.size() && m_selected.contains(m_rows.at(row).item.url());
}

QUrl FolderModel::actionUrl(const KFileItem &item) const
{
    if (!isVirtual()) {
        return item.url();
    }
    const QUrl target = item.targetUrl();
    if (target.isValid() && target != item.url()) {
        return target;
    }
    return item.mostLocalUrl();
}

QStringList FolderModel::selectedUrls() const
{
    QStringList urls;
    for (const Entry &entry : m_rows) {
        if (m_selected.contains(entry.item.url())) {
            urls.append(actionUrl(entry.item).toString());
        }
    }
    return urls;
}

void FolderModel::selectUrls(const QStringList &urls)
{
    m_pendingSelection.clear();
    for (const QString &url : urls) {
        m_pendingSelection.insert(QUrl(url));
    }
    applyPendingSelection();
}

void FolderModel::applyPendingSelection()
{
    if (m_pendingSelection.isEmpty()) {
        return;
    }
    QVariantList rows;
    int first = -1;
    for (const QUrl &url : std::as_const(m_pendingSelection)) {
        int row = m_rowOf.value(url, -1);
        if (row < 0) {
            row = m_rowOf.value(normalised(url), -1);
        }
        if (row < 0) {
            // Listed with a slash at the end, or the other way round.
            for (int i = 0; i < m_rows.size(); ++i) {
                if (normalised(m_rows.at(i).item.url()) == normalised(url) || normalised(actionUrl(m_rows.at(i).item)) == normalised(url)) {
                    row = i;
                    break;
                }
            }
        }
        if (row >= 0) {
            rows.append(row);
            first = first < 0 ? row : qMin(first, row);
        }
    }
    if (rows.isEmpty()) {
        return;
    }
    // Waits for every one of them, unless the listing is done.
    if (rows.size() < m_pendingSelection.size() && m_loading) {
        return;
    }
    m_pendingSelection.clear();
    selectRows(rows, false);
    setCurrentRow(first);
    m_anchor = m_current;
    Q_EMIT selectionRestored(first);
}

int FolderModel::rowForUrl(const QString &url) const
{
    const QUrl wanted(url);
    const int row = m_rowOf.value(wanted, -1);
    if (row >= 0) {
        return row;
    }
    for (int i = 0; i < m_rows.size(); ++i) {
        if (normalised(m_rows.at(i).item.url()) == normalised(wanted) || normalised(actionUrl(m_rows.at(i).item)) == normalised(wanted)) {
            return i;
        }
    }
    return -1;
}

QString FolderModel::urlAt(int row) const
{
    return row >= 0 && row < m_rows.size() ? actionUrl(m_rows.at(row).item).toString() : QString();
}

bool FolderModel::isDirAt(int row) const
{
    return row >= 0 && row < m_rows.size() && m_rows.at(row).item.isDir();
}

QVariantMap FolderModel::itemAt(int row) const
{
    if (row < 0 || row >= m_rows.size()) {
        return {};
    }
    const KFileItem &item = m_rows.at(row).item;
    const QUrl url = actionUrl(item);
    QString where = url.isLocalFile() ? QFileInfo(url.toLocalFile()).absolutePath() : parentOf(url).toDisplayString(QUrl::PreferLocalFile);
    if (where.startsWith(QDir::homePath())) {
        where.replace(0, QDir::homePath().size(), QStringLiteral("~"));
    }
    return {
        {QStringLiteral("name"), item.text()},
        {QStringLiteral("url"), url.toString()},
        {QStringLiteral("iconName"), item.iconName()},
        {QStringLiteral("isDir"), item.isDir()},
        {QStringLiteral("size"), item.isDir() ? qint64(-1) : qint64(item.size())},
        {QStringLiteral("sizeText"), item.isDir() ? QString() : Format::size(item.size())},
        {QStringLiteral("bytes"), QLocale().toString(qint64(item.size()))},
        {QStringLiteral("kind"), kindOf(item)},
        {QStringLiteral("mimeType"), item.mimetype()},
        {QStringLiteral("where"), where},
        {QStringLiteral("created"), Format::longDate(item.time(KFileItem::CreationTime))},
        {QStringLiteral("modified"), Format::longDate(item.time(KFileItem::ModificationTime))},
        {QStringLiteral("createdShort"), Format::date(item.time(KFileItem::CreationTime))},
        {QStringLiteral("modifiedShort"), Format::date(item.time(KFileItem::ModificationTime))},
        {QStringLiteral("accessed"), Format::longDate(item.time(KFileItem::AccessTime))},
        {QStringLiteral("owner"), item.user()},
        {QStringLiteral("group"), item.group()},
        {QStringLiteral("permissions"), item.permissionsString()},
        {QStringLiteral("writable"), item.isWritable()},
        {QStringLiteral("isLink"), item.isLink()},
        {QStringLiteral("linkDest"), item.linkDest()},
        {QStringLiteral("thumbnail"), Thumbnails::self()->source(item.url())},
        {QStringLiteral("localPath"), item.localPath()},
    };
}

void FolderModel::setExpanded(int row, bool expanded)
{
    if (row < 0 || row >= m_rows.size() || !m_rows.at(row).item.isDir()) {
        return;
    }
    const QUrl url = normalised(m_rows.at(row).item.url());
    if (expanded == m_expanded.contains(url)) {
        return;
    }
    if (expanded) {
        m_expanded.insert(url);
        if (!m_dirs.contains(url)) {
            m_expanding.insert(url);
            m_lister->openUrl(url, KCoreDirLister::Keep);
        }
    } else {
        m_expanded.remove(url);
        // Everything inside it closes too.
        for (auto it = m_expanded.begin(); it != m_expanded.end();) {
            if (url.isParentOf(*it)) {
                it = m_expanded.erase(it);
            } else {
                ++it;
            }
        }
    }
    const QModelIndex at = index(row);
    Q_EMIT dataChanged(at, at, {ExpandedRole, ExpandingRole});
    rebuild();
}

int FolderModel::findPrefix(const QString &prefix, int from) const
{
    if (prefix.isEmpty() || m_rows.isEmpty()) {
        return -1;
    }
    const int n = m_rows.size();
    for (int k = 0; k < n; ++k) {
        const int i = (qMax(0, from) + k) % n;
        if (m_rows.at(i).item.text().startsWith(prefix, Qt::CaseInsensitive)) {
            return i;
        }
    }
    // Nothing starts so: the first that comes after it, as WaveOS lands on.
    int best = -1;
    for (int i = 0; i < n; ++i) {
        if (m_rows.at(i).level == 0 && collator().compare(m_rows.at(i).item.text(), prefix) > 0) {
            if (best < 0 || collator().compare(m_rows.at(i).item.text(), m_rows.at(best).item.text()) < 0) {
                best = i;
            }
        }
    }
    return best;
}

void FolderModel::reload()
{
    if (QUrl(m_url).scheme() == applicationsScheme) {
        listApplications();
        return;
    }
    m_lister->openUrl(m_listedUrl, KCoreDirLister::Reload);
    for (const QUrl &dir : std::as_const(m_expanded)) {
        m_lister->openUrl(dir, KCoreDirLister::Keep | KCoreDirLister::Reload);
    }
    updateFreeSpace();
}

void FolderModel::requestThumbnail(int row)
{
    if (row >= 0 && row < m_rows.size()) {
        Thumbnails::self()->request(m_rows.at(row).item);
    }
}
