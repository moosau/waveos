#include "FileOps.h"

#include "Format.h"

#include <QFile>
#include <QImageReader>
#include <QUrl>
#include <KApplicationTrader>
#include <KConfig>
#include <KConfigGroup>
#include <KDirWatch>
#include <KIO/ApplicationLauncherJob>
#include <KIO/CopyJob>
#include <KIO/DeleteJob>
#include <KIO/DirectorySizeJob>
#include <KIO/EmptyTrashJob>
#include <KIO/FileUndoManager>
#include <KIO/JobTracker>
#include <KJobTrackerInterface>
#include <KIO/JobUiDelegateFactory>
#include <KIO/MkdirJob>
#include <KIO/OpenUrlJob>
#include <KIO/Paste>
#include <KIO/PasteJob>
#include <KIO/RestoreJob>
#include <KService>
#include <KTerminalLauncherJob>

#include <QClipboard>
#include <QDir>
#include <QDrag>
#include <QFileInfo>
#include <QFontMetricsF>
#include <QGuiApplication>
#include <QIcon>
#include <QMimeData>
#include <QPainter>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QTextLayout>

#include <sys/types.h>
#include <sys/xattr.h>

namespace
{
const char tagsAttribute[] = "user.xdg.tags";
int running = 0;

QUrl folderOf(const QUrl &url)
{
    return url.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash);
}

QUrl child(const QUrl &dir, const QString &name)
{
    QUrl made = dir.adjusted(QUrl::StripTrailingSlash);
    made.setPath(made.path() + QLatin1Char('/') + name);
    return made;
}

// A name not taken yet in `dir`: `base`, then "base 2", "base 3"... (before the
// extension, if there is one).
QString freeName(const QUrl &dir, const QString &stem, const QString &extension)
{
    for (int n = 1; n < 10000; ++n) {
        const QString name = stem + (n == 1 ? QString() : QStringLiteral(" %1").arg(n)) + extension;
        if (!dir.isLocalFile() || !QFileInfo::exists(QDir(dir.toLocalFile()).filePath(name))) {
            return name;
        }
    }
    return stem + extension;
}

// "photo.jpg" is "photo" and ".jpg"; "archive.tar.gz" keeps ".tar.gz"; a folder has none.
std::pair<QString, QString> splitName(const QString &name, bool isDir)
{
    if (isDir) {
        return {name, QString()};
    }
    static const QStringList doubled{QStringLiteral(".tar.gz"), QStringLiteral(".tar.xz"), QStringLiteral(".tar.bz2"), QStringLiteral(".tar.zst")};
    for (const QString &ending : doubled) {
        if (name.endsWith(ending, Qt::CaseInsensitive) && name.size() > ending.size()) {
            return {name.left(name.size() - ending.size()), name.right(ending.size())};
        }
    }
    const int dot = name.lastIndexOf(QLatin1Char('.'));
    if (dot <= 0) {
        return {name, QString()};
    }
    return {name.left(dot), name.mid(dot)};
}

QList<QUrl> toUrls(const QStringList &urls)
{
    QList<QUrl> list;
    for (const QString &url : urls) {
        if (!url.isEmpty()) {
            list.append(QUrl(url));
        }
    }
    return list;
}

bool isAppEntry(const QUrl &url)
{
    if (!url.isLocalFile() || !url.path().endsWith(QLatin1String(".desktop"))) {
        return false;
    }
    const QStringList folders = QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation);
    for (const QString &folder : folders) {
        if (url.toLocalFile().startsWith(folder)) {
            return true;
        }
    }
    return url.toLocalFile().startsWith(QLatin1String("/usr/local/share/applications"))
        || url.toLocalFile().startsWith(QLatin1String("/var/lib/flatpak/exports/share/applications"))
        || url.toLocalFile().startsWith(QLatin1String("/var/lib/snapd/desktop/applications"));
}
}

