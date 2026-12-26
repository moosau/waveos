#include "Library.h"
#include "Tags.h"

#include <QCollator>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QFileDialog>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QRegularExpression>
#include <QSettings>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QUrl>

#include <algorithm>

namespace
{
const QSet<QString> audioTypes = {
    QStringLiteral("mp3"), QStringLiteral("m4a"), QStringLiteral("mp4"), QStringLiteral("aac"), QStringLiteral("flac"),
    QStringLiteral("ogg"), QStringLiteral("oga"), QStringLiteral("opus"), QStringLiteral("wav"), QStringLiteral("alac"),
};
// The pictures beside the songs that are taken for their album's artwork, best first.
const QStringList coverNames = {QStringLiteral("cover"), QStringLiteral("folder"), QStringLiteral("front"), QStringLiteral("album"),
                                QStringLiteral("albumart")};
constexpr int artSide = 600;

bool isAudio(const QString &suffix)
{
    return audioTypes.contains(suffix.toLower());
}

QString artName(const QString &albumKey)
{
    return QString::fromLatin1(QCryptographicHash::hash(albumKey.toUtf8(), QCryptographicHash::Sha1).toHex()) + QStringLiteral(".jpg");
}

// Writes the album's artwork into the cache, once; returns its file.
QString keepArtwork(const QString &folder, const QString &albumKey, const QByteArray &picture, const QString &songPath)
{
    const QString file = folder + QLatin1Char('/') + artName(albumKey);
    if (QFileInfo::exists(file)) {
        return file;
    }
    QImage image;
    if (!picture.isEmpty()) {
        image.loadFromData(picture);
    }
    if (image.isNull()) {
        // A picture beside the song.
        const QDir dir = QFileInfo(songPath).absoluteDir();
        const QStringList pictures = dir.entryList({QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"), QStringLiteral("*.png")}, QDir::Files);
        QString best;
        for (const QString &name : coverNames) {
            for (const QString &p : pictures) {
                if (QFileInfo(p).completeBaseName().compare(name, Qt::CaseInsensitive) == 0) {
                    best = p;
                    break;
                }
            }
            if (!best.isEmpty()) {
                break;
            }
        }
        if (best.isEmpty() && pictures.size() == 1) {
            best = pictures.first();
        }
        if (!best.isEmpty()) {
            QImageReader reader(dir.filePath(best));
            reader.setAutoTransform(true);
            image = reader.read();
        }
    }
    if (image.isNull()) {
        return {};
    }
    if (image.width() > artSide || image.height() > artSide) {
        image = image.scaled(artSide, artSide, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation);
    }
    QDir().mkpath(folder);
    if (!image.convertToFormat(QImage::Format_RGB32).save(file, "jpg", 90)) {
        return {};
    }
    return file;
}

QJsonObject songJson(const Song &s)
{
    return QJsonObject{
        {QStringLiteral("mtime"), double(s.mtime)}, {QStringLiteral("size"), double(s.size)},
        {QStringLiteral("title"), s.title}, {QStringLiteral("artist"), s.artist},
        {QStringLiteral("album"), s.album}, {QStringLiteral("albumArtist"), s.albumArtist},
        {QStringLiteral("genre"), s.genre}, {QStringLiteral("composer"), s.composer},
        {QStringLiteral("year"), s.year}, {QStringLiteral("track"), s.track}, {QStringLiteral("disc"), s.disc},
        {QStringLiteral("compilation"), s.compilation}, {QStringLiteral("duration"), double(s.duration)},
        {QStringLiteral("bitrate"), s.bitrate}, {QStringLiteral("sampleRate"), s.sampleRate},
        {QStringLiteral("kind"), s.kind}, {QStringLiteral("lyrics"), s.lyrics}, {QStringLiteral("art"), s.art},
        {QStringLiteral("added"), double(s.added)},
    };
}

void songFromJson(Song &s, const QJsonObject &o)
{
    s.mtime = qint64(o.value(QStringLiteral("mtime")).toDouble());
    s.size = qint64(o.value(QStringLiteral("size")).toDouble());
    s.title = o.value(QStringLiteral("title")).toString();
    s.artist = o.value(QStringLiteral("artist")).toString();
    s.album = o.value(QStringLiteral("album")).toString();
    s.albumArtist = o.value(QStringLiteral("albumArtist")).toString();
    s.genre = o.value(QStringLiteral("genre")).toString();
    s.composer = o.value(QStringLiteral("composer")).toString();
    s.year = o.value(QStringLiteral("year")).toInt();
    s.track = o.value(QStringLiteral("track")).toInt();
    s.disc = o.value(QStringLiteral("disc")).toInt();
    s.compilation = o.value(QStringLiteral("compilation")).toBool();
    s.duration = qint64(o.value(QStringLiteral("duration")).toDouble());
    s.bitrate = o.value(QStringLiteral("bitrate")).toInt();
    s.sampleRate = o.value(QStringLiteral("sampleRate")).toInt();
    s.kind = o.value(QStringLiteral("kind")).toString();
    s.lyrics = o.value(QStringLiteral("lyrics")).toString();
    s.art = o.value(QStringLiteral("art")).toString();
    s.added = qint64(o.value(QStringLiteral("added")).toDouble());
}

QString uniquePath(const QString &folder, const QString &fileName)
{
    QFileInfo info(fileName);
    QString candidate = folder + QLatin1Char('/') + fileName;
    for (int n = 2; QFileInfo::exists(candidate); ++n) {
        candidate = folder + QLatin1Char('/') + info.completeBaseName() + QLatin1Char(' ') + QString::number(n) + QLatin1Char('.') + info.suffix();
    }
    return candidate;
}

// A name safe as a folder's.
QString folderName(QString name)
{
    static const QRegularExpression bad(QStringLiteral("[/\\\\:*?\"<>|]"));
    name.replace(bad, QStringLiteral("_"));
    return name.trimmed().isEmpty() ? QStringLiteral("Unknown") : name.trimmed();
}

QCollator &collator()
{
    static QCollator c = [] {
        QCollator k;
        k.setCaseSensitivity(Qt::CaseInsensitive);
        k.setNumericMode(true);
        k.setIgnorePunctuation(true);
        return k;
    }();
    return c;
}

// "The Beatles" is sorted as "Beatles", as Music sorts.
QString sortName(const QString &name)
{
    if (name.startsWith(QLatin1String("The "), Qt::CaseInsensitive)) {
        return name.mid(4);
    }
    return name;
}
}

QString Song::shownAlbumArtist() const
{
    if (!albumArtist.isEmpty()) {
        return albumArtist;
    }
    if (compilation) {
        return QStringLiteral("Various Artists");
    }
    return artist.isEmpty() ? QStringLiteral("Unknown Artist") : artist;
}

QString Song::albumKey() const
{
    return shownAlbumArtist().toLower() + QChar(0x1F) + (album.isEmpty() ? QStringLiteral("unknown album") : album.toLower());
}

// ---- the scanner ------------------------------------------------------------------------

void SongScanner::scan(const QStringList &folders, const QHash<QString, QPair<qint64, qint64>> &known, const QString &artFolder)
{
    QSet<QString> present;
    QStringList directories;
    QVector<Song> batch;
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
            if (info.isHidden() || path.contains(QLatin1String("/.")) || !isAudio(info.suffix()) || present.contains(path)) {
                continue;
            }
            present.insert(path);
            ++seen;
            const auto old = known.constFind(path);
            if (old != known.cend() && old->first == info.lastModified().toMSecsSinceEpoch() && old->second == info.size()) {
                continue;
            }
            const Tags tags = readTags(path, true);
            Song s;
            s.path = path;
            s.mtime = info.lastModified().toMSecsSinceEpoch();
            s.size = info.size();
            s.title = tags.title.isEmpty() ? info.completeBaseName() : tags.title;
            s.artist = tags.artist;
            s.album = tags.album;
            s.albumArtist = tags.albumArtist;
            s.genre = tags.genre;
            s.composer = tags.composer;
            s.year = tags.year;
            s.track = tags.track;
            s.disc = tags.disc;
            s.compilation = tags.compilation;
            s.duration = tags.durationMs;
            s.bitrate = tags.bitrate;
            s.sampleRate = tags.sampleRate;
            s.kind = tags.kind;
            s.lyrics = tags.lyrics;
            s.added = QDateTime::currentMSecsSinceEpoch();
            s.art = keepArtwork(artFolder, s.albumKey(), tags.artwork, path);
            batch.append(s);
            if (batch.size() >= 50) {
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
    qRegisterMetaType<QVector<Song>>();
    qRegisterMetaType<QHash<QString, QPair<qint64, qint64>>>();
    qRegisterMetaType<QSet<QString>>();
    openDatabase();
    load();

    m_scanner = new SongScanner;
    m_scanner->moveToThread(&m_thread);
    connect(&m_thread, &QThread::finished, m_scanner, &QObject::deleteLater);
    connect(this, &Library::startScan, m_scanner, &SongScanner::scan);
    connect(m_scanner, &SongScanner::found, this, &Library::addFound);
    connect(m_scanner, &SongScanner::finished, this, &Library::scanFinished);
    m_thread.start(QThread::LowPriority);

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

QString Library::artFolder() const
{
    return QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/artwork");
}

void Library::openDatabase()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dir);
    m_db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), QStringLiteral("music"));
    m_db.setDatabaseName(dir + QStringLiteral("/Music.db"));
    if (!m_db.open()) {
        qWarning("Music: the library database could not be opened: %s", qPrintable(m_db.lastError().text()));
        return;
    }
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("PRAGMA journal_mode=WAL"));
    q.exec(QStringLiteral("PRAGMA synchronous=NORMAL"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS songs (path TEXT PRIMARY KEY, data TEXT)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS state (path TEXT PRIMARY KEY, plays INTEGER DEFAULT 0, last_played INTEGER DEFAULT 0, favourite INTEGER DEFAULT 0, added INTEGER)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS playlists (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, created INTEGER)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS playlist_items (playlist INTEGER, path TEXT, position INTEGER)"));
}

void Library::load()
{
    QHash<QString, std::tuple<int, qint64, bool, qint64>> state;
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("SELECT path, plays, last_played, favourite, added FROM state"));
    while (q.next()) {
        state.insert(q.value(0).toString(), {q.value(1).toInt(), q.value(2).toLongLong(), q.value(3).toBool(), q.value(4).toLongLong()});
    }
    q.exec(QStringLiteral("SELECT path, data FROM songs"));
    while (q.next()) {
        Song s;
        s.path = q.value(0).toString();
        songFromJson(s, QJsonDocument::fromJson(q.value(1).toByteArray()).object());
        const auto it = state.constFind(s.path);
        if (it != state.cend()) {
            s.plays = std::get<0>(*it);
            s.lastPlayed = std::get<1>(*it);
            s.favourite = std::get<2>(*it);
            if (std::get<3>(*it) > 0) {
                s.added = std::get<3>(*it);
            }
        }
        m_songs.append(s);
    }
    q.exec(QStringLiteral("SELECT id, name, created FROM playlists ORDER BY created"));
    while (q.next()) {
        m_playlists.append({q.value(0).toInt(), q.value(1).toString(), q.value(2).toLongLong(), {}});
    }
    q.exec(QStringLiteral("SELECT playlist, path FROM playlist_items ORDER BY playlist, position"));
    while (q.next()) {
        const int id = q.value(0).toInt();
        for (auto &p : m_playlists) {
            if (p.id == id) {
                p.paths.append(q.value(1).toString());
            }
        }
    }
    reindex();
}

