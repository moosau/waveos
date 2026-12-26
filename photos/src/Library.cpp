#include "Library.h"
#include "Exif.h"
#include "Render.h"

#include <QApplication>
#include <QClipboard>
#include <QCryptographicHash>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QFileDialog>
#include <QFileInfo>
#include <QImageReader>
#include <QImageWriter>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMimeData>
#include <QTimeZone>
#include <QMutex>
#include <QProcess>
#include <QRegularExpression>
#include <QSettings>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QUrl>

#include <algorithm>

namespace
{
const QSet<QString> pictureTypes = {
    QStringLiteral("jpg"), QStringLiteral("jpeg"), QStringLiteral("jpe"), QStringLiteral("png"), QStringLiteral("gif"),
    QStringLiteral("webp"), QStringLiteral("heic"), QStringLiteral("heif"), QStringLiteral("avif"), QStringLiteral("tif"),
    QStringLiteral("tiff"), QStringLiteral("bmp"), QStringLiteral("jxl"), QStringLiteral("dng"), QStringLiteral("cr2"),
    QStringLiteral("cr3"), QStringLiteral("nef"), QStringLiteral("arw"), QStringLiteral("raf"), QStringLiteral("orf"),
    QStringLiteral("rw2"), QStringLiteral("pef"), QStringLiteral("srw"),
};
const QSet<QString> rawTypes = {
    QStringLiteral("dng"), QStringLiteral("cr2"), QStringLiteral("cr3"), QStringLiteral("nef"), QStringLiteral("arw"),
    QStringLiteral("raf"), QStringLiteral("orf"), QStringLiteral("rw2"), QStringLiteral("pef"), QStringLiteral("srw"),
};
const QSet<QString> videoTypes = {
    QStringLiteral("mp4"), QStringLiteral("m4v"), QStringLiteral("mov"), QStringLiteral("webm"), QStringLiteral("mkv"),
    QStringLiteral("avi"), QStringLiteral("3gp"), QStringLiteral("ogv"),
};
// What Qt can write a picture back as; anything else is exported as a JPEG.
const QSet<QString> writable = {
    QStringLiteral("jpg"), QStringLiteral("jpeg"), QStringLiteral("png"), QStringLiteral("webp"), QStringLiteral("tif"),
    QStringLiteral("tiff"), QStringLiteral("bmp"),
};

QMutex editsLock;
QHash<QString, QString> editsByPath;

void noteEdits(const QString &path, const QString &edits)
{
    QMutexLocker lock(&editsLock);
    if (edits.isEmpty()) {
        editsByPath.remove(path);
    } else {
        editsByPath.insert(path, edits);
    }
}

bool isMedia(const QString &suffix)
{
    const QString s = suffix.toLower();
    return pictureTypes.contains(s) || videoTypes.contains(s);
}

// A date and time in a file's name, as cameras, phones and screenshot tools write them
// (IMG_20240520_140311, Screenshot 2024-05-20 at 14.03.11, 2024-05-20 14-03-11): used when
// the file has no Exif date.
QDateTime dateFromName(const QString &name)
{
    static const QRegularExpression pattern(QStringLiteral(
        "(?<!\\d)(20\\d\\d|19\\d\\d)[-_.]?([01]\\d)[-_.]?([0-3]\\d)(?:[ _T-]?(?:at )?([0-2]\\d)[-_.:h]?([0-5]\\d)[-_.:m]?([0-5]\\d))?"));
    const auto match = pattern.match(name);
    if (!match.hasMatch()) {
        return {};
    }
    const QDate date(match.captured(1).toInt(), match.captured(2).toInt(), match.captured(3).toInt());
    if (!date.isValid()) {
        return {};
    }
    QTime time(0, 0);
    if (!match.captured(4).isEmpty()) {
        time = QTime(match.captured(4).toInt(), match.captured(5).toInt(), match.captured(6).toInt());
    }
    return QDateTime(date, time.isValid() ? time : QTime(0, 0));
}

Media readMedia(const QFileInfo &file)
{
    Media m;
    m.path = file.absoluteFilePath();
    m.mtime = file.lastModified().toMSecsSinceEpoch();
    m.size = file.size();
    m.added = QDateTime::currentMSecsSinceEpoch();
    const QString suffix = file.suffix().toLower();
    const QString name = file.completeBaseName();
    QDateTime taken;
    if (videoTypes.contains(suffix)) {
        m.kinds |= Library::Video;
        static const QRegularExpression recording(QStringLiteral("^(screen ?recording|screencast|screen capture)"), QRegularExpression::CaseInsensitiveOption);
        if (recording.match(name).hasMatch()) {
            m.kinds |= Library::ScreenRecording;
        }
        const MovieInfo movie = readMovie(m.path);
        m.duration = movie.durationMs;
        m.width = movie.width;
        m.height = movie.height;
        if (movie.created.isValid() && movie.created.date().year() > 1990) {
            taken = movie.created;
        }
    } else {
        const ExifInfo exif = readExif(m.path);
        if (exif.valid) {
            taken = exif.taken;
            m.make = exif.make;
            m.model = exif.model;
            m.lens = exif.lens;
            m.fNumber = exif.fNumber;
            m.exposure = exif.exposure;
            m.focalLength = exif.focalLength;
            m.iso = exif.iso;
            m.hasLocation = exif.hasLocation;
            m.latitude = exif.latitude;
            m.longitude = exif.longitude;
        }
        QImageReader reader(m.path);
        reader.setAutoTransform(true);
        QSize size = reader.size();
        if (exif.orientation >= 5 && exif.orientation <= 8) {
            size.transpose();
        }
        m.width = size.width();
        m.height = size.height();
        static const QRegularExpression shot(QStringLiteral("^(screen ?shot|screenshot|scrot|snapshot_)"), QRegularExpression::CaseInsensitiveOption);
        if (shot.match(name).hasMatch() || m.path.contains(QLatin1String("/Screenshots/"))) {
            m.kinds |= Library::Screenshot;
        }
        if (suffix == QLatin1String("gif")) {
            m.kinds |= Library::Animated;
        }
        if (rawTypes.contains(suffix)) {
            m.kinds |= Library::Raw;
        }
        if (m.height > 0 && double(m.width) / m.height >= 2.5) {
            m.kinds |= Library::Panorama;
        }
    }
    if (!taken.isValid()) {
        taken = dateFromName(name);
    }
    if (!taken.isValid()) {
        taken = file.lastModified();
    }
    // The time as it was where it was taken, kept as if it were UTC so it never moves.
    m.taken = QDateTime(taken.date(), taken.time(), QTimeZone::UTC).toMSecsSinceEpoch();
    return m;
}

QString uniquePath(const QString &folder, const QString &fileName)
{
    QFileInfo info(fileName);
    QString candidate = folder + QLatin1Char('/') + fileName;
    for (int n = 2; QFileInfo::exists(candidate); ++n) {
        candidate = folder + QLatin1Char('/') + info.completeBaseName() + QLatin1Char(' ') + QString::number(n)
            + (info.suffix().isEmpty() ? QString() : QLatin1Char('.') + info.suffix());
    }
    return candidate;
}

QJsonObject mediaJson(const Media &m)
{
    return QJsonObject{
        {QStringLiteral("mtime"), double(m.mtime)}, {QStringLiteral("size"), double(m.size)},
        {QStringLiteral("taken"), double(m.taken)}, {QStringLiteral("width"), m.width},
        {QStringLiteral("height"), m.height}, {QStringLiteral("kinds"), m.kinds},
        {QStringLiteral("duration"), double(m.duration)}, {QStringLiteral("make"), m.make},
        {QStringLiteral("model"), m.model}, {QStringLiteral("lens"), m.lens},
        {QStringLiteral("fNumber"), m.fNumber}, {QStringLiteral("exposure"), m.exposure},
        {QStringLiteral("focal"), m.focalLength}, {QStringLiteral("iso"), m.iso},
        {QStringLiteral("hasLocation"), m.hasLocation}, {QStringLiteral("lat"), m.latitude},
        {QStringLiteral("lon"), m.longitude}, {QStringLiteral("added"), double(m.added)},
    };
}

void mediaFromJson(Media &m, const QJsonObject &o)
{
    m.mtime = qint64(o.value(QStringLiteral("mtime")).toDouble());
    m.size = qint64(o.value(QStringLiteral("size")).toDouble());
    m.taken = qint64(o.value(QStringLiteral("taken")).toDouble());
    m.width = o.value(QStringLiteral("width")).toInt();
    m.height = o.value(QStringLiteral("height")).toInt();
    m.kinds = o.value(QStringLiteral("kinds")).toInt();
    m.duration = qint64(o.value(QStringLiteral("duration")).toDouble());
    m.make = o.value(QStringLiteral("make")).toString();
    m.model = o.value(QStringLiteral("model")).toString();
    m.lens = o.value(QStringLiteral("lens")).toString();
    m.fNumber = o.value(QStringLiteral("fNumber")).toDouble();
    m.exposure = o.value(QStringLiteral("exposure")).toDouble();
    m.focalLength = o.value(QStringLiteral("focal")).toDouble();
    m.iso = o.value(QStringLiteral("iso")).toInt();
    m.hasLocation = o.value(QStringLiteral("hasLocation")).toBool();
    m.latitude = o.value(QStringLiteral("lat")).toDouble();
    m.longitude = o.value(QStringLiteral("lon")).toDouble();
    m.added = qint64(o.value(QStringLiteral("added")).toDouble());
}
}

