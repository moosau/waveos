#include "PhotoModel.h"
#include "Render.h"

#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QTimeZone>
#include <QUrl>

namespace
{
QDateTime when(qint64 taken)
{
    return QDateTime::fromMSecsSinceEpoch(taken, QTimeZone::UTC);
}

QString dayText(qint64 taken)
{
    return QLocale().toString(when(taken).date(), QStringLiteral("MMM d, yyyy"));
}

const Media empty;
}

PhotoModel::PhotoModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

QHash<int, QByteArray> PhotoModel::roleNames() const
{
    return {
        {PathRole, "path"}, {FileUrlRole, "fileUrl"}, {ThumbRole, "thumb"}, {TakenRole, "taken"},
        {AspectRole, "aspect"}, {FavouriteRole, "favourite"}, {VideoRole, "video"}, {DurationRole, "duration"},
        {EditedRole, "edited"}, {SelectedRole, "selected"}, {NameRole, "name"}, {KindsRole, "kinds"},
    };
}

int PhotoModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

const Media &PhotoModel::at(int row) const
{
    if (!m_library || row < 0 || row >= m_rows.size()) {
        return empty;
    }
    const auto &list = m_deletedRows ? m_library->deleted() : m_library->items();
    const int i = m_rows[row];
    return i >= 0 && i < list.size() ? list[i] : empty;
}

QString PhotoModel::thumbUrl(const Media &m)
{
    // The revision tells the image cache a picture has changed: its file or its edits.
    const QString rev = QString::number(m.mtime, 36) + QLatin1Char('-') + QString::number(qHash(m.edits), 36);
    return QStringLiteral("image://thumb/") + rev + QLatin1Char('/') + QString::fromLatin1(QUrl::toPercentEncoding(m.path));
}

double PhotoModel::aspect(const Media &m)
{
    double w = m.width > 0 ? m.width : 4, h = m.height > 0 ? m.height : 3;
    if (!m.edits.isEmpty()) {
        const QJsonObject edits = QJsonDocument::fromJson(m.edits.toUtf8()).object();
        if (edits.value(QStringLiteral("rotate")).toInt() % 180 != 0) {
            std::swap(w, h);
        }
        const QJsonArray crop = edits.value(QStringLiteral("crop")).toArray();
        if (crop.size() == 4) {
            w *= crop[2].toDouble();
            h *= crop[3].toDouble();
        }
    }
    return h > 0 ? w / h : 1;
}

QVariant PhotoModel::data(const QModelIndex &index, int role) const
{
    const Media &m = at(index.row());
    switch (role) {
    case PathRole:
        return m.path;
    case FileUrlRole:
        return QUrl::fromLocalFile(m.path);
    case ThumbRole:
        return thumbUrl(m);
    case TakenRole:
        return double(m.taken);
    case AspectRole:
        return aspect(m);
    case FavouriteRole:
        return m.favourite;
    case VideoRole:
        return (m.kinds & Library::Video) != 0;
    case DurationRole:
        return double(m.duration);
    case EditedRole:
        return !m.edits.isEmpty();
    case SelectedRole:
        return m_selected.contains(m.path);
    case NameRole:
        return QFileInfo(m.original.isEmpty() ? m.path : m.original).fileName();
    case KindsRole:
        return m.kinds;
    }
    return {};
}

void PhotoModel::setLibrary(Library *library)
{
    if (m_library == library) {
        return;
    }
    if (m_library) {
        disconnect(m_library, nullptr, this, nullptr);
    }
    m_library = library;
    if (m_library) {
        connect(m_library, &Library::changed, this, &PhotoModel::rebuild);
        connect(m_library, &Library::itemsUpdated, this, &PhotoModel::updated);
    }
    Q_EMIT libraryChanged();
    rebuild();
}

void PhotoModel::setCollection(const QString &collection)
{
    if (m_collection == collection) {
        return;
    }
    m_collection = collection;
    m_selected.clear();
    m_anchor = -1;
    m_current = -1;
    Q_EMIT collectionChanged();
    rebuild();
    Q_EMIT selectionChanged();
}

void PhotoModel::setFilter(const QString &filter)
{
    if (m_filter != filter) {
        m_filter = filter;
        Q_EMIT filterChanged();
        rebuild();
    }
}

void PhotoModel::setSearch(const QString &search)
{
    if (m_search != search) {
        m_search = search;
        Q_EMIT searchChanged();
        rebuild();
    }
}