FileOps::FileOps(QObject *parent)
    : QObject(parent)
{
    connect(QGuiApplication::clipboard(), &QClipboard::dataChanged, this, &FileOps::updateClipboard);
    updateClipboard();

    // KIO writes whether the trash is empty to trashrc whenever it changes.
    const QString trashrc = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/trashrc");
    KDirWatch::self()->addFile(trashrc);
    connect(KDirWatch::self(), &KDirWatch::dirty, this, [this, trashrc](const QString &path) {
        if (path == trashrc) {
            updateTrash();
        }
    });
    connect(KDirWatch::self(), &KDirWatch::created, this, [this, trashrc](const QString &path) {
        if (path == trashrc) {
            updateTrash();
        }
    });
    updateTrash();

    auto *undo = KIO::FileUndoManager::self();
    connect(undo, &KIO::FileUndoManager::undoAvailable, this, &FileOps::undoChanged);
    connect(undo, &KIO::FileUndoManager::undoTextChanged, this, &FileOps::undoChanged);
}

int FileOps::runningJobs()
{
    return running;
}

bool FileOps::canPaste() const
{
    return m_canPaste;
}

int FileOps::clipboardCount() const
{
    return m_clipboardCount;
}

void FileOps::updateClipboard()
{
    const QMimeData *data = QGuiApplication::clipboard()->mimeData();
    const bool can = data && data->hasUrls();
    const int count = can ? data->urls().size() : 0;
    if (can != m_canPaste || count != m_clipboardCount) {
        m_canPaste = can;
        m_clipboardCount = count;
        Q_EMIT canPasteChanged();
    }
}

bool FileOps::trashEmpty() const
{
    return m_trashEmpty;
}

void FileOps::updateTrash()
{
    KConfig trashrc(QStringLiteral("trashrc"), KConfig::SimpleConfig);
    const bool empty = trashrc.group(QStringLiteral("Status")).readEntry("Empty", true);
    if (empty != m_trashEmpty) {
        m_trashEmpty = empty;
        Q_EMIT trashEmptyChanged();
    }
}

bool FileOps::undoAvailable() const
{
    return KIO::FileUndoManager::self()->isUndoAvailable();
}

QString FileOps::undoText() const
{
    return KIO::FileUndoManager::self()->undoText();
}

QString FileOps::homeUrl() const
{
    return QUrl::fromLocalFile(QDir::homePath()).toString();
}

QString FileOps::userName() const
{
    return QDir(QDir::homePath()).dirName();
}

bool FileOps::busy() const
{
    return !m_jobs.isEmpty();
}

QString FileOps::busyText() const
{
    return m_busyText;
}

qreal FileOps::progress() const
{
    return m_progress;
}

void FileOps::watch(KJob *job, const QString &text)
{
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    // The desktop's notifications show a long copy's progress.
    KIO::getJobTracker()->registerJob(job);
    m_jobs.append(job);
    ++running;
    m_busyText = text;
    m_progress = 0;
    Q_EMIT busyChanged();
    connect(job, &KJob::percentChanged, this, [this](KJob *, unsigned long percent) {
        m_progress = percent / 100.0;
        Q_EMIT busyChanged();
    });
    connect(job, &KJob::result, this, [this, job] {
        --running;
        m_jobs.removeAll(job);
        m_jobs.removeAll(nullptr);
        Q_EMIT busyChanged();
    });
}

void FileOps::open(const QStringList &urls)
{
    for (const QUrl &url : toUrls(urls)) {
        if (isAppEntry(url)) {
            KService::Ptr app(new KService(url.toLocalFile()));
            if (app->isValid() && app->isApplication()) {
                auto *job = new KIO::ApplicationLauncherJob(app);
                job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
                job->start();
                continue;
            }
        }
        auto *job = new KIO::OpenUrlJob(url);
        job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
        job->setShowOpenOrExecuteDialog(true);
        job->setFollowRedirections(true);
        job->start();
    }
}