// ---- the scanner ------------------------------------------------------------------------

void Scanner::scan(const QStringList &folders, const QHash<QString, QPair<qint64, qint64>> &known, const QStringList &skip)
{
    QSet<QString> present;
    QStringList directories;
    QVector<Media> batch;
    int seen = 0;
    QSet<QString> visited;
    for (const QString &folder : folders) {
        const QString root = QFileInfo(folder).canonicalFilePath();
        if (root.isEmpty() || visited.contains(root)) {
            continue;
        }
        visited.insert(root);
        directories.append(root);
        QDirIterator it(root, QDir::Files | QDir::AllDirs | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            it.next();
            const QFileInfo info = it.fileInfo();
            if (info.isDir()) {
                if (!info.isHidden() && directories.size() < 4000) {
                    directories.append(info.absoluteFilePath());
                }
                continue;
            }
            const QString path = info.absoluteFilePath();
            if (info.isHidden() || path.contains(QLatin1String("/."))) {
                continue;
            }
            bool skipped = false;
            for (const QString &s : skip) {
                skipped = skipped || path.startsWith(s);
            }
            if (skipped || !isMedia(info.suffix()) || present.contains(path)) {
                continue;
            }
            present.insert(path);
            ++seen;
            const auto it2 = known.constFind(path);
            if (it2 != known.cend() && it2->first == info.lastModified().toMSecsSinceEpoch() && it2->second == info.size()) {
                continue;
            }
            batch.append(readMedia(info));
            if (batch.size() >= 100) {
                Q_EMIT found(batch, seen);
                batch.clear();
            }
        }
    }
    Q_EMIT found(batch, seen);
    Q_EMIT finished(present, directories);
}

