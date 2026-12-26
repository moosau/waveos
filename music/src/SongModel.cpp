#include "SongModel.h"

#include <QCollator>
#include <QDateTime>
#include <QUrl>

#include <algorithm>

SongModel::SongModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

QHash<int, QByteArray> SongModel::roleNames() const
{
    return {
        {PathRole, "path"}, {TitleRole, "title"}, {ArtistRole, "artist"}, {AlbumRole, "album"}, {AlbumKeyRole, "albumKey"},
        {GenreRole, "genre"}, {YearRole, "year"}, {TrackRole, "track"}, {DurationRole, "duration"},
        {DurationTextRole, "durationText"}, {ArtRole, "art"}, {PlaysRole, "plays"}, {AddedRole, "added"},
        {FavouriteRole, "favourite"}, {SelectedRole, "selected"}, {PositionRole, "position"},
    };
}

int SongModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

const Song *SongModel::at(int row) const
{
    if (!m_library || row < 0 || row >= m_rows.size()) {
        return nullptr;
    }
    return m_library->find(m_rows[row].path);
}

QVariant SongModel::data(const QModelIndex &index, int role) const
{
    const Song *s = at(index.row());
    if (!s) {
        return {};
    }
    switch (role) {
    case PathRole:
        return s->path;
    case TitleRole:
        return s->title;
    case ArtistRole:
        return s->artist.isEmpty() ? QStringLiteral("Unknown Artist") : s->artist;
    case AlbumRole:
        return s->album;
    case AlbumKeyRole:
        return s->albumKey();
    case GenreRole:
        return s->genre;
    case YearRole:
        return s->year;
    case TrackRole:
        return s->track;
    case DurationRole:
        return double(s->duration);
    case DurationTextRole:
        return Library::durationText(s->duration);
    case ArtRole:
        return s->art.isEmpty() ? QString() : QUrl::fromLocalFile(s->art).toString();
    case PlaysRole:
        return s->plays;
    case AddedRole:
        return double(s->added);
    case FavouriteRole:
        return s->favourite;
    case SelectedRole:
        return m_selected.contains(index.row());
    case PositionRole:
        return m_rows[index.row()].position;
    }
    return {};
}

void SongModel::setLibrary(Library *library)
{
    if (m_library == library) {
        return;
    }
    if (m_library) {
        disconnect(m_library, nullptr, this, nullptr);
    }
    m_library = library;
    if (m_library) {
        connect(m_library, &Library::changed, this, &SongModel::rebuild);
        connect(m_library, &Library::songsUpdated, this, &SongModel::updated);
    }
    Q_EMIT libraryChanged();
    rebuild();
}

void SongModel::setSource(const QString &source)
{
    if (m_source == source) {
        return;
    }
    m_source = source;
    m_selected.clear();
    // A playlist shows its own order; Recently Added the newest first.
    if (source.startsWith(QLatin1String("playlist:"))) {
        m_sortKey.clear();
        m_ascending = true;
    } else if (source == QLatin1String("recent")) {
        m_sortKey = QStringLiteral("added");
        m_ascending = false;
    } else if (m_sortKey.isEmpty()) {
        m_sortKey = QStringLiteral("title");
    }
    Q_EMIT sourceChanged();
    Q_EMIT sortChanged();
    rebuild();
}

void SongModel::setSearch(const QString &search)
{
    if (m_search != search) {
        m_search = search;
        Q_EMIT searchChanged();
        rebuild();
    }
}

void SongModel::setSortKey(const QString &key)
{
    if (m_sortKey != key) {
        m_sortKey = key;
        Q_EMIT sortChanged();
        rebuild();
    }
}

void SongModel::setAscending(bool ascending)
{
    if (m_ascending != ascending) {
        m_ascending = ascending;
        Q_EMIT sortChanged();
        rebuild();
    }
}

void SongModel::sortBy(const QString &key)
{
    if (m_sortKey == key) {
        m_ascending = !m_ascending;
    } else {
        m_sortKey = key;
        m_ascending = key != QLatin1String("plays") && key != QLatin1String("added");
    }
    Q_EMIT sortChanged();
    rebuild();
}