void Library::reindex()
{
    // By album artist, album, disc and track: the order an album's songs play in.
    std::sort(m_songs.begin(), m_songs.end(), [](const Song &a, const Song &b) {
        const QString ka = a.albumKey(), kb = b.albumKey();
        if (ka != kb) {
            return ka < kb;
        }
        if (a.disc != b.disc) {
            return a.disc < b.disc;
        }
        if (a.track != b.track) {
            return a.track < b.track;
        }
        return a.path < b.path;
    });
    m_index.clear();
    for (int i = 0; i < m_songs.size(); ++i) {
        m_index.insert(m_songs[i].path, i);
    }
}

void Library::bump()
{
    ++m_revision;
    Q_EMIT changed();
}

const Song *Library::find(const QString &path) const
{
    const int i = m_index.value(path, -1);
    return i >= 0 ? &m_songs[i] : nullptr;
}

// ---- folders and scanning ---------------------------------------------------------------

QStringList Library::folders() const
{
    return QSettings().value(QStringLiteral("library/folders"), QStringList{QStandardPaths::writableLocation(QStandardPaths::MusicLocation)}).toStringList();
}

void Library::setFolders(const QStringList &folders)
{
    QSettings().setValue(QStringLiteral("library/folders"), folders);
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
    const QString path = folder.startsWith(QLatin1String("file:")) ? QUrl(folder).toLocalFile() : folder;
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
    return QFileDialog::getExistingDirectory(nullptr, title, QStandardPaths::writableLocation(QStandardPaths::MusicLocation));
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
    for (const Song &s : std::as_const(m_songs)) {
        known.insert(s.path, {s.mtime, s.size});
    }
    Q_EMIT startScan(folders(), known, artFolder());
}