void FileOps::openWith(const QStringList &urls, const QString &appId)
{
    KService::Ptr app = KService::serviceByStorageId(appId);
    if (!app) {
        return;
    }
    auto *job = new KIO::ApplicationLauncherJob(app);
    job->setUrls(toUrls(urls));
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->start();
}

void FileOps::chooseApp(const QStringList &urls)
{
    // With no app, the job asks which, with the system's Open With dialog.
    auto *job = new KIO::ApplicationLauncherJob();
    job->setUrls(toUrls(urls));
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->start();
}

QVariantList FileOps::appsFor(const QString &mimeType) const
{
    QVariantList apps;
    const KService::List services = KApplicationTrader::queryByMimeType(mimeType);
    for (int i = 0; i < services.size(); ++i) {
        const KService::Ptr &app = services.at(i);
        apps.append(QVariantMap{
            {QStringLiteral("id"), app->storageId()},
            {QStringLiteral("name"), app->name()},
            {QStringLiteral("icon"), app->icon()},
            {QStringLiteral("isDefault"), i == 0},
        });
    }
    return apps;
}

void FileOps::setDefaultApp(const QString &mimeType, const QString &appId)
{
    if (KService::Ptr app = KService::serviceByStorageId(appId)) {
        KApplicationTrader::setPreferredService(mimeType, app);
    }
}

void FileOps::newFolder(const QString &dir)
{
    const QUrl folder(dir);
    const QUrl made = child(folder, freeName(folder, QStringLiteral("untitled folder"), QString()));
    auto *job = KIO::mkdir(made);
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Mkdir, {}, made, job);
    connect(job, &KJob::result, this, [this, job, made] {
        if (job->error()) {
            Q_EMIT failed(job->errorString());
            return;
        }
        Q_EMIT folderCreated(made.toString());
    });
}

void FileOps::rename(const QString &url, const QString &newName)
{
    const QString name = newName.trimmed();
    const QUrl from(url);
    if (name.isEmpty() || name == from.fileName()) {
        return;
    }
    if (name.contains(QLatin1Char('/'))) {
        Q_EMIT failed(QStringLiteral("A name can’t contain “/”."));
        return;
    }
    if (name == QLatin1String(".") || name == QLatin1String("..")) {
        Q_EMIT failed(QStringLiteral("The name “%1” is reserved by the system.").arg(name));
        return;
    }
    const QUrl to = child(folderOf(from), name);
    if (to.isLocalFile() && QFileInfo::exists(to.toLocalFile())) {
        Q_EMIT failed(QStringLiteral("The name “%1” is already taken. Please choose a different name.").arg(name));
        return;
    }
    auto *job = KIO::moveAs(from, to, KIO::HideProgressInfo);
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Rename, {from}, to, job);
    connect(job, &KJob::result, this, [this, job, from, to] {
        if (!job->error()) {
            Q_EMIT renamed(from.toString(), to.toString());
        }
    });
}

void FileOps::trash(const QStringList &urls)
{
    const QList<QUrl> list = toUrls(urls);
    if (list.isEmpty()) {
        return;
    }
    auto *job = KIO::trash(list);
    KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Trash, list, QUrl(QStringLiteral("trash:/")), job);
    watch(job, QStringLiteral("Moving to Trash"));
}

void FileOps::deleteNow(const QStringList &urls)
{
    const QList<QUrl> list = toUrls(urls);
    if (list.isEmpty()) {
        return;
    }
    watch(KIO::del(list), QStringLiteral("Deleting"));
}

void FileOps::emptyTrash()
{
    watch(KIO::emptyTrash(), QStringLiteral("Emptying the Trash"));
}

void FileOps::restore(const QStringList &urls)
{
    const QList<QUrl> list = toUrls(urls);
    if (!list.isEmpty()) {
        watch(KIO::restoreFromTrash(list), QStringLiteral("Putting Back"));
    }
}