// ---- the library ------------------------------------------------------------------------

Library::Library(QObject *parent)
    : QObject(parent)
{
    qRegisterMetaType<QVector<Media>>();
    qRegisterMetaType<QHash<QString, QPair<qint64, qint64>>>();
    qRegisterMetaType<QSet<QString>>();
    openDatabase();
    load();
    purgeOld();

    m_scanner = new Scanner;
    m_scanner->moveToThread(&m_thread);
    connect(&m_thread, &QThread::finished, m_scanner, &QObject::deleteLater);
    connect(this, &Library::startScan, m_scanner, &Scanner::scan);
    connect(m_scanner, &Scanner::found, this, &Library::addFound);
    connect(m_scanner, &Scanner::finished, this, &Library::scanFinished);
    m_thread.start(QThread::LowPriority);

    // A change in a folder of the library is looked at once it has settled.
    m_rescanSoon.setSingleShot(true);
    m_rescanSoon.setInterval(1500);
    connect(&m_rescanSoon, &QTimer::timeout, this, &Library::rescan);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] {
        m_rescanSoon.start();
    });
    QTimer::singleShot(0, this, &Library::rescan);
}

Library::~Library()
{
    m_thread.quit();
    m_thread.wait();
}

void Library::openDatabase()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dir);
    m_db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), QStringLiteral("library"));
    m_db.setDatabaseName(dir + QStringLiteral("/Photos.db"));
    if (!m_db.open()) {
        qWarning("Photos: the library database could not be opened: %s", qPrintable(m_db.lastError().text()));
        return;
    }
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("PRAGMA journal_mode=WAL"));
    q.exec(QStringLiteral("PRAGMA synchronous=NORMAL"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS media (path TEXT PRIMARY KEY, data TEXT)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS state (path TEXT PRIMARY KEY, favourite INTEGER DEFAULT 0, edits TEXT, caption TEXT)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS deleted (id INTEGER PRIMARY KEY AUTOINCREMENT, stored TEXT, original TEXT, deleted_at INTEGER, data TEXT)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS albums (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, created INTEGER)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS album_items (album INTEGER, path TEXT, position INTEGER)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS imports (path TEXT PRIMARY KEY, batch INTEGER)"));
}

void Library::load()
{
    QHash<QString, std::tuple<bool, QString, QString>> state;
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("SELECT path, favourite, edits, caption FROM state"));
    while (q.next()) {
        state.insert(q.value(0).toString(), {q.value(1).toBool(), q.value(2).toString(), q.value(3).toString()});
    }
    const auto applyState = [&state](Media &m, const QString &key) {
        const auto it = state.constFind(key);
        if (it != state.cend()) {
            m.favourite = std::get<0>(*it);
            m.edits = std::get<1>(*it);
            m.caption = std::get<2>(*it);
            noteEdits(m.path, m.edits);
        }
    };
    m_items.clear();
    q.exec(QStringLiteral("SELECT path, data FROM media"));
    while (q.next()) {
        Media m;
        m.path = q.value(0).toString();
        mediaFromJson(m, QJsonDocument::fromJson(q.value(1).toByteArray()).object());
        applyState(m, m.path);
        m_items.append(m);
    }
    m_deleted.clear();
    q.exec(QStringLiteral("SELECT id, stored, original, deleted_at, data FROM deleted ORDER BY deleted_at"));
    while (q.next()) {
        Media m;
        m.deletedId = q.value(0).toInt();
        m.path = q.value(1).toString();
        m.original = q.value(2).toString();
        m.deletedAt = q.value(3).toLongLong();
        mediaFromJson(m, QJsonDocument::fromJson(q.value(4).toByteArray()).object());
        applyState(m, m.original);
        noteEdits(m.path, m.edits);
        m_deleted.append(m);
    }
    m_albums.clear();
    q.exec(QStringLiteral("SELECT id, name, created FROM albums ORDER BY created"));
    while (q.next()) {
        m_albums.append({q.value(0).toInt(), q.value(1).toString(), q.value(2).toLongLong(), {}});
    }
    q.exec(QStringLiteral("SELECT album, path FROM album_items ORDER BY position"));
    while (q.next()) {
        const int id = q.value(0).toInt();
        for (auto &a : m_albums) {
            if (a.id == id) {
                a.paths.append(q.value(1).toString());
            }
        }
    }
    q.exec(QStringLiteral("SELECT path, batch FROM imports"));
    while (q.next()) {
        m_imports.insert(q.value(0).toString(), q.value(1).toLongLong());
    }
    sortItems();
}

void Library::sortItems()
{
    std::stable_sort(m_items.begin(), m_items.end(), [](const Media &a, const Media &b) {
        return a.taken != b.taken ? a.taken < b.taken : a.path < b.path;
    });
    reindex();
}

void Library::reindex()
{
    m_index.clear();
    m_index.reserve(m_items.size());
    for (int i = 0; i < m_items.size(); ++i) {
        m_index.insert(m_items[i].path, i);
    }
}

void Library::bump()
{
    ++m_revision;
    Q_EMIT changed();
}

Media *Library::find(const QString &path)
{
    const int i = m_index.value(path, -1);
    if (i >= 0) {
        return &m_items[i];
    }
    for (auto &m : m_deleted) {
        if (m.path == path) {
            return &m;
        }
    }
    return nullptr;
}