void Library::addFound(const QVector<Song> &found, int seen)
{
    m_scanned = seen;
    Q_EMIT scanningChanged();
    if (found.isEmpty()) {
        return;
    }
    m_db.transaction();
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR REPLACE INTO songs (path, data) VALUES (?, ?)"));
    for (Song s : found) {
        const int at = m_index.value(s.path, -1);
        if (at >= 0) {
            const Song &old = m_songs[at];
            s.added = old.added;
            s.plays = old.plays;
            s.lastPlayed = old.lastPlayed;
            s.favourite = old.favourite;
            m_songs[at] = s;
        } else {
            QSqlQuery st(m_db);
            st.prepare(QStringLiteral("SELECT plays, last_played, favourite, added FROM state WHERE path = ?"));
            st.addBindValue(s.path);
            if (st.exec() && st.next()) {
                s.plays = st.value(0).toInt();
                s.lastPlayed = st.value(1).toLongLong();
                s.favourite = st.value(2).toBool();
                if (st.value(3).toLongLong() > 0) {
                    s.added = st.value(3).toLongLong();
                }
            }
            m_songs.append(s);
            m_index.insert(s.path, m_songs.size() - 1);
        }
        q.addBindValue(s.path);
        q.addBindValue(QString::fromUtf8(QJsonDocument(songJson(s)).toJson(QJsonDocument::Compact)));
        q.exec();
    }
    m_db.commit();
    reindex();
    bump();
}