bool PhotoModel::matches(const Media &m) const
{
    if (m_filter == QLatin1String("favourites") && !m.favourite) {
        return false;
    }
    if (m_filter == QLatin1String("edited") && m.edits.isEmpty()) {
        return false;
    }
    if (m_filter == QLatin1String("photos") && (m.kinds & Library::Video)) {
        return false;
    }
    if (m_filter == QLatin1String("videos") && !(m.kinds & Library::Video)) {
        return false;
    }
    const QString needle = m_search.trimmed();
    if (needle.isEmpty()) {
        return true;
    }
    // Search finds a word in the name, the caption, the camera, or the month and year.
    const QDate date = when(m.taken).date();
    const QString hay = QFileInfo(m.original.isEmpty() ? m.path : m.original).fileName() + QLatin1Char(' ') + m.caption + QLatin1Char(' ')
        + m.make + QLatin1Char(' ') + m.model + QLatin1Char(' ') + QLocale().toString(date, QStringLiteral("MMMM yyyy d"))
        + ((m.kinds & Library::Video) ? QStringLiteral(" video") : QString())
        + ((m.kinds & Library::Screenshot) ? QStringLiteral(" screenshot") : QString());
    const QStringList words = needle.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    for (const QString &word : words) {
        if (!hay.contains(word, Qt::CaseInsensitive)) {
            return false;
        }
    }
    return true;
}

void PhotoModel::rebuild()
{
    const QVector<int> before = m_rows;
    const bool wasDeleted = m_deletedRows;
    m_rows.clear();
    m_deletedRows = m_collection == QLatin1String("deleted");
    if (m_library) {
        if (m_deletedRows) {
            const auto &list = m_library->deleted();
            for (int i = 0; i < list.size(); ++i) {
                if (matches(list[i])) {
                    m_rows.append(i);
                }
            }
        } else {
            const auto &list = m_library->items();
            int kind = 0;
            if (m_collection == QLatin1String("videos")) {
                kind = Library::Video;
            } else if (m_collection == QLatin1String("screenshots")) {
                kind = Library::Screenshot;
            } else if (m_collection == QLatin1String("screenRecordings")) {
                kind = Library::ScreenRecording;
            } else if (m_collection == QLatin1String("animated")) {
                kind = Library::Animated;
            } else if (m_collection == QLatin1String("raw")) {
                kind = Library::Raw;
            } else if (m_collection == QLatin1String("panoramas")) {
                kind = Library::Panorama;
            }
            QSet<QString> album;
            const bool isAlbum = m_collection.startsWith(QLatin1String("album:"));
            if (isAlbum) {
                const QStringList paths = m_library->albumPaths(m_collection.mid(6).toInt());
                album = QSet<QString>(paths.cbegin(), paths.cend());
            }
            const bool favourites = m_collection == QLatin1String("favourites");
            const bool imports = m_collection == QLatin1String("imports");
            const auto importList = imports ? m_library->imports() : QHash<QString, qint64>();
            for (int i = 0; i < list.size(); ++i) {
                const Media &m = list[i];
                if ((kind && !(m.kinds & kind)) || (favourites && !m.favourite) || (isAlbum && !album.contains(m.path))
                    || (imports && !importList.contains(m.path))) {
                    continue;
                }
                if (matches(m)) {
                    m_rows.append(i);
                }
            }
        }
    }
    // The same photos in the same order (a favourite, an edit): only what they show changes,
    // and the grid stays where it was.
    QStringList paths;
    paths.reserve(m_rows.size());
    for (int row = 0; row < m_rows.size(); ++row) {
        paths.append(at(row).path);
    }
    if (wasDeleted == m_deletedRows && paths == m_paths) {
        if (!m_rows.isEmpty()) {
            Q_EMIT dataChanged(index(0), index(m_rows.size() - 1));
        }
        return;
    }
    const QVector<int> next = m_rows;
    m_rows = before;
    m_deletedRows = wasDeleted;
    beginResetModel();
    m_rows = next;
    m_paths = paths;
    m_deletedRows = m_collection == QLatin1String("deleted");
    // What was selected stays so, if it is still there.
    QSet<QString> still;
    for (int row = 0; row < m_rows.size(); ++row) {
        if (m_selected.contains(at(row).path)) {
            still.insert(at(row).path);
        }
    }
    m_selected = still;
    if (m_current >= m_rows.size()) {
        m_current = m_rows.size() - 1;
    }
    endResetModel();
    Q_EMIT countChanged();
    Q_EMIT selectionChanged();
}

void PhotoModel::updated(const QStringList &paths)
{
    const QSet<QString> set(paths.cbegin(), paths.cend());
    for (int row = 0; row < m_rows.size(); ++row) {
        if (set.contains(at(row).path)) {
            const QModelIndex i = index(row);
            Q_EMIT dataChanged(i, i);
        }
    }
}

void PhotoModel::setCurrentRow(int row)
{
    if (m_current != row) {
        m_current = row;
        Q_EMIT selectionChanged();
    }
}

