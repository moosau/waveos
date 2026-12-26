#pragma once

#include <QFileSystemWatcher>
#include <QHash>
#include <QObject>
#include <QSet>
#include <QSqlDatabase>
#include <QThread>
#include <QTimer>
#include <QVariant>
#include <QVector>
#include <QtQml/qqmlregistration.h>

// One song of the library.
struct Song {
    QString path;
    qint64 mtime = 0;
    qint64 size = 0;
    QString title;
    QString artist;
    QString album;
    QString albumArtist;
    QString genre;
    QString composer;
    int year = 0;
    int track = 0;
    int disc = 0;
    bool compilation = false;
    qint64 duration = 0;
    int bitrate = 0;
    int sampleRate = 0;
    QString kind;
    QString lyrics;
    QString art; // the album's artwork, as kept in the cache; empty for none
    qint64 added = 0;
    // What Music keeps of it.
    int plays = 0;
    qint64 lastPlayed = 0;
    bool favourite = false;

    // The album it is on: its album artist (or artist) and its name.
    QString albumKey() const;
    QString shownAlbumArtist() const;
};
Q_DECLARE_TYPEINFO(Song, Q_RELOCATABLE_TYPE);

// Reads the music folders in a thread of its own: every song in them, its tags and length,
// and its album's artwork (from the file, or a cover picture beside it), for the songs new
// or changed since last time.
class SongScanner : public QObject
{
    Q_OBJECT

public:
    using QObject::QObject;

public Q_SLOTS:
    void scan(const QStringList &folders, const QHash<QString, QPair<qint64, qint64>> &known, const QString &artFolder);

Q_SIGNALS:
    void found(const QVector<Song> &songs, int seen);
    void finished(const QSet<QString> &present, const QStringList &directories);
};

// Music's library: the songs in ~/Music and the folders added in Settings, with what Music
// keeps of them (when each was added, how often played, favourites) and the playlists made
// here, in a database of its own (~/.local/share/waveos/waveos-music/Music.db). The files
// are only read.
class Library : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("There is one library, the app's.")
    Q_PROPERTY(QStringList folders READ folders WRITE setFolders NOTIFY foldersChanged)
    Q_PROPERTY(bool copyImports READ copyImports WRITE setCopyImports NOTIFY foldersChanged)
    Q_PROPERTY(bool scanning READ scanning NOTIFY scanningChanged)
    Q_PROPERTY(int scanned READ scanned NOTIFY scanningChanged)
    Q_PROPERTY(int count READ count NOTIFY changed)
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(QVariantList playlists READ playlists NOTIFY playlistsChanged)

public:
    explicit Library(QObject *parent = nullptr);
    ~Library() override;

    QStringList folders() const;
    void setFolders(const QStringList &folders);
    bool copyImports() const;
    void setCopyImports(bool copy);
    bool scanning() const { return m_scanning; }
    int scanned() const { return m_scanned; }
    int count() const { return m_songs.size(); }
    int revision() const { return m_revision; }
    QVariantList playlists() const;

    const QVector<Song> &songs() const { return m_songs; }
    int indexOf(const QString &path) const { return m_index.value(path, -1); }
    const Song *find(const QString &path) const;
    QStringList playlistPaths(int id) const;

    // The albums, as the Albums view lists them: by album artist, then name.
    // `artist` and `genre` narrow it; `order` "artist" (default), "title", "year" or "added".
    Q_INVOKABLE QVariantList albums(const QString &artist = {}, const QString &genre = {}, const QString &order = {}) const;
    // One album: {key, title, artist, year, genre, art, duration, count, songs: [...]}.
    Q_INVOKABLE QVariantMap album(const QString &key) const;
    Q_INVOKABLE QVariantList artists() const;
    Q_INVOKABLE QVariantList genres() const;
    // Search's results: {artists, albums, songs}.
    Q_INVOKABLE QVariantMap search(const QString &text) const;
    Q_INVOKABLE QVariantMap song(const QString &path) const;
    static QVariantMap songMap(const Song &s);
    static QString durationText(qint64 ms);
    // "12 songs, 48 minutes".
    Q_INVOKABLE QString summary(int songs, qint64 ms) const;

    Q_INVOKABLE void rescan();
    Q_INVOKABLE void addFolder(const QString &folder);
    Q_INVOKABLE void removeFolder(const QString &folder);
    Q_INVOKABLE QString chooseFolder(const QString &title);
    // File > Add to Library: songs or a folder, copied into Music (by artist and album) or
    // added where they are, as Settings says.
    Q_INVOKABLE int addChosen(bool folder);

    Q_INVOKABLE int createPlaylist(const QString &name, const QStringList &paths);
    Q_INVOKABLE void renamePlaylist(int id, const QString &name);
    Q_INVOKABLE void deletePlaylist(int id);
    Q_INVOKABLE void addToPlaylist(int id, const QStringList &paths);
    Q_INVOKABLE void removeFromPlaylist(int id, const QVariantList &positions);
    Q_INVOKABLE void movePlaylistItems(int id, const QVariantList &positions, int to);
    Q_INVOKABLE QString playlistName(int id) const;
    Q_INVOKABLE QString uniquePlaylistName(const QString &base) const;

    Q_INVOKABLE void setFavourite(const QStringList &paths, bool favourite);
    Q_INVOKABLE void notePlayed(const QString &path);
    Q_INVOKABLE void showInFiles(const QString &path);

Q_SIGNALS:
    void foldersChanged();
    void scanningChanged();
    void changed();
    void playlistsChanged();
    void songsUpdated(const QStringList &paths);
    void startScan(const QStringList &folders, const QHash<QString, QPair<qint64, qint64>> &known, const QString &artFolder);
    void failed(const QString &title, const QString &message);

private:
    void openDatabase();
    void load();
    void addFound(const QVector<Song> &songs, int seen);
    void scanFinished(const QSet<QString> &present, const QStringList &directories);
    void reindex();
    void bump();
    void writeState(const Song &s);
    QString artFolder() const;
    void writePlaylist(int id);

    QSqlDatabase m_db;
    QVector<Song> m_songs;
    QHash<QString, int> m_index;
    struct Playlist {
        int id = 0;
        QString name;
        qint64 created = 0;
        QStringList paths;
    };
    QVector<Playlist> m_playlists;
    QThread m_thread;
    SongScanner *m_scanner = nullptr;
    QFileSystemWatcher m_watcher;
    QTimer m_rescanSoon;
    bool m_scanning = false;
    bool m_scanAgain = false;
    int m_scanned = 0;
    int m_revision = 0;
};
