#pragma once

#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantList>

// Search's files: those whose names match what is typed, from KDE's file index (Baloo,
// file names and, when Settings' "Search inside files" is on, their contents) or, where it
// is off, from plocate's; and with nothing typed, the files opened lately and those changed
// lately, as the design reference's Files shows them (Recents and Suggestions). Only the account's own
// files, never hidden ones.
class Files : public QObject
{
    Q_OBJECT
    // What to look for; set, and the results follow a moment later.
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    // Settings > Search's "Search inside files": search what files say as well as what
    // they are called, and have Baloo index their contents. Off, only names are searched
    // and Baloo goes back to names alone.
    Q_PROPERTY(bool searchContents READ searchContents WRITE setSearchContents NOTIFY searchContentsChanged)
    // Each: { name, path, folder (with ~), isDir, mime, kind (in words), icon (icon theme
    // name), preview (a picture of it, file:// or empty), modified (ms since 1970), opener
    // (the launcher entry of the app it opens in, or empty), and, for a file found by its
    // contents, snippet (a line of what it says around the words) }.
    Q_PROPERTY(QVariantList results READ results NOTIFY resultsChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // Opened lately, newest first; and changed lately in the usual folders.
    Q_PROPERTY(QVariantList recents READ recents NOTIFY recentsChanged)
    Q_PROPERTY(QVariantList suggestions READ suggestions NOTIFY recentsChanged)

public:
    explicit Files(QObject *parent = nullptr);

    QString query() const;
    void setQuery(const QString &query);
    bool searchContents() const;
    void setSearchContents(bool search);
    QVariantList results() const;
    bool busy() const;
    QVariantList recents() const;
    QVariantList suggestions() const;

    // Opens a file with its app, or a folder in Files.
    Q_INVOKABLE void open(const QString &path);
    // Shows it in Files, picked out.
    Q_INVOKABLE void reveal(const QString &path);
    // The recents and suggestions again (when Search opens).
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void queryChanged();
    void searchContentsChanged();
    void resultsChanged();
    void busyChanged();
    void recentsChanged();

private:
    void search();
    void finished();
    void setBalooContents(bool contents);
    QVariantMap describe(const QString &path) const;
    QVariantList rank(const QStringList &paths) const;
    QString snippetOf(const QString &path) const;

    QString m_query;
    QString m_searched;
    QVariantList m_results;
    QVariantList m_recents;
    QVariantList m_suggestions;
    QTimer m_wait;
    QProcess m_search;
    bool m_restart = false;
    bool m_searchContents = true;
};
