#pragma once

#include <QObject>
#include <QSqlDatabase>
#include <QVariantList>
#include <QVariantMap>

// The notes, kept on the computer: an SQLite database in ~/.local/share/waveos/waveos-notes
// (notes.sqlite), a row for each folder and each note, and the pictures put in notes
// beside it (attachments/). A note is its text as rich text (HTML, as Qt's text documents
// write it: the paragraph styles, checklists ticked or not, lists, tables, pictures and
// links), with the plain text beside it for searching and for the list's previews.
//
// A deleted note goes to Recently Deleted, where it stays for 30 days and can be
// recovered; deleted there, or after 30 days, it is gone.
class Store : public QObject
{
    Q_OBJECT
    // [{id, name, count}]: the folders, Notes (the first, which cannot be removed) first.
    Q_PROPERTY(QVariantList folders READ folders NOTIFY changed)
    // [name]: the tags written in the notes (#tag), each once, alphabetically.
    Q_PROPERTY(QVariantList tags READ tags NOTIFY changed)
    Q_PROPERTY(int deletedCount READ deletedCount NOTIFY changed)
    Q_PROPERTY(int revision READ revision NOTIFY changed)

public:
    // The folder Recently Deleted is shown as.
    static constexpr int DeletedFolder = -1;
    // Every folder at once (search).
    static constexpr int AllFolders = -2;

    explicit Store(QObject *parent = nullptr);

    QVariantList folders() const;
    QVariantList tags() const;
    int deletedCount() const;
    int revision() const;

    // The notes of a folder (or Recently Deleted, or all of them), those matching `search`
    // (every word in the title or the text) and, when `tag` is a tag's name, those whose
    // text has it; "*" (which a tag cannot be) takes every note with a tag:
    // [{id, folder, title, preview, created, modified, pinned, deleted, image}], pinned
    // first, then the latest changed first.
    Q_INVOKABLE QVariantList notes(int folder, const QString &search = QString(), const QString &tag = QString()) const;
    // One note: {id, folder, html, title, created, modified, pinned, deleted}.
    Q_INVOKABLE QVariantMap note(int id) const;
    // Where each tag in a note's text begins, at its #, and how long it is, for drawing
    // its pill: [{start, length, name}].
    Q_INVOKABLE QVariantList tagRanges(const QString &plain) const;

    Q_INVOKABLE int createNote(int folder);
    // Keeps a note's text; its title is its first line. Gives whether anything changed.
    Q_INVOKABLE bool saveNote(int id, const QString &html, const QString &plain);
    Q_INVOKABLE void setPinned(int id, bool pinned);
    // To Recently Deleted; from there, for good.
    Q_INVOKABLE void deleteNote(int id);
    Q_INVOKABLE void recoverNote(int id);
    Q_INVOKABLE void moveNote(int id, int folder);
    Q_INVOKABLE void emptyRecentlyDeleted();
    Q_INVOKABLE int duplicateNote(int id);

    Q_INVOKABLE int createFolder(const QString &name);
    Q_INVOKABLE void renameFolder(int id, const QString &name);
    // Its notes go to Recently Deleted.
    Q_INVOKABLE void deleteFolder(int id);
    // A name for a new folder no other has: "New Folder", "New Folder 2"...
    Q_INVOKABLE QString freeFolderName() const;

    // Where pictures put in notes are kept, and a picture saved there (a file:// URL), from
    // the clipboard or a file dropped on a note.
    Q_INVOKABLE QString attachmentsFolder() const;
    Q_INVOKABLE QString saveClipboardImage();
    Q_INVOKABLE QString importFile(const QString &url);
    Q_INVOKABLE bool clipboardHasImage() const;

    // The note written to a PDF (its pages A4 or Letter, as the locale has them), or to a
    // plain text file; or its text to the clipboard.
    Q_INVOKABLE bool exportPdf(int id, const QString &url);
    Q_INVOKABLE bool exportText(int id, const QString &url);
    Q_INVOKABLE void copyText(int id);

    // When a note was last changed, as the list writes it: the time today, "Yesterday", the
    // day this week, else the date; and in full, as the editor's top says it.
    Q_INVOKABLE QString shortDate(qint64 ms) const;
    Q_INVOKABLE QString longDate(qint64 ms) const;
    // The heading of the list's group a note falls in: "Today", "Yesterday", "Previous 7
    // Days", "Previous 30 Days", the month this year, or the year.
    Q_INVOKABLE QString section(qint64 ms) const;
    // Days left before a deleted note goes for good.
    Q_INVOKABLE int daysLeft(qint64 deleted) const;

Q_SIGNALS:
    void changed();

private:
    void open();
    void purge();
    void touch();
    QString titleOf(const QString &plain) const;

    QSqlDatabase m_db;
    int m_revision = 0;
};