QString Library::editsFor(const QString &path)
{
    QMutexLocker lock(&editsLock);
    return editsByPath.value(path);
}

QString Library::thumbnailFolder()
{
    return QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/thumbnails");
}

QString Library::deletedFolder() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/Recently Deleted");
}

// ---- folders and scanning ---------------------------------------------------------------

QStringList Library::folders() const
{
    QSettings settings;
    const QString pictures = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    return settings.value(QStringLiteral("library/folders"), QStringList{pictures}).toStringList();
}

void Library::setFolders(const QStringList &folders)
{
    QSettings settings;
    settings.setValue(QStringLiteral("library/folders"), folders);
    Q_EMIT foldersChanged();
    rescan();
}

bool Library::copyImports() const
{
    return QSettings().value(QStringLiteral("library/copyImports"), true).toBool();
}

void Library::setCopyImports(bool copy)
{
    QSettings().setValue(QStringLiteral("library/copyImports"), copy);
    Q_EMIT foldersChanged();
}

void Library::addFolder(const QString &folder)
{
    QString path = folder;
    if (path.startsWith(QLatin1String("file:"))) {
        path = QUrl(path).toLocalFile();
    }
    QStringList list = folders();
    if (!path.isEmpty() && !list.contains(path)) {
        list.append(path);
        setFolders(list);
    }
}

void Library::removeFolder(const QString &folder)
{
    QStringList list = folders();
    list.removeAll(folder);
    setFolders(list);
}

QString Library::chooseFolder(const QString &title)
{
    return QFileDialog::getExistingDirectory(nullptr, title, QStandardPaths::writableLocation(QStandardPaths::PicturesLocation));
}

void Library::rescan()
{
    if (m_scanning) {
        m_scanAgain = true;
        return;
    }
    m_scanning = true;
    m_scanned = 0;
    Q_EMIT scanningChanged();
    QHash<QString, QPair<qint64, qint64>> known;
    known.reserve(m_items.size());
    for (const Media &m : std::as_const(m_items)) {
        known.insert(m.path, {m.mtime, m.size});
    }
    Q_EMIT startScan(folders(), known, {deletedFolder(), thumbnailFolder()});
}

void Library::addFound(const QVector<Media> &found, int seen)
{
    m_scanned = seen;
    Q_EMIT scanningChanged();
    if (found.isEmpty()) {
        return;
    }
    m_db.transaction();
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR REPLACE INTO media (path, data) VALUES (?, ?)"));
    for (Media m : found) {
        const int at = m_index.value(m.path, -1);
        if (at >= 0) {
            // Changed on disk: what Photos keeps of it stays.
            const Media &old = m_items[at];
            m.added = old.added;
            m.favourite = old.favourite;
            m.edits = old.edits;
            m.caption = old.caption;
            m_items[at] = m;
        } else {
            QSqlQuery s(m_db);
            s.prepare(QStringLiteral("SELECT favourite, edits, caption FROM state WHERE path = ?"));
            s.addBindValue(m.path);
            if (s.exec() && s.next()) {
                m.favourite = s.value(0).toBool();
                m.edits = s.value(1).toString();
                m.caption = s.value(2).toString();
                noteEdits(m.path, m.edits);
            }
            m_items.append(m);
            m_index.insert(m.path, m_items.size() - 1);
        }
        q.addBindValue(m.path);
        q.addBindValue(QString::fromUtf8(QJsonDocument(mediaJson(m)).toJson(QJsonDocument::Compact)));
        q.exec();
    }
    m_db.commit();
    sortItems();
    bump();
}

void Library::scanFinished(const QSet<QString> &present, const QStringList &directories)
{
    // What is gone from the folders is gone from the library (what Photos kept of it stays,
    // should it come back).
    QStringList gone;
    for (const Media &m : std::as_const(m_items)) {
        if (!present.contains(m.path)) {
            gone.append(m.path);
        }
    }
    if (!gone.isEmpty()) {
        m_db.transaction();
        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("DELETE FROM media WHERE path = ?"));
        for (const QString &path : std::as_const(gone)) {
            q.addBindValue(path);
            q.exec();
        }
        m_db.commit();
        m_items.erase(std::remove_if(m_items.begin(), m_items.end(), [&present](const Media &m) {
                          return !present.contains(m.path);
                      }),
                      m_items.end());
        reindex();
        bump();
    }
    const QStringList watched = m_watcher.directories();
    if (!watched.isEmpty()) {
        m_watcher.removePaths(watched);
    }
    if (!directories.isEmpty()) {
        m_watcher.addPaths(directories);
    }
    m_scanning = false;
    Q_EMIT scanningChanged();
    if (m_scanAgain) {
        m_scanAgain = false;
        rescan();
    }
}

// ---- what Photos keeps of each ----------------------------------------------------------

void Library::writeState(const Media &m)
{
    const QString key = m.original.isEmpty() ? m.path : m.original;
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR REPLACE INTO state (path, favourite, edits, caption) VALUES (?, ?, ?, ?)"));
    q.addBindValue(key);
    q.addBindValue(m.favourite ? 1 : 0);
    q.addBindValue(m.edits);
    q.addBindValue(m.caption);
    q.exec();
}

void Library::setFavourite(const QStringList &paths, bool favourite)
{
    QStringList touched;
    m_db.transaction();
    for (const QString &path : paths) {
        if (Media *m = find(path); m && m->favourite != favourite) {
            m->favourite = favourite;
            writeState(*m);
            touched.append(path);
        }
    }
    m_db.commit();
    if (!touched.isEmpty()) {
        Q_EMIT itemsUpdated(touched);
        bump();
    }
}

