#pragma once

#include <QDateTime>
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

// One photo or video of the library, as Photos knows it.
struct Media {
    QString path; // where the file is; for one in Recently Deleted, where it is kept until then
    QString original; // in Recently Deleted: where it was
    qint64 mtime = 0;
    qint64 size = 0;
    qint64 taken = 0; // when it was taken, in milliseconds (the local time it was taken at)
    int width = 0;
    int height = 0;
    int kinds = 0; // Library::Kind flags
    qint64 duration = 0; // a video's length, in milliseconds
    QString make;
    QString model;
    QString lens;
    double fNumber = 0;
    double exposure = 0;
    double focalLength = 0;
    int iso = 0;
    bool hasLocation = false;
    double latitude = 0;
    double longitude = 0;
    qint64 added = 0; // when it came into the library
    // What Photos keeps of it: none of it is written into the file.
    bool favourite = false;
    QString edits; // JSON, see Render.h
    QString caption;
    qint64 deletedAt = 0;
    int deletedId = 0;
};
Q_DECLARE_TYPEINFO(Media, Q_RELOCATABLE_TYPE);

// Reads the library's folders in a thread of its own: every picture and video in them, and
// what its header and Exif say, for the ones that are new or changed since last time.
class Scanner : public QObject
{
    Q_OBJECT

public:
    using QObject::QObject;

public Q_SLOTS:
    void scan(const QStringList &folders, const QHash<QString, QPair<qint64, qint64>> &known, const QStringList &skip);

Q_SIGNALS:
    void found(const QVector<Media> &items, int seen);
    void finished(const QSet<QString> &present, const QStringList &directories);
};

// Photos' library: the pictures and videos in ~/Pictures and the folders added in Settings,
// sorted by when they were taken, with what Photos keeps of them (favourites, edits,
// captions, albums, imports, Recently Deleted) in a database of its own
// (~/.local/share/waveos/waveos-photos/Photos.db). The files themselves are only read, except
// when they are deleted (moved into Recently Deleted, and back) or imported.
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
    Q_PROPERTY(int deletedCount READ deletedCount NOTIFY changed)
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(QVariantList albums READ albums NOTIFY albumsChanged)
    Q_PROPERTY(QVariantMap counts READ counts NOTIFY changed)

public:
    enum Kind {
        Video = 1,
        Screenshot = 2,
        ScreenRecording = 4,
        Animated = 8,
        Raw = 16,
        Panorama = 32,
    };
    Q_ENUM(Kind)

    explicit Library(QObject *parent = nullptr);
    ~Library() override;

    QStringList folders() const;
    void setFolders(const QStringList &folders);
    bool copyImports() const;
    void setCopyImports(bool copy);
    bool scanning() const { return m_scanning; }
    int scanned() const { return m_scanned; }
    int count() const { return m_items.size(); }
    int deletedCount() const { return m_deleted.size(); }
    int revision() const { return m_revision; }
    QVariantList albums() const;
    QVariantMap counts() const;

    const QVector<Media> &items() const { return m_items; }
    const QVector<Media> &deleted() const { return m_deleted; }
    int indexOf(const QString &path) const { return m_index.value(path, -1); }
    QStringList albumPaths(int album) const;
    QHash<QString, qint64> imports() const { return m_imports; }

    // The edits of a picture, for the threads that draw thumbnails.
    static QString editsFor(const QString &path);
    // Where thumbnails are kept.
    static QString thumbnailFolder();

    Q_INVOKABLE void rescan();
    Q_INVOKABLE void addFolder(const QString &folder);
    Q_INVOKABLE void removeFolder(const QString &folder);
    Q_INVOKABLE QString chooseFolder(const QString &title);

    Q_INVOKABLE void setFavourite(const QStringList &paths, bool favourite);
    Q_INVOKABLE void rotate(const QStringList &paths, int degrees);
    Q_INVOKABLE void setEdits(const QString &path, const QString &edits);
    Q_INVOKABLE void revert(const QStringList &paths);
    Q_INVOKABLE void setCaption(const QString &path, const QString &caption);
    Q_INVOKABLE QString edits(const QString &path) const;

    // Delete: into Recently Deleted, where it waits 30 days; Recover puts it back.
    Q_INVOKABLE void remove(const QStringList &paths);
    Q_INVOKABLE void recover(const QStringList &paths);
    Q_INVOKABLE void purge(const QStringList &paths);
    Q_INVOKABLE void emptyDeleted();

    Q_INVOKABLE int createAlbum(const QString &name, const QStringList &paths);
    Q_INVOKABLE void renameAlbum(int album, const QString &name);
    Q_INVOKABLE void deleteAlbum(int album);
    Q_INVOKABLE void addToAlbum(int album, const QStringList &paths);
    Q_INVOKABLE void removeFromAlbum(int album, const QStringList &paths);
    Q_INVOKABLE QString albumName(int album) const;
    Q_INVOKABLE QString uniqueAlbumName(const QString &base) const;

    // File > Import: pictures and videos from elsewhere, copied into Pictures or added
    // where they are, as Settings says. Returns how many came in.
    Q_INVOKABLE int importChosen(bool folder);
    Q_INVOKABLE int importPaths(const QStringList &paths);

    // File > Export: copies (with their edits drawn in, or as they were) into a folder chosen.
    Q_INVOKABLE int exportChosen(const QStringList &paths, bool unmodified);
    // Image > Duplicate: a copy of each beside it, with its edits drawn in.
    Q_INVOKABLE QStringList duplicate(const QStringList &paths);
    Q_INVOKABLE void copyToClipboard(const QStringList &paths);
    Q_INVOKABLE void showInFiles(const QString &path);
    Q_INVOKABLE void openWith(const QString &path, const QString &desktopId);
    Q_INVOKABLE bool setDesktopPicture(const QString &path);

Q_SIGNALS:
    void foldersChanged();
    void scanningChanged();
    void changed();
    // Favourites, edits or captions of these changed; the list is the same.
    void itemsUpdated(const QStringList &paths);
    void albumsChanged();
    void startScan(const QStringList &folders, const QHash<QString, QPair<qint64, qint64>> &known, const QStringList &skip);
    void failed(const QString &title, const QString &message);

private:
    void openDatabase();
    void load();
    void addFound(const QVector<Media> &items, int seen);
    void scanFinished(const QSet<QString> &present, const QStringList &directories);
    void sortItems();
    void reindex();
    void bump();
    void writeState(const Media &m);
    Media *find(const QString &path);
    QString deletedFolder() const;
    void purgeOld();
    QString exportOne(const Media &m, const QString &folder, bool unmodified);

    QSqlDatabase m_db;
    QVector<Media> m_items;
    QHash<QString, int> m_index;
    QVector<Media> m_deleted;
    struct Album {
        int id = 0;
        QString name;
        qint64 created = 0;
        QStringList paths;
    };
    QVector<Album> m_albums;
    QHash<QString, qint64> m_imports;
    QThread m_thread;
    Scanner *m_scanner = nullptr;
    QFileSystemWatcher m_watcher;
    QTimer m_rescanSoon;
    bool m_scanning = false;
    bool m_scanAgain = false;
    int m_scanned = 0;
    int m_revision = 0;
};