void SongModel::rebuild()
{
    const QStringList before = selectedPaths();
    const QSet<QString> selectedBefore(before.cbegin(), before.cend());
    beginResetModel();
    m_rows.clear();
    m_selected.clear();
    if (m_library) {
        const QStringList words = m_search.trimmed().split(QLatin1Char(' '), Qt::SkipEmptyParts);
        const auto keep = [&words](const Song &s) {
            for (const QString &w : words) {
                if (!(s.title.contains(w, Qt::CaseInsensitive) || s.artist.contains(w, Qt::CaseInsensitive)
                      || s.album.contains(w, Qt::CaseInsensitive))) {
                    return false;
                }
            }
            return true;
        };
        if (m_source.startsWith(QLatin1String("playlist:"))) {
            const QStringList paths = m_library->playlistPaths(m_source.mid(9).toInt());
            for (int i = 0; i < paths.size(); ++i) {
                const Song *s = m_library->find(paths[i]);
                if (s && keep(*s)) {
                    m_rows.append({paths[i], i});
                }
            }
        } else {
            const QString genre = m_source.startsWith(QLatin1String("genre:")) ? m_source.mid(6) : QString();
            const QString artist = m_source.startsWith(QLatin1String("artist:")) ? m_source.mid(7) : QString();
            const bool favourites = m_source == QLatin1String("favourites");
            for (const Song &s : m_library->songs()) {
                if (!genre.isEmpty() && s.genre.compare(genre, Qt::CaseInsensitive) != 0
                    && !(genre == QLatin1String("Unknown Genre") && s.genre.isEmpty())) {
                    continue;
                }
                if (!artist.isEmpty() && s.artist.compare(artist, Qt::CaseInsensitive) != 0
                    && s.shownAlbumArtist().compare(artist, Qt::CaseInsensitive) != 0) {
                    continue;
                }
                if ((favourites && !s.favourite) || !keep(s)) {
                    continue;
                }
                m_rows.append({s.path, -1});
            }
            if (m_source == QLatin1String("recent")) {
                // The songs added in the last three months, as Recently Added keeps.
                const qint64 since = QDateTime::currentMSecsSinceEpoch() - 90LL * 24 * 3600 * 1000;
                m_rows.erase(std::remove_if(m_rows.begin(), m_rows.end(), [this, since](const Row &r) {
                                 const Song *s = m_library->find(r.path);
                                 return !s || s->added < since;
                             }),
                             m_rows.end());
            }
        }
        if (!m_sortKey.isEmpty()) {
            QCollator c;
            c.setCaseSensitivity(Qt::CaseInsensitive);
            c.setNumericMode(true);
            const QString key = m_sortKey;
            Library *lib = m_library;
            std::stable_sort(m_rows.begin(), m_rows.end(), [&](const Row &ra, const Row &rb) {
                const Song *a = lib->find(ra.path), *b = lib->find(rb.path);
                int r = 0;
                if (key == QLatin1String("artist")) {
                    r = c.compare(a->artist, b->artist);
                    if (r == 0) r = c.compare(a->album, b->album);
                    if (r == 0) r = a->disc * 1000 + a->track - (b->disc * 1000 + b->track);
                } else if (key == QLatin1String("album")) {
                    r = c.compare(a->album, b->album);
                    if (r == 0) r = a->disc * 1000 + a->track - (b->disc * 1000 + b->track);
                } else if (key == QLatin1String("duration")) {
                    r = a->duration < b->duration ? -1 : a->duration > b->duration;
                } else if (key == QLatin1String("genre")) {
                    r = c.compare(a->genre, b->genre);
                } else if (key == QLatin1String("year")) {
                    r = a->year - b->year;
                } else if (key == QLatin1String("plays")) {
                    r = a->plays - b->plays;
                } else if (key == QLatin1String("added")) {
                    r = a->added < b->added ? -1 : a->added > b->added;
                }
                if (r == 0) {
                    r = c.compare(a->title, b->title);
                }
                return m_ascending ? r < 0 : r > 0;
            });
        }
    }
    for (int i = 0; i < m_rows.size(); ++i) {
        if (selectedBefore.contains(m_rows[i].path)) {
            m_selected.insert(i);
        }
    }
    endResetModel();
    Q_EMIT countChanged();
    Q_EMIT selectionChanged();
}

void SongModel::updated(const QStringList &paths)
{
    const QSet<QString> set(paths.cbegin(), paths.cend());
    for (int row = 0; row < m_rows.size(); ++row) {
        if (set.contains(m_rows[row].path)) {
            Q_EMIT dataChanged(index(row), index(row));
        }
    }
}

QString SongModel::summary() const
{
    qint64 total = 0;
    for (int i = 0; i < m_rows.size(); ++i) {
        if (const Song *s = at(i)) {
            total += s->duration;
        }
    }
    return m_library ? m_library->summary(int(m_rows.size()), total) : QString();
}

QStringList SongModel::paths() const
{
    QStringList out;
    for (const Row &r : m_rows) {
        out.append(r.path);
    }
    return out;
}

QString SongModel::pathAt(int row) const
{
    return row >= 0 && row < m_rows.size() ? m_rows[row].path : QString();
}

QVariantMap SongModel::get(int row) const
{
    const Song *s = at(row);
    QVariantMap map = s ? Library::songMap(*s) : QVariantMap();
    if (s) {
        map.insert(QStringLiteral("position"), m_rows[row].position);
    }
    return map;
}

void SongModel::select(int row, int modifiers)
{
    if (row < 0 || row >= m_rows.size()) {
        return;
    }
    if ((modifiers & Qt::ShiftModifier) && m_anchor >= 0) {
        if (!(modifiers & Qt::ControlModifier)) {
            m_selected.clear();
        }
        for (int r = qMin(m_anchor, row); r <= qMax(m_anchor, row); ++r) {
            m_selected.insert(r);
        }
    } else if (modifiers & Qt::ControlModifier) {
        if (m_selected.contains(row)) {
            m_selected.remove(row);
        } else {
            m_selected.insert(row);
        }
        m_anchor = row;
    } else {
        m_selected = {row};
        m_anchor = row;
    }
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

void SongModel::selectAll()
{
    for (int r = 0; r < m_rows.size(); ++r) {
        m_selected.insert(r);
    }
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

void SongModel::clearSelection()
{
    m_selected.clear();
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

bool SongModel::isSelected(int row) const
{
    return m_selected.contains(row);
}

QStringList SongModel::selectedPaths() const
{
    QList<int> rows(m_selected.cbegin(), m_selected.cend());
    std::sort(rows.begin(), rows.end());
    QStringList out;
    for (int r : std::as_const(rows)) {
        if (r < m_rows.size()) {
            out.append(m_rows[r].path);
        }
    }
    return out;
}

QVariantList SongModel::selectedPositions() const
{
    QList<int> rows(m_selected.cbegin(), m_selected.cend());
    std::sort(rows.begin(), rows.end());
    QVariantList out;
    for (int r : std::as_const(rows)) {
        if (r < m_rows.size()) {
            out.append(m_rows[r].position);
        }
    }
    return out;
}