void Library::rotate(const QStringList &paths, int degrees)
{
    QStringList touched;
    m_db.transaction();
    for (const QString &path : paths) {
        Media *m = find(path);
        if (!m || (m->kinds & Video)) {
            continue;
        }
        QJsonObject edits = QJsonDocument::fromJson(m->edits.toUtf8()).object();
        // A mirrored picture turns the other way under its mirror (see Editor::rotate).
        const int step = edits.value(QStringLiteral("flip")).toBool() ? -degrees : degrees;
        const int turn = (((edits.value(QStringLiteral("rotate")).toInt() + step) % 360) + 360) % 360;
        edits.insert(QStringLiteral("rotate"), turn);
        // A crop turns with the picture.
        const QJsonArray crop = edits.value(QStringLiteral("crop")).toArray();
        if (crop.size() == 4) {
            const double x = crop[0].toDouble(), y = crop[1].toDouble(), w = crop[2].toDouble(), h = crop[3].toDouble();
            if (degrees == 90 || degrees == -270) {
                edits.insert(QStringLiteral("crop"), QJsonArray{1 - y - h, x, h, w});
            } else if (degrees == -90 || degrees == 270) {
                edits.insert(QStringLiteral("crop"), QJsonArray{y, 1 - x - w, h, w});
            }
        }
        m->edits = Render::isEdited(edits) ? QString::fromUtf8(QJsonDocument(edits).toJson(QJsonDocument::Compact)) : QString();
        noteEdits(m->path, m->edits);
        writeState(*m);
        touched.append(path);
    }
    m_db.commit();
    if (!touched.isEmpty()) {
        Q_EMIT itemsUpdated(touched);
        bump();
    }
}

void Library::setEdits(const QString &path, const QString &edits)
{
    Media *m = find(path);
    if (!m) {
        return;
    }
    const QJsonObject object = QJsonDocument::fromJson(edits.toUtf8()).object();
    m->edits = Render::isEdited(object) ? QString::fromUtf8(QJsonDocument(object).toJson(QJsonDocument::Compact)) : QString();
    noteEdits(m->path, m->edits);
    writeState(*m);
    Q_EMIT itemsUpdated({path});
    bump();
}

QString Library::edits(const QString &path) const
{
    const int i = m_index.value(path, -1);
    if (i >= 0) {
        return m_items[i].edits;
    }
    for (const auto &m : m_deleted) {
        if (m.path == path) {
            return m.edits;
        }
    }
    return {};
}

void Library::revert(const QStringList &paths)
{
    for (const QString &path : paths) {
        setEdits(path, QString());
    }
}

void Library::setCaption(const QString &path, const QString &caption)
{
    if (Media *m = find(path); m && m->caption != caption) {
        m->caption = caption;
        writeState(*m);
        Q_EMIT itemsUpdated({path});
    }
}

// ---- Recently Deleted -------------------------------------------------------------------

void Library::remove(const QStringList &paths)
{
    const QString folder = deletedFolder();
    QDir().mkpath(folder);
    QStringList failedNames;
    m_db.transaction();
    for (const QString &path : paths) {
        const int i = m_index.value(path, -1);
        if (i < 0) {
            continue;
        }
        Media m = m_items[i];
        const QString stored = uniquePath(folder, QFileInfo(path).fileName());
        bool moved = QFile::rename(path, stored);
        if (!moved && QFile::copy(path, stored)) {
            moved = QFile::remove(path);
            if (!moved) {
                QFile::remove(stored);
            }
        }
        if (!moved) {
            failedNames.append(QFileInfo(path).fileName());
            continue;
        }
        m.original = path;
        m.path = stored;
        m.deletedAt = QDateTime::currentMSecsSinceEpoch();
        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("INSERT INTO deleted (stored, original, deleted_at, data) VALUES (?, ?, ?, ?)"));
        q.addBindValue(m.path);
        q.addBindValue(m.original);
        q.addBindValue(m.deletedAt);
        q.addBindValue(QString::fromUtf8(QJsonDocument(mediaJson(m)).toJson(QJsonDocument::Compact)));
        q.exec();
        m.deletedId = q.lastInsertId().toInt();
        QSqlQuery d(m_db);
        d.prepare(QStringLiteral("DELETE FROM media WHERE path = ?"));
        d.addBindValue(path);
        d.exec();
        noteEdits(m.path, m.edits);
        m_deleted.append(m);
        m_items.remove(i);
        reindex();
    }
    m_db.commit();
    bump();
    if (!failedNames.isEmpty()) {
        Q_EMIT failed(QStringLiteral("Some items couldn’t be deleted."),
                      QStringLiteral("You don’t have permission to change %1.").arg(failedNames.join(QStringLiteral(", "))));
    }
}

