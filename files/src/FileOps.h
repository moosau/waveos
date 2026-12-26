#pragma once

#include <QObject>
#include <QSize>
#include <QPointer>
#include <QQuickItem>
#include <QStringList>
#include <QUrl>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class KJob;

// Everything Files does to files, each a KIO job (so it works the same in the trash,
// on a network share or a disk), with what it did recorded for Undo: making folders,
// renaming, the trash, copying and moving (the clipboard and dragging), opening files and
// opening them with another app, and what Get Info shows that a listing does not.
class FileOps : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // The clipboard holds files that can be pasted.
    Q_PROPERTY(bool canPaste READ canPaste NOTIFY canPasteChanged)
    // How many files the clipboard holds.
    Q_PROPERTY(int clipboardCount READ clipboardCount NOTIFY canPasteChanged)
    Q_PROPERTY(bool trashEmpty READ trashEmpty NOTIFY trashEmptyChanged)
    Q_PROPERTY(bool undoAvailable READ undoAvailable NOTIFY undoChanged)
    Q_PROPERTY(QString undoText READ undoText NOTIFY undoChanged)
    Q_PROPERTY(QString homeUrl READ homeUrl CONSTANT)
    Q_PROPERTY(QString userName READ userName CONSTANT)
    // A copy, move or deletion is going on.
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString busyText READ busyText NOTIFY busyChanged)
    Q_PROPERTY(qreal progress READ progress NOTIFY busyChanged)

public:
    explicit FileOps(QObject *parent = nullptr);

    // How many copies, moves and deletions are going on, in every window: Files stays
    // until they are done, even with its windows closed.
    static int runningJobs();

    bool canPaste() const;
    int clipboardCount() const;
    bool trashEmpty() const;
    bool undoAvailable() const;
    QString undoText() const;
    QString homeUrl() const;
    QString userName() const;
    bool busy() const;
    QString busyText() const;
    qreal progress() const;

    // Opens files with the app each kind of file opens with (an app's entry: the app).
    Q_INVOKABLE void open(const QStringList &urls);
    // Opens them with the app of this launcher entry (its storage id).
    Q_INVOKABLE void openWith(const QStringList &urls, const QString &appId);
    // The apps that can open this kind of file, the default first:
    // [{id, name, icon, isDefault}].
    Q_INVOKABLE QVariantList appsFor(const QString &mimeType) const;
    // Makes this app what opens every file of the kind.
    Q_INVOKABLE void setDefaultApp(const QString &mimeType, const QString &appId);
    // Shows the system's "Open With" chooser (any program).
    Q_INVOKABLE void chooseApp(const QStringList &urls);

    // "untitled folder" in `dir` (or "untitled folder 2"...); folderCreated() says when.
    Q_INVOKABLE void newFolder(const QString &dir);
    Q_INVOKABLE void rename(const QString &url, const QString &newName);
    Q_INVOKABLE void trash(const QStringList &urls);
    Q_INVOKABLE void deleteNow(const QStringList &urls);
    Q_INVOKABLE void emptyTrash();
    Q_INVOKABLE void restore(const QStringList &urls);
    Q_INVOKABLE void duplicate(const QStringList &urls);
    // A symbolic link to each, beside it: "name alias".
    Q_INVOKABLE void makeAlias(const QStringList &urls);
    Q_INVOKABLE void copyToClipboard(const QStringList &urls, bool cut);
    Q_INVOKABLE void paste(const QString &dir);
    // The files' paths, as text (Copy as Pathname).
    Q_INVOKABLE void copyPaths(const QStringList &urls);
    // Files dropped on `dir`: moved if they are on its disk, copied if not, unless asked
    // (`action`: 0 the default, 1 copy, 2 move, 3 link).
    Q_INVOKABLE void drop(const QStringList &urls, const QString &dir, int action = 0);
    Q_INVOKABLE void undo();
    // Starts dragging the files from `source` (the item pressed), with `iconName`'s picture.
    // Gives what was done with them: 0 nothing, 1 copied, 2 moved, 3 linked.
    Q_INVOKABLE int startDrag(QQuickItem *source, const QStringList &urls, const QString &iconName, int count);

    // Measures a folder (its size and how many items) for Get Info; sizeMeasured() says.
    Q_INVOKABLE void measure(const QString &url);
    // The files tags of a file (the xdg.tags extended attribute, which Baloo reads).
    Q_INVOKABLE QStringList tags(const QString &url) const;
    Q_INVOKABLE void setTag(const QStringList &urls, const QString &tag, bool on);

    // A name cut to fit two lines of `width` at `pixelSize`, the middle left out of the
    // second line ("InitiateSingleEntry / Paymen...26-2.pdf"), as Files writes names
    // under icons.
    Q_INVOKABLE QString twoLineName(const QString &name, qreal pixelSize, qreal width, int lines = 2) const;
    // Whether `url` is somewhere inside `folder` (or is it).
    // "1.5 MB", as Files writes sizes.
    Q_INVOKABLE QString formatSize(qint64 bytes) const;
    Q_INVOKABLE bool isInside(const QString &url, const QString &folder) const;
    Q_INVOKABLE QString parentUrl(const QString &url) const;
    Q_INVOKABLE QString fileName(const QString &url) const;
    Q_INVOKABLE QString displayPath(const QString &url) const;
    // What the user typed in Go to Folder, as a URL (~ is the home folder).
    Q_INVOKABLE QString resolve(const QString &typed, const QString &relativeTo) const;
    Q_INVOKABLE bool exists(const QString &url) const;
    // The start of a text file, for Quick Look to show: at most maxBytes of it, as text;
    // empty for a file that is not on this computer or cannot be read.
    Q_INVOKABLE QString readText(const QString &url, int maxBytes = 262144) const;
    // A picture's size in pixels, from its header (as it is to be shown, turned upright),
    // without reading the picture; an invalid size for what is not a picture.
    Q_INVOKABLE QSize imageSize(const QString &url) const;
    // The folders from the top down to `url`: [{url, name, icon}] (for the path bar and
    // the column view).
    Q_INVOKABLE QVariantList pathTo(const QString &url) const;
    // The name of a well-known folder's symbol (Desktop, Documents...), or "folder".
    Q_INVOKABLE QString standardUrl(const QString &which) const;
    Q_INVOKABLE void openTerminal(const QString &dir);

Q_SIGNALS:
    void canPasteChanged();
    void trashEmptyChanged();
    void undoChanged();
    void busyChanged();
    void folderCreated(const QString &url);
    void renamed(const QString &from, const QString &to);
    // Files were put in `dir` (pasted, dropped, duplicated): select them.
    void itemsArrived(const QString &dir, const QStringList &urls);
    void failed(const QString &message);
    void sizeMeasured(const QString &url, qint64 size, qint64 files, qint64 folders);

private:
    void watch(KJob *job, const QString &text);
    void updateClipboard();
    void updateTrash();
    void collectArrivals(KJob *job, const QUrl &dir);

    bool m_canPaste = false;
    int m_clipboardCount = 0;
    bool m_trashEmpty = true;
    QList<QPointer<KJob>> m_jobs;
    QString m_busyText;
    qreal m_progress = 0;
};