void Library::scanFinished(const QSet<QString> &present, const QStringList &directories)
{
    QStringList gone;
    for (const Song &s : std::as_const(m_songs)) {
        if (!present.contains(s.path)) {
            gone.append(s.path);
        }
    }
    if (!gone.isEmpty()) {
        m_db.transaction();
        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("DELETE FROM songs WHERE path = ?"));
        for (const QString &path : std::as_const(gone)) {
            q.addBindValue(path);
            q.exec();
        }
        m_db.commit();
        m_songs.erase(std::remove_if(m_songs.begin(), m_songs.end(), [&present](const Song &s) {
                          return !present.contains(s.path);
                      }),
                      m_songs.end());
        reindex();
        bump();
    }
    // A song read before the one of its album that carries the artwork has none yet: it
    // takes its album's now.
    bool filled = false;
    m_db.transaction();
    QSqlQuery w(m_db);
    w.prepare(QStringLiteral("INSERT OR REPLACE INTO songs (path, data) VALUES (?, ?)"));
    for (Song &s : m_songs) {
        if (!s.art.isEmpty()) {
            continue;
        }
        const QString file = artFolder() + QLatin1Char('/') + artName(s.albumKey());
        if (QFileInfo::exists(file)) {
            s.art = file;
            filled = true;
            w.addBindValue(s.path);
            w.addBindValue(QString::fromUtf8(QJsonDocument(songJson(s)).toJson(QJsonDocument::Compact)));
            w.exec();
        }
    }
    m_db.commit();
    if (filled) {
        bump();
    }
    if (!m_watcher.directories().isEmpty()) {
        m_watcher.removePaths(m_watcher.directories());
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

int Library::addChosen(bool folder)
{
    QStringList chosen;
    if (folder) {
        const QString dir = QFileDialog::getExistingDirectory(nullptr, QStringLiteral("Add to Library"), QDir::homePath());
        if (!dir.isEmpty()) {
            QDirIterator it(dir, QDir::Files, QDirIterator::Subdirectories);
            while (it.hasNext()) {
                const QString f = it.next();
                if (isAudio(QFileInfo(f).suffix())) {
                    chosen.append(f);
                }
            }
        }
    } else {
        chosen = QFileDialog::getOpenFileNames(nullptr, QStringLiteral("Add to Library"), QDir::homePath(),
                                               QStringLiteral("Audio Files (*.mp3 *.m4a *.mp4 *.aac *.flac *.ogg *.oga *.opus *.wav);;All Files (*)"));
    }
    if (chosen.isEmpty()) {
        return 0;
    }
    const QString music = QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
    if (copyImports()) {
        // Into Music, in a folder for the artist and one for the album, as Music keeps its
        // own media folder.
        for (const QString &file : std::as_const(chosen)) {
            const Tags tags = readTags(file, false);
            Song s;
            s.artist = tags.artist;
            s.albumArtist = tags.albumArtist;
            s.compilation = tags.compilation;
            const QString folderPath = music + QLatin1Char('/') + folderName(s.shownAlbumArtist()) + QLatin1Char('/')
                + folderName(tags.album.isEmpty() ? QStringLiteral("Unknown Album") : tags.album);
            QDir().mkpath(folderPath);
            QFile::copy(file, uniquePath(folderPath, QFileInfo(file).fileName()));
        }
        if (!folders().contains(music)) {
            addFolder(music);
        }
    } else {
        QStringList list = folders();
        for (const QString &file : std::as_const(chosen)) {
            const QString canonical = QFileInfo(file).canonicalFilePath();
            bool inside = false;
            for (const QString &f : std::as_const(list)) {
                const QString root = QFileInfo(f).canonicalFilePath();
                inside = inside || (!root.isEmpty() && canonical.startsWith(root + QLatin1Char('/')));
            }
            if (!inside) {
                list.append(QFileInfo(file).absolutePath());
            }
        }
        list.removeDuplicates();
        QSettings().setValue(QStringLiteral("library/folders"), list);
        Q_EMIT foldersChanged();
    }
    rescan();
    return chosen.size();
}

// ---- what the views show ----------------------------------------------------------------

QString Library::durationText(qint64 ms)
{
    const qint64 s = (ms + 500) / 1000;
    const qint64 h = s / 3600, m = s % 3600 / 60, r = s % 60;
    if (h > 0) {
        return QStringLiteral("%1:%2:%3").arg(h).arg(m, 2, 10, QLatin1Char('0')).arg(r, 2, 10, QLatin1Char('0'));
    }
    return QStringLiteral("%1:%2").arg(m).arg(r, 2, 10, QLatin1Char('0'));
}

QString Library::summary(int songs, qint64 ms) const
{
    const qint64 minutes = (ms + 30000) / 60000;
    QString time;
    if (minutes >= 60) {
        const qint64 hours = minutes / 60, rest = minutes % 60;
        time = (hours == 1 ? QStringLiteral("1 hour") : QStringLiteral("%1 hours").arg(hours))
            + (rest > 0 ? (rest == 1 ? QStringLiteral(", 1 minute") : QStringLiteral(", %1 minutes").arg(rest)) : QString());
    } else {
        time = minutes == 1 ? QStringLiteral("1 minute") : QStringLiteral("%1 minutes").arg(minutes);
    }
    return (songs == 1 ? QStringLiteral("1 song") : QStringLiteral("%1 songs").arg(QLocale().toString(songs))) + QStringLiteral(", ") + time;
}

QVariantMap Library::songMap(const Song &s)
{
    return {
        {QStringLiteral("path"), s.path},
        {QStringLiteral("title"), s.title},
        {QStringLiteral("artist"), s.artist.isEmpty() ? QStringLiteral("Unknown Artist") : s.artist},
        {QStringLiteral("album"), s.album},
        {QStringLiteral("albumArtist"), s.shownAlbumArtist()},
        {QStringLiteral("albumKey"), s.albumKey()},
        {QStringLiteral("genre"), s.genre},
        {QStringLiteral("composer"), s.composer},
        {QStringLiteral("year"), s.year},
        {QStringLiteral("track"), s.track},
        {QStringLiteral("disc"), s.disc},
        {QStringLiteral("duration"), double(s.duration)},
        {QStringLiteral("durationText"), durationText(s.duration)},
        {QStringLiteral("art"), s.art.isEmpty() ? QString() : QUrl::fromLocalFile(s.art).toString()},
        {QStringLiteral("plays"), s.plays},
        {QStringLiteral("favourite"), s.favourite},
        {QStringLiteral("lyrics"), s.lyrics},
        {QStringLiteral("kind"), s.kind},
        {QStringLiteral("bitrate"), s.bitrate},
        {QStringLiteral("sampleRate"), s.sampleRate},
        {QStringLiteral("added"), double(s.added)},
    };
}

QVariantMap Library::song(const QString &path) const
{
    const Song *s = find(path);
    return s ? songMap(*s) : QVariantMap();
}

QVariantList Library::albums(const QString &artist, const QString &genre, const QString &order) const
{
    struct Entry {
        QString key, title, artist, genre, art;
        int year = 0, count = 0;
        qint64 added = 0;
    };
    QVector<Entry> list;
    QHash<QString, int> byKey;
    for (const Song &s : m_songs) {
        if (!artist.isEmpty() && s.shownAlbumArtist().compare(artist, Qt::CaseInsensitive) != 0
            && s.artist.compare(artist, Qt::CaseInsensitive) != 0) {
            continue;
        }
        if (!genre.isEmpty() && s.genre.compare(genre, Qt::CaseInsensitive) != 0) {
            continue;
        }
        const QString key = s.albumKey();
        int i = byKey.value(key, -1);
        if (i < 0) {
            list.append({key, s.album.isEmpty() ? QStringLiteral("Unknown Album") : s.album, s.shownAlbumArtist(), s.genre, s.art, s.year, 0, s.added});
            i = list.size() - 1;
            byKey.insert(key, i);
        }
        Entry &e = list[i];
        ++e.count;
        e.added = qMax(e.added, s.added);
        if (e.art.isEmpty()) {
            e.art = s.art;
        }
        if (!e.year) {
            e.year = s.year;
        }
        if (e.genre.isEmpty()) {
            e.genre = s.genre;
        }
    }
    QCollator &c = collator();
    if (order == QLatin1String("added")) {
        std::sort(list.begin(), list.end(), [](const Entry &a, const Entry &b) { return a.added > b.added; });
    } else if (order == QLatin1String("title")) {
        std::sort(list.begin(), list.end(), [&c](const Entry &a, const Entry &b) { return c.compare(a.title, b.title) < 0; });
    } else if (order == QLatin1String("year")) {
        std::sort(list.begin(), list.end(), [&c](const Entry &a, const Entry &b) {
            return a.year != b.year ? a.year > b.year : c.compare(a.title, b.title) < 0;
        });
    } else {
        std::sort(list.begin(), list.end(), [&c](const Entry &a, const Entry &b) {
            const int r = c.compare(sortName(a.artist), sortName(b.artist));
            return r != 0 ? r < 0 : (a.year != b.year ? a.year < b.year : c.compare(a.title, b.title) < 0);
        });
    }
    QVariantList out;
    for (const Entry &e : std::as_const(list)) {
        out.append(QVariantMap{
            {QStringLiteral("key"), e.key}, {QStringLiteral("title"), e.title}, {QStringLiteral("artist"), e.artist},
            {QStringLiteral("genre"), e.genre}, {QStringLiteral("year"), e.year}, {QStringLiteral("count"), e.count},
            {QStringLiteral("art"), e.art.isEmpty() ? QString() : QUrl::fromLocalFile(e.art).toString()},
        });
    }
    return out;
}

QVariantMap Library::album(const QString &key) const
{
    QVariantList songs;
    QVariantMap info;
    qint64 total = 0;
    QSet<int> discs;
    for (const Song &s : m_songs) {
        if (s.albumKey() != key) {
            continue;
        }
        if (info.isEmpty()) {
            info = {
                {QStringLiteral("key"), key},
                {QStringLiteral("title"), s.album.isEmpty() ? QStringLiteral("Unknown Album") : s.album},
                {QStringLiteral("artist"), s.shownAlbumArtist()},
                {QStringLiteral("year"), s.year},
                {QStringLiteral("genre"), s.genre},
            };
        }
        if (info.value(QStringLiteral("art")).toString().isEmpty() && !s.art.isEmpty()) {
            info.insert(QStringLiteral("art"), QUrl::fromLocalFile(s.art).toString());
        }
        if (!info.value(QStringLiteral("year")).toInt() && s.year) {
            info.insert(QStringLiteral("year"), s.year);
        }
        if (info.value(QStringLiteral("genre")).toString().isEmpty()) {
            info.insert(QStringLiteral("genre"), s.genre);
        }
        discs.insert(s.disc);
        total += s.duration;
        songs.append(songMap(s));
    }
    info.insert(QStringLiteral("songs"), songs);
    info.insert(QStringLiteral("count"), songs.size());
    info.insert(QStringLiteral("duration"), double(total));
    info.insert(QStringLiteral("discs"), discs.size());
    info.insert(QStringLiteral("summary"), summary(int(songs.size()), total));
    return info;
}

QVariantList Library::artists() const
{
    QHash<QString, QPair<QString, QString>> byName; // lower name -> (name, art)
    QHash<QString, QSet<QString>> albums;
    for (const Song &s : m_songs) {
        const QString name = s.shownAlbumArtist();
        const QString lower = name.toLower();
        auto it = byName.find(lower);
        if (it == byName.end()) {
            it = byName.insert(lower, {name, s.art});
        } else if (it->second.isEmpty()) {
            it->second = s.art;
        }
        albums[lower].insert(s.albumKey());
    }
    QList<QString> keys = byName.keys();
    QCollator &c = collator();
    std::sort(keys.begin(), keys.end(), [&](const QString &a, const QString &b) {
        return c.compare(sortName(byName[a].first), sortName(byName[b].first)) < 0;
    });
    QVariantList out;
    for (const QString &k : std::as_const(keys)) {
        const auto &v = byName[k];
        out.append(QVariantMap{{QStringLiteral("name"), v.first},
                               {QStringLiteral("art"), v.second.isEmpty() ? QString() : QUrl::fromLocalFile(v.second).toString()},
                               {QStringLiteral("albums"), albums[k].size()}});
    }
    return out;
}

QVariantList Library::genres() const
{
    QMap<QString, std::tuple<QString, int, QString>> byName;
    for (const Song &s : m_songs) {
        const QString g = s.genre.isEmpty() ? QStringLiteral("Unknown Genre") : s.genre;
        auto &e = byName[g.toLower()];
        if (std::get<0>(e).isEmpty()) {
            std::get<0>(e) = g;
        }
        ++std::get<1>(e);
        if (std::get<2>(e).isEmpty()) {
            std::get<2>(e) = s.art;
        }
    }
    QVariantList out;
    for (const auto &e : std::as_const(byName)) {
        out.append(QVariantMap{{QStringLiteral("name"), std::get<0>(e)}, {QStringLiteral("count"), std::get<1>(e)},
                               {QStringLiteral("art"), std::get<2>(e).isEmpty() ? QString() : QUrl::fromLocalFile(std::get<2>(e)).toString()}});
    }
    return out;
}

QVariantMap Library::search(const QString &text) const
{
    const QStringList words = text.trimmed().split(QLatin1Char(' '), Qt::SkipEmptyParts);
    if (words.isEmpty()) {
        return {};
    }
    const auto matches = [&words](const QString &hay) {
        for (const QString &w : words) {
            if (!hay.contains(w, Qt::CaseInsensitive)) {
                return false;
            }
        }
        return true;
    };
    QVariantList artists, albums, songs;
    for (const QVariant &a : this->artists()) {
        if (matches(a.toMap().value(QStringLiteral("name")).toString())) {
            artists.append(a);
        }
    }
    for (const QVariant &a : this->albums()) {
        const QVariantMap m = a.toMap();
        if (matches(m.value(QStringLiteral("title")).toString() + QLatin1Char(' ') + m.value(QStringLiteral("artist")).toString())) {
            albums.append(a);
        }
    }
    for (const Song &s : m_songs) {
        if (matches(s.title + QLatin1Char(' ') + s.artist + QLatin1Char(' ') + s.album + QLatin1Char(' ') + s.composer)) {
            songs.append(songMap(s));
            if (songs.size() >= 200) {
                break;
            }
        }
    }
    return {{QStringLiteral("artists"), artists}, {QStringLiteral("albums"), albums}, {QStringLiteral("songs"), songs}};
}

// ---- playlists --------------------------------------------------------------------------

QVariantList Library::playlists() const
{
    QVariantList out;
    for (const auto &p : m_playlists) {
        QStringList arts;
        qint64 total = 0;
        for (const QString &path : p.paths) {
            const Song *s = find(path);
            if (!s) {
                continue;
            }
            total += s->duration;
            const QString art = s->art.isEmpty() ? QString() : QUrl::fromLocalFile(s->art).toString();
            if (!art.isEmpty() && !arts.contains(art) && arts.size() < 4) {
                arts.append(art);
            }
        }
        out.append(QVariantMap{{QStringLiteral("id"), p.id}, {QStringLiteral("name"), p.name}, {QStringLiteral("count"), p.paths.size()},
                               {QStringLiteral("arts"), arts}, {QStringLiteral("summary"), summary(int(p.paths.size()), total)}});
    }
    return out;
}

QStringList Library::playlistPaths(int id) const
{
    for (const auto &p : m_playlists) {
        if (p.id == id) {
            return p.paths;
        }
    }
    return {};
}

QString Library::playlistName(int id) const
{
    for (const auto &p : m_playlists) {
        if (p.id == id) {
            return p.name;
        }
    }
    return {};
}

QString Library::uniquePlaylistName(const QString &base) const
{
    QString name = base;
    for (int n = 2; std::any_of(m_playlists.cbegin(), m_playlists.cend(), [&name](const Playlist &p) { return p.name == name; }); ++n) {
        name = base + QLatin1Char(' ') + QString::number(n);
    }
    return name;
}

void Library::writePlaylist(int id)
{
    for (const auto &p : m_playlists) {
        if (p.id != id) {
            continue;
        }
        m_db.transaction();
        QSqlQuery d(m_db);
        d.prepare(QStringLiteral("DELETE FROM playlist_items WHERE playlist = ?"));
        d.addBindValue(id);
        d.exec();
        QSqlQuery q(m_db);
        q.prepare(QStringLiteral("INSERT INTO playlist_items (playlist, path, position) VALUES (?, ?, ?)"));
        for (int i = 0; i < p.paths.size(); ++i) {
            q.addBindValue(id);
            q.addBindValue(p.paths[i]);
            q.addBindValue(i);
            q.exec();
        }
        m_db.commit();
    }
    Q_EMIT playlistsChanged();
    bump();
}

int Library::createPlaylist(const QString &name, const QStringList &paths)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT INTO playlists (name, created) VALUES (?, ?)"));
    q.addBindValue(name);
    q.addBindValue(QDateTime::currentMSecsSinceEpoch());
    q.exec();
    const int id = q.lastInsertId().toInt();
    m_playlists.append({id, name, QDateTime::currentMSecsSinceEpoch(), paths});
    writePlaylist(id);
    return id;
}