void Library::recover(const QStringList &paths)
{
    m_db.transaction();
    QVector<Media> back;
    for (const QString &path : paths) {
        for (int i = 0; i < m_deleted.size(); ++i) {
            if (m_deleted[i].path != path) {
                continue;
            }
            Media m = m_deleted[i];
            const QFileInfo original(m.original);
            QDir().mkpath(original.absolutePath());
            const QString target = uniquePath(original.absolutePath(), original.fileName());
            bool moved = QFile::rename(m.path, target);
            if (!moved && QFile::copy(m.path, target)) {
                moved = QFile::remove(m.path);
            }
            if (!moved) {
                break;
            }
            QSqlQuery q(m_db);
            q.prepare(QStringLiteral("DELETE FROM deleted WHERE id = ?"));
            q.addBindValue(m.deletedId);
            q.exec();
            noteEdits(m.path, QString());
            m.path = target;
            m.original.clear();
            m.deletedAt = 0;
            m.deletedId = 0;
            m.mtime = QFileInfo(target).lastModified().toMSecsSinceEpoch();
            QSqlQuery w(m_db);
            w.prepare(QStringLiteral("INSERT OR REPLACE INTO media (path, data) VALUES (?, ?)"));
            w.addBindValue(m.path);
            w.addBindValue(QString::fromUtf8(QJsonDocument(mediaJson(m)).toJson(QJsonDocument::Compact)));
            w.exec();
            if (target != original.absoluteFilePath()) {
                writeState(m);
            }
            noteEdits(m.path, m.edits);
            back.append(m);
            m_deleted.remove(i);
            break;
        }
    }
    m_db.commit();
    for (const Media &m : std::as_const(back)) {
        if (!m_index.contains(m.path)) {
            m_items.append(m);
        }
    }
    sortItems();
    bump();
}

void Library::purge(const QStringList &paths)
{
    m_db.transaction();
    for (const QString &path : paths) {
        for (int i = 0; i < m_deleted.size(); ++i) {
            if (m_deleted[i].path != path) {
                continue;
            }
            const Media &m = m_deleted[i];
            QFile::remove(m.path);
            QSqlQuery q(m_db);
            q.prepare(QStringLiteral("DELETE FROM deleted WHERE id = ?"));
            q.addBindValue(m.deletedId);
            q.exec();
            for (const char *sql : {"DELETE FROM state WHERE path = ?", "DELETE FROM album_items WHERE path = ?", "DELETE FROM imports WHERE path = ?"}) {
                QSqlQuery d(m_db);
                d.prepare(QString::fromLatin1(sql));
                d.addBindValue(m.original);
                d.exec();
            }
            for (auto &a : m_albums) {
                a.paths.removeAll(m.original);
            }
            m_imports.remove(m.original);
            noteEdits(m.path, QString());
            m_deleted.remove(i);
            break;
        }
    }
    m_db.commit();
    Q_EMIT albumsChanged();
    bump();
}

void Library::emptyDeleted()
{
    QStringList all;
    for (const Media &m : std::as_const(m_deleted)) {
        all.append(m.path);
    }
    purge(all);
}

// Items wait in Recently Deleted for 30 days, then go for good.
void Library::purgeOld()
{
    const qint64 limit = QDateTime::currentMSecsSinceEpoch() - 30LL * 24 * 3600 * 1000;
    QStringList old;
    for (const Media &m : std::as_const(m_deleted)) {
        if (m.deletedAt < limit) {
            old.append(m.path);
        }
    }
    if (!old.isEmpty()) {
        purge(old);
    }
}

// ---- albums -----------------------------------------------------------------------------

QVariantList Library::albums() const
{
    QVariantList list;
    for (const auto &a : m_albums) {
        QString cover;
        int count = 0;
        for (const QString &path : a.paths) {
            if (m_index.contains(path)) {
                ++count;
                if (cover.isEmpty()) {
                    cover = path;
                }
            }
        }
        list.append(QVariantMap{{QStringLiteral("id"), a.id}, {QStringLiteral("name"), a.name}, {QStringLiteral("count"), count},
                                {QStringLiteral("cover"), cover}});
    }
    return list;
}

QStringList Library::albumPaths(int album) const
{
    for (const auto &a : m_albums) {
        if (a.id == album) {
            return a.paths;
        }
    }
    return {};
}

QString Library::albumName(int album) const
{
    for (const auto &a : m_albums) {
        if (a.id == album) {
            return a.name;
        }
    }
    return {};
}

QString Library::uniqueAlbumName(const QString &base) const
{
    const auto taken = [this](const QString &name) {
        return std::any_of(m_albums.cbegin(), m_albums.cend(), [&name](const Album &a) {
            return a.name == name;
        });
    };
    QString name = base;
    for (int n = 2; taken(name); ++n) {
        name = base + QLatin1Char(' ') + QString::number(n);
    }
    return name;
}

int Library::createAlbum(const QString &name, const QStringList &paths)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT INTO albums (name, created) VALUES (?, ?)"));
    q.addBindValue(name);
    q.addBindValue(QDateTime::currentMSecsSinceEpoch());
    q.exec();
    const int id = q.lastInsertId().toInt();
    m_albums.append({id, name, QDateTime::currentMSecsSinceEpoch(), {}});
    addToAlbum(id, paths);
    Q_EMIT albumsChanged();
    return id;
}

void Library::renameAlbum(int album, const QString &name)
{
    for (auto &a : m_albums) {
        if (a.id == album && !name.trimmed().isEmpty()) {
            a.name = name.trimmed();
            QSqlQuery q(m_db);
            q.prepare(QStringLiteral("UPDATE albums SET name = ? WHERE id = ?"));
            q.addBindValue(a.name);
            q.addBindValue(album);
            q.exec();
        }
    }
    Q_EMIT albumsChanged();
}

void Library::deleteAlbum(int album)
{
    for (const char *sql : {"DELETE FROM albums WHERE id = ?", "DELETE FROM album_items WHERE album = ?"}) {
        QSqlQuery q(m_db);
        q.prepare(QString::fromLatin1(sql));
        q.addBindValue(album);
        q.exec();
    }
    m_albums.erase(std::remove_if(m_albums.begin(), m_albums.end(), [album](const Album &a) {
                       return a.id == album;
                   }),
                   m_albums.end());
    Q_EMIT albumsChanged();
    bump();
}