void FileOps::collectArrivals(KJob *job, const QUrl &dir)
{
    auto *copy = qobject_cast<KIO::CopyJob *>(job);
    if (!copy) {
        return;
    }
    auto *arrived = new QStringList;
    connect(copy, &KIO::CopyJob::copyingDone, this, [arrived](KIO::Job *, const QUrl &, const QUrl &to) {
        arrived->append(to.toString());
    });
    connect(copy, &KIO::CopyJob::copyingLinkDone, this, [arrived](KIO::Job *, const QUrl &, const QString &, const QUrl &to) {
        arrived->append(to.toString());
    });
    connect(copy, &KJob::result, this, [this, arrived, dir] {
        // Only what arrived at the top of the folder, not what was inside folders.
        QStringList top;
        for (const QString &url : std::as_const(*arrived)) {
            if (folderOf(QUrl(url)).adjusted(QUrl::StripTrailingSlash) == dir.adjusted(QUrl::StripTrailingSlash)) {
                top.append(url);
            }
        }
        delete arrived;
        if (!top.isEmpty()) {
            Q_EMIT itemsArrived(dir.toString(), top);
        }
    });
}

void FileOps::duplicate(const QStringList &urls)
{
    for (const QUrl &from : toUrls(urls)) {
        const QUrl dir = folderOf(from);
        const bool isDir = from.isLocalFile() && QFileInfo(from.toLocalFile()).isDir();
        const auto [stem, extension] = splitName(from.fileName(), isDir);
        const QUrl to = child(dir, freeName(dir, stem + QStringLiteral(" copy"), extension));
        auto *job = KIO::copyAs(from, to);
        KIO::FileUndoManager::self()->recordCopyJob(job);
        collectArrivals(job, dir);
        watch(job, QStringLiteral("Duplicating"));
    }
}

void FileOps::makeAlias(const QStringList &urls)
{
    for (const QUrl &from : toUrls(urls)) {
        const QUrl dir = folderOf(from);
        const QUrl to = child(dir, freeName(dir, from.fileName() + QStringLiteral(" alias"), QString()));
        auto *job = KIO::linkAs(from, to);
        KIO::FileUndoManager::self()->recordCopyJob(job);
        collectArrivals(job, dir);
        job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    }
}

void FileOps::copyToClipboard(const QStringList &urls, bool cut)
{
    const QList<QUrl> list = toUrls(urls);
    if (list.isEmpty()) {
        return;
    }
    auto *data = new QMimeData;
    data->setUrls(list);
    // The names as text too, for pasting into something that takes only text.
    QStringList paths;
    for (const QUrl &url : list) {
        paths.append(url.toDisplayString(QUrl::PreferLocalFile));
    }
    data->setText(paths.join(QLatin1Char('\n')));
    KIO::setClipboardDataCut(data, cut);
    QGuiApplication::clipboard()->setMimeData(data);
}

void FileOps::copyPaths(const QStringList &urls)
{
    QStringList paths;
    for (const QUrl &url : toUrls(urls)) {
        paths.append(url.toDisplayString(QUrl::PreferLocalFile));
    }
    QGuiApplication::clipboard()->setText(paths.join(QLatin1Char(0x0A)));
}

void FileOps::paste(const QString &dir)
{
    const QMimeData *data = QGuiApplication::clipboard()->mimeData();
    if (!data || !data->hasUrls()) {
        return;
    }
    const QUrl folder(dir);
    const bool cut = KIO::isClipboardDataCut(data);
    auto *job = KIO::paste(data, folder);
    auto *arrived = new QStringList;
    connect(job, &KIO::PasteJob::itemCreated, this, [arrived](const QUrl &url) {
        arrived->append(url.toString());
    });
    connect(job, &KJob::result, this, [this, job, arrived, folder, cut] {
        const QStringList made = *arrived;
        delete arrived;
        if (!job->error() && cut) {
            // What was cut is now where it was put: there is nothing left to paste.
            QGuiApplication::clipboard()->clear();
        }
        if (!made.isEmpty()) {
            Q_EMIT itemsArrived(folder.toString(), made);
        }
    });
    watch(job, cut ? QStringLiteral("Moving") : QStringLiteral("Copying"));
}