void Library::renamePlaylist(int id, const QString &name)
{
    for (auto &p : m_playlists) {
        if (p.id == id && !name.trimmed().isEmpty()) {
            p.name = name.trimmed();
            QSqlQuery q(m_db);
            q.prepare(QStringLiteral("UPDATE playlists SET name = ? WHERE id = ?"));
            q.addBindValue(p.name);
            q.addBindValue(id);
            q.exec();
        }
    }
    Q_EMIT playlistsChanged();
}

void Library::deletePlaylist(int id)
{
    for (const char *sql : {"DELETE FROM playlists WHERE id = ?", "DELETE FROM playlist_items WHERE playlist = ?"}) {
        QSqlQuery q(m_db);
        q.prepare(QString::fromLatin1(sql));
        q.addBindValue(id);
        q.exec();
    }
    m_playlists.erase(std::remove_if(m_playlists.begin(), m_playlists.end(), [id](const Playlist &p) { return p.id == id; }), m_playlists.end());
    Q_EMIT playlistsChanged();
    bump();
}

void Library::addToPlaylist(int id, const QStringList &paths)
{
    for (auto &p : m_playlists) {
        if (p.id == id) {
            p.paths.append(paths);
        }
    }
    writePlaylist(id);
}

void Library::removeFromPlaylist(int id, const QVariantList &positions)
{
    QList<int> list;
    for (const QVariant &v : positions) {
        list.append(v.toInt());
    }
    std::sort(list.begin(), list.end(), std::greater<int>());
    for (auto &p : m_playlists) {
        if (p.id == id) {
            for (int at : std::as_const(list)) {
                if (at >= 0 && at < p.paths.size()) {
                    p.paths.removeAt(at);
                }
            }
        }
    }
    writePlaylist(id);
}