void Library::addToAlbum(int album, const QStringList &paths)
{
    for (auto &a : m_albums) {
        if (a.id != album) {
            continue;
        }
        m_db.transaction();
        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("INSERT INTO album_items (album, path, position) VALUES (?, ?, ?)"));
        for (const QString &path : paths) {
            if (a.paths.contains(path)) {
                continue;
            }
            a.paths.append(path);
            q.addBindValue(album);
            q.addBindValue(path);
            q.addBindValue(a.paths.size());
            q.exec();
        }
        m_db.commit();
    }
    Q_EMIT albumsChanged();
    bump();
}

void Library::removeFromAlbum(int album, const QStringList &paths)
{
    for (auto &a : m_albums) {
        if (a.id != album) {
            continue;
        }
        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("DELETE FROM album_items WHERE album = ? AND path = ?"));
        for (const QString &path : paths) {
            a.paths.removeAll(path);
            q.addBindValue(album);
            q.addBindValue(path);
            q.exec();
        }
    }
    Q_EMIT albumsChanged();
    bump();
}

QVariantMap Library::counts() const
{
    int favourites = 0, videos = 0, screenshots = 0, recordings = 0, animated = 0, raw = 0, panoramas = 0, imports = 0;
    for (const Media &m : m_items) {
        favourites += m.favourite;
        videos += (m.kinds & Video) != 0;
        screenshots += (m.kinds & Screenshot) != 0;
        recordings += (m.kinds & ScreenRecording) != 0;
        animated += (m.kinds & Animated) != 0;
        raw += (m.kinds & Raw) != 0;
        panoramas += (m.kinds & Panorama) != 0;
        imports += m_imports.contains(m.path);
    }
    return {
        {QStringLiteral("library"), int(m_items.size())}, {QStringLiteral("favourites"), favourites},
        {QStringLiteral("videos"), videos}, {QStringLiteral("screenshots"), screenshots},
        {QStringLiteral("screenRecordings"), recordings}, {QStringLiteral("animated"), animated},
        {QStringLiteral("raw"), raw}, {QStringLiteral("panoramas"), panoramas},
        {QStringLiteral("imports"), imports}, {QStringLiteral("deleted"), int(m_deleted.size())},
    };
}

// ---- import and export ------------------------------------------------------------------

int Library::importChosen(bool folder)
{
    const QString pictures = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    QStringList paths;
    if (folder) {
        const QString chosen = QFileDialog::getExistingDirectory(nullptr, QStringLiteral("Import"), QDir::homePath());
        if (!chosen.isEmpty()) {
            paths.append(chosen);
        }
    } else {
        paths = QFileDialog::getOpenFileNames(nullptr, QStringLiteral("Import"), QDir::homePath(),
                                              QStringLiteral("Photos and Videos (*.jpg *.jpeg *.png *.gif *.webp *.heic *.heif *.avif *.tif *.tiff *.bmp *.jxl *.dng *.cr2 *.cr3 *.nef *.arw *.raf *.orf *.rw2 *.mp4 *.m4v *.mov *.webm *.mkv *.avi);;All Files (*)"));
    }
    Q_UNUSED(pictures)
    return importPaths(paths);
}

int Library::importPaths(const QStringList &chosen)
{
    QStringList files;
    for (const QString &p : chosen) {
        const QString path = p.startsWith(QLatin1String("file:")) ? QUrl(p).toLocalFile() : p;
        const QFileInfo info(path);
        if (info.isDir()) {
            QDirIterator it(path, QDir::Files, QDirIterator::Subdirectories);
            while (it.hasNext()) {
                const QString f = it.next();
                if (isMedia(QFileInfo(f).suffix()) && !QFileInfo(f).isHidden()) {
                    files.append(f);
                }
            }
        } else if (info.isFile() && isMedia(info.suffix())) {
            files.append(path);
        }
    }
    if (files.isEmpty()) {
        return 0;
    }
    const qint64 batch = QDateTime::currentMSecsSinceEpoch();
    QStringList imported;
    if (copyImports()) {
        // Copied into Pictures, in a folder for the day they came in.
        const QString target = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation) + QStringLiteral("/Imports/")
            + QDate::currentDate().toString(QStringLiteral("yyyy-MM-dd"));
        QDir().mkpath(target);
        for (const QString &file : std::as_const(files)) {
            const QString to = uniquePath(target, QFileInfo(file).fileName());
            if (QFile::copy(file, to)) {
                imported.append(to);
            }
        }
        if (!folders().contains(QStandardPaths::writableLocation(QStandardPaths::PicturesLocation))) {
            addFolder(target);
        }
    } else {
        // Left where they are: their folders join the library.
        QStringList list = folders();
        for (const QString &file : std::as_const(files)) {
            const QString canonical = QFileInfo(file).canonicalFilePath();
            bool inside = false;
            for (const QString &f : std::as_const(list)) {
                const QString root = QFileInfo(f).canonicalFilePath();
                inside = inside || (!root.isEmpty() && canonical.startsWith(root + QLatin1Char('/')));
            }
            if (!inside) {
                list.append(QFileInfo(file).absolutePath());
            }
            imported.append(canonical);
        }
        list.removeDuplicates();
        if (list != folders()) {
            QSettings().setValue(QStringLiteral("library/folders"), list);
            Q_EMIT foldersChanged();
        }
    }
    m_db.transaction();
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR REPLACE INTO imports (path, batch) VALUES (?, ?)"));
    for (const QString &path : std::as_const(imported)) {
        m_imports.insert(path, batch);
        q.addBindValue(path);
        q.addBindValue(batch);
        q.exec();
    }
    m_db.commit();
    rescan();
    return imported.size();
}