QString PhotoModel::rangeOf(int first, int last) const
{
    if (m_rows.isEmpty()) {
        return {};
    }
    first = qBound(0, first, int(m_rows.size()) - 1);
    last = qBound(0, last, int(m_rows.size()) - 1);
    const QString a = dayText(at(first).taken), b = dayText(at(last).taken);
    return a == b ? a : a + QStringLiteral("–") + b;
}

QString PhotoModel::rangeText() const
{
    return rangeOf(0, m_rows.size() - 1);
}

QVariantMap PhotoModel::get(int row) const
{
    if (row < 0 || row >= m_rows.size()) {
        return {};
    }
    const Media &m = at(row);
    const QDateTime t = when(m.taken);
    QLocale locale;
    QVariantMap info{
        {QStringLiteral("path"), m.path},
        {QStringLiteral("fileUrl"), QUrl::fromLocalFile(m.path)},
        {QStringLiteral("thumb"), thumbUrl(m)},
        {QStringLiteral("name"), QFileInfo(m.original.isEmpty() ? m.path : m.original).fileName()},
        {QStringLiteral("original"), m.original},
        {QStringLiteral("dayText"), locale.toString(t.date(), QStringLiteral("dddd, MMMM d, yyyy"))},
        {QStringLiteral("shortDay"), locale.toString(t.date(), QStringLiteral("MMMM d, yyyy"))},
        {QStringLiteral("timeText"), locale.toString(t.time(), QLocale::ShortFormat)},
        {QStringLiteral("width"), m.width},
        {QStringLiteral("height"), m.height},
        {QStringLiteral("aspect"), aspect(m)},
        {QStringLiteral("size"), double(m.size)},
        {QStringLiteral("sizeText"), locale.formattedDataSize(m.size, 1, QLocale::DataSizeTraditionalFormat)},
        {QStringLiteral("video"), (m.kinds & Library::Video) != 0},
        {QStringLiteral("kinds"), m.kinds},
        {QStringLiteral("duration"), double(m.duration)},
        {QStringLiteral("favourite"), m.favourite},
        {QStringLiteral("edited"), !m.edits.isEmpty()},
        {QStringLiteral("edits"), m.edits},
        {QStringLiteral("caption"), m.caption},
        {QStringLiteral("camera"), (m.model.startsWith(m.make, Qt::CaseInsensitive) || m.make.isEmpty()) ? m.model : m.make + QLatin1Char(' ') + m.model},
        {QStringLiteral("lens"), m.lens},
        {QStringLiteral("iso"), m.iso},
        {QStringLiteral("focal"), m.focalLength},
        {QStringLiteral("fNumber"), m.fNumber},
        {QStringLiteral("exposure"), m.exposure},
        {QStringLiteral("hasLocation"), m.hasLocation},
        {QStringLiteral("latitude"), m.latitude},
        {QStringLiteral("longitude"), m.longitude},
        {QStringLiteral("deletedAt"), double(m.deletedAt)},
        {QStringLiteral("daysLeft"), m.deletedAt > 0 ? qMax<qint64>(0, 30 - (QDateTime::currentMSecsSinceEpoch() - m.deletedAt) / (24LL * 3600 * 1000)) : 0},
    };
    QStringList format;
    const QString suffix = QFileInfo(m.path).suffix().toUpper();
    format.append(suffix == QLatin1String("JPG") ? QStringLiteral("JPEG") : suffix);
    info.insert(QStringLiteral("format"), format.join(QString()));
    return info;
}

int PhotoModel::rowOf(const QString &path) const
{
    for (int row = 0; row < m_rows.size(); ++row) {
        if (at(row).path == path) {
            return row;
        }
    }
    return -1;
}

QString PhotoModel::pathAt(int row) const
{
    // From the list kept, which is right even while the library has changed under it.
    return m_paths.value(row);
}