void Library::movePlaylistItems(int id, const QVariantList &positions, int to)
{
    for (auto &p : m_playlists) {
        if (p.id != id) {
            continue;
        }
        QList<int> list;
        for (const QVariant &v : positions) {
            list.append(v.toInt());
        }
        std::sort(list.begin(), list.end());
        QStringList moving;
        int before = 0;
        for (int at : std::as_const(list)) {
            if (at >= 0 && at < p.paths.size()) {
                moving.append(p.paths[at]);
                before += at < to;
            }
        }
        for (int i = list.size() - 1; i >= 0; --i) {
            if (list[i] >= 0 && list[i] < p.paths.size()) {
                p.paths.removeAt(list[i]);
            }
        }
        int insertAt = qBound(0, to - before, int(p.paths.size()));
        for (const QString &path : std::as_const(moving)) {
            p.paths.insert(insertAt++, path);
        }
    }
    writePlaylist(id);
}

// ---- what Music keeps of each song ------------------------------------------------------

void Library::writeState(const Song &s)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT OR REPLACE INTO state (path, plays, last_played, favourite, added) VALUES (?, ?, ?, ?, ?)"));
    q.addBindValue(s.path);
    q.addBindValue(s.plays);
    q.addBindValue(s.lastPlayed);
    q.addBindValue(s.favourite ? 1 : 0);
    q.addBindValue(s.added);
    q.exec();
}

void Library::setFavourite(const QStringList &paths, bool favourite)
{
    QStringList touched;
    for (const QString &path : paths) {
        const int i = m_index.value(path, -1);
        if (i >= 0 && m_songs[i].favourite != favourite) {
            m_songs[i].favourite = favourite;
            writeState(m_songs[i]);
            touched.append(path);
        }
    }
    if (!touched.isEmpty()) {
        Q_EMIT songsUpdated(touched);
    }
}

void Library::notePlayed(const QString &path)
{
    const int i = m_index.value(path, -1);
    if (i < 0) {
        return;
    }
    ++m_songs[i].plays;
    m_songs[i].lastPlayed = QDateTime::currentMSecsSinceEpoch();
    writeState(m_songs[i]);
    Q_EMIT songsUpdated({path});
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