void FileOps::drop(const QStringList &urls, const QString &dir, int action)
{
    const QUrl folder = QUrl(dir).adjusted(QUrl::StripTrailingSlash);
    QList<QUrl> list;
    for (const QUrl &url : toUrls(urls)) {
        const QUrl clean = url.adjusted(QUrl::StripTrailingSlash);
        // Not into itself, and not where it already is (unless copying).
        if (clean == folder || (folder.isLocalFile() && clean.isLocalFile() && folder.toLocalFile().startsWith(clean.toLocalFile() + QLatin1Char('/')))) {
            continue;
        }
        if (folderOf(clean) == folder && action != 1 && action != 3) {
            continue;
        }
        list.append(url);
    }
    if (list.isEmpty()) {
        return;
    }
    if (folder.scheme() == QLatin1String("trash")) {
        trash(urls);
        return;
    }
    if (action == 0) {
        // Moved within one disk, copied onto another, as Files does.
        bool sameDisk = folder.isLocalFile();
        if (sameDisk) {
            const QString root = QStorageInfo(folder.toLocalFile()).rootPath();
            for (const QUrl &url : std::as_const(list)) {
                if (!url.isLocalFile() || QStorageInfo(url.toLocalFile()).rootPath() != root) {
                    sameDisk = false;
                    break;
                }
            }
        }
        action = sameDisk ? 2 : 1;
    }
    KIO::CopyJob *job = action == 3 ? KIO::link(list, folder) : action == 2 ? KIO::move(list, folder) : KIO::copy(list, folder);
    KIO::FileUndoManager::self()->recordCopyJob(job);
    collectArrivals(job, folder);
    watch(job, action == 2 ? QStringLiteral("Moving") : QStringLiteral("Copying"));
}

void FileOps::undo()
{
    KIO::FileUndoManager::self()->undo();
}

int FileOps::startDrag(QQuickItem *source, const QStringList &urls, const QString &iconName, int count)
{
    const QList<QUrl> list = toUrls(urls);
    if (!source || list.isEmpty()) {
        return 0;
    }
    auto *data = new QMimeData;
    data->setUrls(list);
    auto *drag = new QDrag(source);
    drag->setMimeData(data);

    // The file's icon, see-through, with how many there are on a red badge if more than one.
    const int side = 64;
    QPixmap picture(side + 12, side + 12);
    picture.fill(Qt::transparent);
    {
        QPainter painter(&picture);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setOpacity(0.8);
        painter.drawPixmap(6, 6, QIcon::fromTheme(iconName, QIcon::fromTheme(QStringLiteral("text-x-generic"))).pixmap(side, side));
        if (count > 1) {
            painter.setOpacity(1);
            const QString text = QString::number(count);
            QFont font = QGuiApplication::font();
            font.setPixelSize(12);
            font.setBold(true);
            painter.setFont(font);
            const qreal width = qMax<qreal>(20, QFontMetricsF(font).horizontalAdvance(text) + 12);
            const QRectF badge(picture.width() - width, 0, width, 20);
            painter.setPen(Qt::NoPen);
            painter.setBrush(QColor(0xFF, 0x38, 0x3C));
            painter.drawRoundedRect(badge, 10, 10);
            painter.setPen(Qt::white);
            painter.drawText(badge, Qt::AlignCenter, text);
        }
    }
    drag->setPixmap(picture);
    drag->setHotSpot(QPoint(picture.width() / 2, picture.height() / 2));
    const Qt::DropAction done = drag->exec(Qt::CopyAction | Qt::MoveAction | Qt::LinkAction, Qt::MoveAction);
    return done == Qt::CopyAction ? 1 : done == Qt::MoveAction ? 2 : done == Qt::LinkAction ? 3 : 0;
}

void FileOps::measure(const QString &url)
{
    auto *job = KIO::directorySize(QUrl(url));
    connect(job, &KJob::result, this, [this, job, url] {
        if (!job->error()) {
            Q_EMIT sizeMeasured(url, qint64(job->totalSize()), qint64(job->totalFiles()), qint64(job->totalSubdirs()));
        }
    });
}