QVariantList PhotoModel::groups(const QString &level) const
{
    const bool years = level == QLatin1String("years");
    QVariantList list;
    QLocale locale;
    int start = 0;
    const auto keyOf = [years](qint64 taken) {
        const QDate d = when(taken).date();
        return years ? d.year() : d.year() * 100 + d.month();
    };
    while (start < m_rows.size()) {
        const int key = keyOf(at(start).taken);
        int end = start;
        while (end + 1 < m_rows.size() && keyOf(at(end + 1).taken) == key) {
            ++end;
        }
        const int count = end - start + 1;
        // The key photos: favourites first, then spread through the time.
        QVariantList thumbs;
        QVariantList aspects;
        QVector<int> picks;
        for (int r = start; r <= end && picks.size() < 1; ++r) {
            if (at(r).favourite && !(at(r).kinds & Library::Video)) {
                picks.append(r);
            }
        }
        const int wanted = qMin(count, 4);
        for (int k = 0; k < wanted && picks.size() < wanted; ++k) {
            const int r = start + count * (2 * k + 1) / (2 * wanted);
            if (!picks.contains(r)) {
                picks.append(r);
            }
        }
        for (int s = start; s <= end && picks.size() < wanted; ++s) {
            if (!picks.contains(s)) {
                picks.append(s);
            }
        }
        for (int r : std::as_const(picks)) {
            thumbs.append(thumbUrl(at(r)));
            aspects.append(aspect(at(r)));
        }
        const QDate d = when(at(start).taken).date();
        int photos = 0, videos = 0;
        for (int r = start; r <= end; ++r) {
            (at(r).kinds & Library::Video) ? ++videos : ++photos;
        }
        QStringList parts;
        if (photos) {
            parts.append(photos == 1 ? QStringLiteral("1 Photo") : QStringLiteral("%1 Photos").arg(locale.toString(photos)));
        }
        if (videos) {
            parts.append(videos == 1 ? QStringLiteral("1 Video") : QStringLiteral("%1 Videos").arg(locale.toString(videos)));
        }
        list.append(QVariantMap{
            {QStringLiteral("title"), years ? QString::number(d.year()) : locale.toString(d, QStringLiteral("MMMM yyyy"))},
            {QStringLiteral("subtitle"), parts.join(QStringLiteral(", "))},
            {QStringLiteral("year"), d.year()},
            {QStringLiteral("row"), start},
            {QStringLiteral("count"), count},
            {QStringLiteral("thumbs"), thumbs},
            {QStringLiteral("aspects"), aspects},
        });
        start = end + 1;
    }
    return list;
}

void PhotoModel::select(int row, int modifiers)
{
    if (row < 0 || row >= m_rows.size()) {
        return;
    }
    const QString path = at(row).path;
    if (modifiers & Qt::ShiftModifier && m_anchor >= 0) {
        if (!(modifiers & Qt::ControlModifier)) {
            m_selected.clear();
        }
        const int from = qMin(m_anchor, row), to = qMax(m_anchor, row);
        for (int r = from; r <= to; ++r) {
            m_selected.insert(at(r).path);
        }
    } else if (modifiers & (Qt::ControlModifier | Qt::MetaModifier)) {
        if (m_selected.contains(path)) {
            m_selected.remove(path);
        } else {
            m_selected.insert(path);
        }
        m_anchor = row;
    } else {
        m_selected = {path};
        m_anchor = row;
    }
    m_current = row;
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

void PhotoModel::selectRows(int from, int to, bool add)
{
    if (!add) {
        m_selected.clear();
    }
    from = qBound(0, from, int(m_rows.size()) - 1);
    to = qBound(0, to, int(m_rows.size()) - 1);
    for (int r = qMin(from, to); r <= qMax(from, to) && r >= 0; ++r) {
        m_selected.insert(at(r).path);
    }
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

void PhotoModel::setSelection(const QVariantList &rows, const QStringList &before)
{
    QSet<QString> next(before.cbegin(), before.cend());
    for (const QVariant &row : rows) {
        const int r = row.toInt();
        if (r >= 0 && r < m_rows.size()) {
            next.insert(at(r).path);
        }
    }
    if (next == m_selected) {
        return;
    }
    m_selected = next;
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

void PhotoModel::selectAll()
{
    for (int r = 0; r < m_rows.size(); ++r) {
        m_selected.insert(at(r).path);
    }
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

void PhotoModel::clearSelection()
{
    if (m_selected.isEmpty()) {
        return;
    }
    m_selected.clear();
    Q_EMIT dataChanged(index(0), index(m_rows.size() - 1), {SelectedRole});
    Q_EMIT selectionChanged();
}

bool PhotoModel::isSelected(int row) const
{
    return m_selected.contains(at(row).path);
}

QStringList PhotoModel::selectedPaths() const
{
    // In the order they are shown.
    QStringList paths;
    for (int r = 0; r < m_rows.size(); ++r) {
        if (m_selected.contains(at(r).path)) {
            paths.append(at(r).path);
        }
    }
    return paths;
}

QStringList PhotoModel::targetPaths(int shown) const
{
    if (shown >= 0 && shown < m_rows.size()) {
        return {at(shown).path};
    }
    return selectedPaths();
}

bool PhotoModel::allFavourite(const QStringList &paths) const
{
    if (!m_library || paths.isEmpty()) {
        return false;
    }
    for (const QString &path : paths) {
        const int i = m_library->indexOf(path);
        if (i < 0 || !m_library->items()[i].favourite) {
            return false;
        }
    }
    return true;
}