QString Library::exportOne(const Media &m, const QString &folder, bool unmodified)
{
    const QFileInfo info(m.path);
    const QJsonObject edits = QJsonDocument::fromJson(m.edits.toUtf8()).object();
    if (unmodified || (m.kinds & Video) || !Render::isEdited(edits)) {
        const QString to = uniquePath(folder, info.fileName());
        return QFile::copy(m.path, to) ? to : QString();
    }
    const QImage image = Render::load(m.path, 0, edits);
    if (image.isNull()) {
        return {};
    }
    QString suffix = info.suffix().toLower();
    if (!writable.contains(suffix)) {
        suffix = image.hasAlphaChannel() ? QStringLiteral("png") : QStringLiteral("jpg");
    }
    const QString to = uniquePath(folder, info.completeBaseName() + QLatin1Char('.') + suffix);
    QImageWriter writer(to);
    writer.setQuality(95);
    return writer.write(image) ? to : QString();
}

int Library::exportChosen(const QStringList &paths, bool unmodified)
{
    if (paths.isEmpty()) {
        return 0;
    }
    const QString folder = QFileDialog::getExistingDirectory(
        nullptr, paths.size() == 1 ? QStringLiteral("Export 1 Item") : QStringLiteral("Export %1 Items").arg(paths.size()),
        QStandardPaths::writableLocation(QStandardPaths::DesktopLocation));
    if (folder.isEmpty()) {
        return 0;
    }
    int done = 0;
    for (const QString &path : paths) {
        if (const Media *m = find(path); m && !exportOne(*m, folder, unmodified).isEmpty()) {
            ++done;
        }
    }
    if (done < paths.size()) {
        Q_EMIT failed(QStringLiteral("Some items couldn’t be exported."), QStringLiteral("Check that you can write to “%1”.").arg(folder));
    }
    return done;
}

QStringList Library::duplicate(const QStringList &paths)
{
    QStringList made;
    for (const QString &path : paths) {
        const Media *m = find(path);
        if (!m) {
            continue;
        }
        const QFileInfo info(m->path);
        const QString folder = info.absolutePath();
        const QJsonObject edits = QJsonDocument::fromJson(m->edits.toUtf8()).object();
        QString to;
        if ((m->kinds & Video) || !Render::isEdited(edits)) {
            to = uniquePath(folder, info.completeBaseName() + QStringLiteral(" copy.") + info.suffix());
            if (!QFile::copy(m->path, to)) {
                to.clear();
            }
        } else {
            const QImage image = Render::load(m->path, 0, edits);
            QString suffix = info.suffix().toLower();
            if (!writable.contains(suffix)) {
                suffix = image.hasAlphaChannel() ? QStringLiteral("png") : QStringLiteral("jpg");
            }
            to = uniquePath(folder, info.completeBaseName() + QStringLiteral(" copy.") + suffix);
            QImageWriter writer(to);
            writer.setQuality(95);
            if (image.isNull() || !writer.write(image)) {
                to.clear();
            }
        }
        if (!to.isEmpty()) {
            made.append(to);
        } else {
            Q_EMIT failed(QStringLiteral("“%1” couldn’t be duplicated.").arg(info.fileName()),
                          QStringLiteral("You don’t have permission to write in “%1”.").arg(folder));
        }
    }
    rescan();
    return made;
}

void Library::copyToClipboard(const QStringList &paths)
{
    auto *data = new QMimeData;
    QList<QUrl> urls;
    for (const QString &path : paths) {
        urls.append(QUrl::fromLocalFile(path));
    }
    data->setUrls(urls);
    if (paths.size() == 1) {
        const Media *m = find(paths.first());
        if (m && !(m->kinds & Video)) {
            data->setImageData(Render::load(m->path, 4096, QJsonDocument::fromJson(m->edits.toUtf8()).object()));
        }
    }
    QGuiApplication::clipboard()->setMimeData(data);
}

void Library::showInFiles(const QString &path)
{
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("/org/freedesktop/FileManager1"),
                                                       QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("ShowItems"));
    call.setArguments({QStringList{QUrl::fromLocalFile(path).toString()}, QString()});
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call, QDBus::Block, 3000);
    if (reply.type() == QDBusMessage::ErrorMessage) {
        QDesktopServices::openUrl(QUrl::fromLocalFile(QFileInfo(path).absolutePath()));
    }
}

void Library::openWith(const QString &path, const QString &program)
{
    if (!QProcess::startDetached(program, {path})) {
        QDesktopServices::openUrl(QUrl::fromLocalFile(path));
    }
}

bool Library::setDesktopPicture(const QString &path)
{
    const Media *m = find(path);
    if (!m || (m->kinds & Video)) {
        return false;
    }
    QString file = m->path;
    const QJsonObject edits = QJsonDocument::fromJson(m->edits.toUtf8()).object();
    if (Render::isEdited(edits)) {
        // The picture as edited, kept where the desktop can go on finding it.
        const QString folder = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/Desktop Pictures");
        QDir().mkpath(folder);
        file = folder + QLatin1Char('/') + QFileInfo(m->path).completeBaseName() + QStringLiteral(".jpg");
        QImageWriter writer(file);
        writer.setQuality(95);
        writer.write(Render::load(m->path, 0, edits));
    }
    return QProcess::startDetached(QStringLiteral("plasma-apply-wallpaperimage"), {file});
}