QStringList FileOps::tags(const QString &url) const
{
    const QUrl file(url);
    if (!file.isLocalFile()) {
        return {};
    }
    const QByteArray path = QFile::encodeName(file.toLocalFile());
    char buffer[4096];
    const ssize_t length = getxattr(path.constData(), tagsAttribute, buffer, sizeof(buffer));
    if (length <= 0) {
        return {};
    }
    return QString::fromUtf8(buffer, length).split(QLatin1Char(','), Qt::SkipEmptyParts);
}

void FileOps::setTag(const QStringList &urls, const QString &tag, bool on)
{
    for (const QUrl &file : toUrls(urls)) {
        if (!file.isLocalFile()) {
            continue;
        }
        QStringList list = tags(file.toString());
        list.removeAll(tag);
        if (on) {
            list.append(tag);
        }
        const QByteArray path = QFile::encodeName(file.toLocalFile());
        if (list.isEmpty()) {
            removexattr(path.constData(), tagsAttribute);
        } else {
            const QByteArray value = list.join(QLatin1Char(',')).toUtf8();
            setxattr(path.constData(), tagsAttribute, value.constData(), value.size(), 0);
        }
    }
}

QString FileOps::twoLineName(const QString &name, qreal pixelSize, qreal width, int lines) const
{
    QFont font = QGuiApplication::font();
    font.setPixelSize(qMax(1, qRound(pixelSize)));
    const QFontMetricsF metrics(font);
    if (metrics.horizontalAdvance(name) <= width) {
        return name;
    }
    QTextLayout layout(name, font);
    QTextOption option;
    option.setWrapMode(QTextOption::WrapAtWordBoundaryOrAnywhere);
    layout.setTextOption(option);
    layout.beginLayout();
    QStringList shown;
    int remainderStart = -1;
    while (true) {
        QTextLine line = layout.createLine();
        if (!line.isValid()) {
            break;
        }
        line.setLineWidth(width);
        if (shown.size() == lines - 1) {
            remainderStart = line.textStart();
            break;
        }
        shown.append(name.mid(line.textStart(), line.textLength()).trimmed());
    }
    layout.endLayout();
    if (remainderStart >= 0) {
        const QString rest = name.mid(remainderStart);
        shown.append(metrics.elidedText(rest, Qt::ElideMiddle, width));
    }
    return shown.join(QLatin1Char('\n'));
}

QString FileOps::formatSize(qint64 bytes) const
{
    return Format::size(bytes);
}

bool FileOps::isInside(const QString &url, const QString &folder) const
{
    const QUrl a = QUrl(url).adjusted(QUrl::StripTrailingSlash);
    const QUrl b = QUrl(folder).adjusted(QUrl::StripTrailingSlash);
    return a == b || b.isParentOf(a);
}

QString FileOps::parentUrl(const QString &url) const
{
    const QUrl at = QUrl(url).adjusted(QUrl::StripTrailingSlash);
    if (at.path() == QLatin1String("/") || at.path().isEmpty()) {
        return {};
    }
    QUrl up = at.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash);
    if (up.path().isEmpty()) {
        up.setPath(QStringLiteral("/"));
    }
    return up.toString();
}

QString FileOps::fileName(const QString &url) const
{
    return QUrl(url).adjusted(QUrl::StripTrailingSlash).fileName();
}

QString FileOps::displayPath(const QString &url) const
{
    return QUrl(url).toDisplayString(QUrl::PreferLocalFile);
}

QString FileOps::resolve(const QString &typed, const QString &relativeTo) const
{
    QString text = typed.trimmed();
    if (text.isEmpty()) {
        return {};
    }
    if (text == QLatin1String("~") || text.startsWith(QLatin1String("~/"))) {
        text.replace(0, 1, QDir::homePath());
    }
    const QUrl base(relativeTo);
    const QUrl url = QUrl::fromUserInput(text, base.isLocalFile() ? base.toLocalFile() : QDir::homePath(), QUrl::AssumeLocalFile);
    return url.toString();
}

