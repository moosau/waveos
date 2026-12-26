#pragma once

#include "Library.h"

#include <QAbstractListModel>
#include <QPointer>
#include <QSet>
#include <QtQml/qqmlregistration.h>

// The songs a list shows: all of them (Songs), the newest (Recently Added), a playlist's in
// its order; sorted by the column whose header was clicked, narrowed by a search, and which
// of them are selected.
class SongModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(Library *library READ library WRITE setLibrary NOTIFY libraryChanged)
    // "all", "recent", "favourites", "playlist:<id>", "genre:<name>", "artist:<name>".
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY searchChanged)
    // "title", "artist", "album", "duration", "genre", "year", "plays", "added", or "" for the
    // source's own order (a playlist's).
    Q_PROPERTY(QString sortKey READ sortKey WRITE setSortKey NOTIFY sortChanged)
    Q_PROPERTY(bool ascending READ ascending WRITE setAscending NOTIFY sortChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(QString summary READ summary NOTIFY countChanged)
    Q_PROPERTY(int selectionCount READ selectionCount NOTIFY selectionChanged)

public:
    enum Role {
        PathRole = Qt::UserRole + 1,
        TitleRole,
        ArtistRole,
        AlbumRole,
        AlbumKeyRole,
        GenreRole,
        YearRole,
        TrackRole,
        DurationRole,
        DurationTextRole,
        ArtRole,
        PlaysRole,
        AddedRole,
        FavouriteRole,
        SelectedRole,
        PositionRole,
    };

    explicit SongModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    Library *library() const { return m_library; }
    void setLibrary(Library *library);
    QString source() const { return m_source; }
    void setSource(const QString &source);
    QString search() const { return m_search; }
    void setSearch(const QString &search);
    QString sortKey() const { return m_sortKey; }
    void setSortKey(const QString &key);
    bool ascending() const { return m_ascending; }
    void setAscending(bool ascending);
    int count() const { return m_rows.size(); }
    QString summary() const;
    int selectionCount() const { return m_selected.size(); }

    Q_INVOKABLE QStringList paths() const;
    Q_INVOKABLE QString pathAt(int row) const;
    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE void sortBy(const QString &key);
    Q_INVOKABLE void select(int row, int modifiers);
    Q_INVOKABLE void selectAll();
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE bool isSelected(int row) const;
    Q_INVOKABLE QStringList selectedPaths() const;
    // A playlist's positions of the rows selected.
    Q_INVOKABLE QVariantList selectedPositions() const;

Q_SIGNALS:
    void libraryChanged();
    void sourceChanged();
    void searchChanged();
    void sortChanged();
    void countChanged();
    void selectionChanged();

private:
    void rebuild();
    void updated(const QStringList &paths);
    const Song *at(int row) const;

    QPointer<Library> m_library;
    QString m_source = QStringLiteral("all");
    QString m_search;
    QString m_sortKey = QStringLiteral("title");
    bool m_ascending = true;
    // Each row: the song's path and, in a playlist, its position there.
    struct Row {
        QString path;
        int position = -1;
    };
    QVector<Row> m_rows;
    QSet<int> m_selected; // rows
    int m_anchor = -1;
};
