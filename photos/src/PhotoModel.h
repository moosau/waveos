#pragma once

#include "Library.h"

#include <QAbstractListModel>
#include <QPointer>
#include <QSet>
#include <QtQml/qqmlregistration.h>

// The photos and videos a view shows, oldest first, as Photos lays out a collection: the
// whole library, a pinned collection or media type, an album, Imports, or Recently Deleted;
// narrowed by the toolbar's filter and the search field; and which of them are selected.
class PhotoModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(Library *library READ library WRITE setLibrary NOTIFY libraryChanged)
    // "library", "favourites", "videos", "screenshots", "screenRecordings", "animated",
    // "raw", "panoramas", "imports", "deleted", or "album:<id>".
    Q_PROPERTY(QString collection READ collection WRITE setCollection NOTIFY collectionChanged)
    // The toolbar's filter: "all", "favourites", "edited", "photos", "videos".
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY searchChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(int selectionCount READ selectionCount NOTIFY selectionChanged)
    Q_PROPERTY(int currentRow READ currentRow WRITE setCurrentRow NOTIFY selectionChanged)
    Q_PROPERTY(QString rangeText READ rangeText NOTIFY countChanged)

public:
    enum Role {
        PathRole = Qt::UserRole + 1,
        FileUrlRole,
        ThumbRole,
        TakenRole,
        AspectRole,
        FavouriteRole,
        VideoRole,
        DurationRole,
        EditedRole,
        SelectedRole,
        NameRole,
        KindsRole,
    };

    explicit PhotoModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    Library *library() const { return m_library; }
    void setLibrary(Library *library);
    QString collection() const { return m_collection; }
    void setCollection(const QString &collection);
    QString filter() const { return m_filter; }
    void setFilter(const QString &filter);
    QString search() const { return m_search; }
    void setSearch(const QString &search);
    int count() const { return m_rows.size(); }
    int selectionCount() const { return m_selected.size(); }
    int currentRow() const { return m_current; }
    void setCurrentRow(int row);
    QString rangeText() const;

    // Everything Info shows of one.
    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int rowOf(const QString &path) const;
    Q_INVOKABLE QString pathAt(int row) const;
    // The Years and Months views' cards: {title, subtitle, row, count, thumbs[]}.
    Q_INVOKABLE QVariantList groups(const QString &level) const;
    // From the first to the last day of these rows ("Apr 13, 2021 – May 20, 2025").
    Q_INVOKABLE QString rangeOf(int first, int last) const;

    // A click (none), ⌃-click (toggle) or ⇧-click (range).
    Q_INVOKABLE void select(int row, int modifiers);
    Q_INVOKABLE void selectAll();
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE void selectRows(int from, int to, bool add);
    // A drag across the grid: these rows, added to what was selected before it began.
    Q_INVOKABLE void setSelection(const QVariantList &rows, const QStringList &before);
    Q_INVOKABLE bool isSelected(int row) const;
    Q_INVOKABLE QStringList selectedPaths() const;
    // What the menus act on: the selection, or the photo shown.
    Q_INVOKABLE QStringList targetPaths(int shown) const;
    Q_INVOKABLE bool allFavourite(const QStringList &paths) const;

    static QString thumbUrl(const Media &m);
    static double aspect(const Media &m);

Q_SIGNALS:
    void libraryChanged();
    void collectionChanged();
    void filterChanged();
    void searchChanged();
    void countChanged();
    void selectionChanged();

private:
    void rebuild();
    void updated(const QStringList &paths);
    const Media &at(int row) const;
    bool matches(const Media &m) const;

    QPointer<Library> m_library;
    QString m_collection = QStringLiteral("library");
    QString m_filter = QStringLiteral("all");
    QString m_search;
    // Indexes into the library's items (or Recently Deleted's).
    QVector<int> m_rows;
    // Their paths, in order.
    QStringList m_paths;
    bool m_deletedRows = false;
    QSet<QString> m_selected;
    int m_anchor = -1;
    int m_current = -1;
};