bool FileOps::exists(const QString &url) const
{
    const QUrl at(url);
    return !at.isLocalFile() || QFileInfo::exists(at.toLocalFile());
}

QVariantList FileOps::pathTo(const QString &url) const
{
    QVariantList path;
    QUrl at = QUrl(url).adjusted(QUrl::StripTrailingSlash);
    const QString home = QDir::homePath();
    int guard = 0;
    while (at.isValid() && guard++ < 64) {
        QString name = at.fileName();
        QString icon = QStringLiteral("folder");
        if (at.isLocalFile()) {
            const QString local = at.toLocalFile();
            if (local == QLatin1String("/") || local.isEmpty()) {
                name = QStringLiteral("WaveOS");
                icon = QStringLiteral("drive-harddisk");
            } else if (local == home) {
                icon = QStringLiteral("user-home");
            }
        } else if (name.isEmpty()) {
            name = at.scheme() == QLatin1String("trash") ? QStringLiteral("Trash") : at.host().isEmpty() ? at.toDisplayString() : at.host();
            icon = at.scheme() == QLatin1String("trash") ? QStringLiteral("user-trash") : QStringLiteral("folder-remote");
        }
        path.prepend(QVariantMap{{QStringLiteral("url"), at.toString()}, {QStringLiteral("name"), name}, {QStringLiteral("icon"), icon}});
        const QString up = parentUrl(at.toString());
        if (up.isEmpty() || QUrl(up) == at) {
            break;
        }
        at = QUrl(up);
    }
    return path;
}

QString FileOps::standardUrl(const QString &which) const
{
    static const QHash<QString, QStandardPaths::StandardLocation> places{
        {QStringLiteral("home"), QStandardPaths::HomeLocation},
        {QStringLiteral("desktop"), QStandardPaths::DesktopLocation},
        {QStringLiteral("documents"), QStandardPaths::DocumentsLocation},
        {QStringLiteral("downloads"), QStandardPaths::DownloadLocation},
        {QStringLiteral("pictures"), QStandardPaths::PicturesLocation},
        {QStringLiteral("music"), QStandardPaths::MusicLocation},
        {QStringLiteral("movies"), QStandardPaths::MoviesLocation},
    };
    const auto found = places.constFind(which);
    if (found == places.constEnd()) {
        return {};
    }
    return QUrl::fromLocalFile(QStandardPaths::writableLocation(*found)).toString();
}

void FileOps::openTerminal(const QString &dir)
{
    auto *job = new KTerminalLauncherJob(QString());
    job->setWorkingDirectory(QUrl(dir).toLocalFile());
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->start();
}

QString FileOps::readText(const QString &url, int maxBytes) const
{
    const QUrl where(url);
    if (!where.isLocalFile()) {
        return {};
    }
    QFile file(where.toLocalFile());
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    QByteArray start = file.read(maxBytes);
    // Cut at the last whole character, so that a letter split by the limit does not show
    // as a broken one.
    if (start.size() == maxBytes) {
        while (!start.isEmpty() && (uchar(start.back()) & 0xC0) == 0x80) {
            start.chop(1);
        }
        if (!start.isEmpty() && uchar(start.back()) >= 0xC0) {
            start.chop(1);
        }
    }
    return QString::fromUtf8(start);
}

QSize FileOps::imageSize(const QString &url) const
{
    const QUrl where(url);
    if (!where.isLocalFile()) {
        return {};
    }
    QImageReader reader(where.toLocalFile());
    reader.setAutoTransform(true);
    QSize size = reader.size();
    // A photograph taken on its side is shown upright, its sides the other way round.
    if (size.isValid() && reader.transformation().testFlag(QImageIOHandler::TransformationRotate90)) {
        size.transpose();
    }
    return size;
}