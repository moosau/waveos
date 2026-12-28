#include "Files.h"

#include <KApplicationTrader>
#include <KConfigGroup>
#include <KSharedConfig>

#include <QCryptographicHash>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QStandardPaths>
#include <QUrl>
#include <QXmlStreamReader>

#include <algorithm>

namespace
{
// How many are shown, at most, and how many recents and suggestions.
constexpr int mostResults = 60;
constexpr int mostRecents = 15;
constexpr int mostSuggestions = 10;
// The wait after a key before searching, so that typing a word asks once.
constexpr int typingPause = 120;

// What looks for files by the words it is given (find-files.cpp).
const QString findFiles = QStringLiteral("/usr/libexec/waveos-find-files");

QString home()
{
    return QDir::homePath();
}

// Whether Baloo has been told to index names only, as ~/.config/baloofilerc says (the
// setting balooctl6 writes as "only basic indexing"). Baloo's own file, read as Baloo
// reads it: [General] is a group here, where QSettings would take its keys for the root's.
bool basicIndexingOnly()
{
    const KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("baloofilerc"), KConfig::SimpleConfig);
    // balooctl6 changes the file, not this shell: read it as it is now, not as it was when
    // this process first looked.
    config->reparseConfiguration();
    return config->group(QStringLiteral("General")).readEntry(QStringLiteral("only basic indexing"), false);
}

// Whether a file is one whose words can be read as text to show why it matched. Pictures,
// music and the like have none; office documents and PDFs are left out, as reading them
// without their own programs is not cheap.
bool textLike(const QMimeType &mime)
{
    const QString name = mime.name();
    return name.startsWith(QStringLiteral("text/")) || mime.inherits(QStringLiteral("text/plain"))
        || mime.inherits(QStringLiteral("application/json")) || mime.inherits(QStringLiteral("application/xml"))
        || name == QStringLiteral("application/javascript") || name == QStringLiteral("application/x-shellscript")
        || name == QStringLiteral("application/x-desktop") || name == QStringLiteral("application/x-makefile");
}

// Whether every word of `wanted` is in `name`, as Baloo matches names word by word.
bool nameHasWords(const QString &name, const QString &wanted)
{
    const QStringList words = wanted.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    for (const QString &word : words) {
        if (!name.contains(word)) {
            return false;
        }
    }
    return !words.isEmpty();
}

bool hiddenOrOutside(const QString &path)
{
    if (!path.startsWith(home() + QLatin1Char('/'))) {
        return true;
    }
    return path.mid(home().size()).contains(QStringLiteral("/."));
}

// A picture of the file where there is one to hand: the file itself for a picture, or the
// thumbnail another app already made (the freedesktop thumbnail cache).
QString previewOf(const QString &path, const QMimeType &mime)
{
    if (mime.name().startsWith(QStringLiteral("image/")) && QFileInfo(path).size() < 40 * 1024 * 1024) {
        return QUrl::fromLocalFile(path).toString();
    }
    const QByteArray uri = QUrl::fromLocalFile(path).toEncoded();
    const QString name = QString::fromLatin1(QCryptographicHash::hash(uri, QCryptographicHash::Md5).toHex()) + QStringLiteral(".png");
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/thumbnails/");
    for (const char *size : {"x-large/", "large/", "normal/"}) {
        const QString thumb = cache + QLatin1String(size) + name;
        if (QFileInfo::exists(thumb)) {
            return QUrl::fromLocalFile(thumb).toString();
        }
    }
    return QString();
}
}

Files::Files(QObject *parent)
    : QObject(parent)
{
    // As the file index is now, so that a shell starting with the setting as it was does
    // not ask Baloo to change anything.
    m_searchContents = !basicIndexingOnly();
    m_wait.setSingleShot(true);
    m_wait.setInterval(typingPause);
    connect(&m_wait, &QTimer::timeout, this, &Files::search);
    connect(&m_search, &QProcess::finished, this, &Files::finished);
    refresh();
}

QString Files::query() const
{
    return m_query;
}

bool Files::searchContents() const
{
    return m_searchContents;
}

// Settings' switch, followed at once: the file index is told to take contents or names
// alone, and what is shown is found again the new way. Baloo's own commands do the
// changing and the indexing, so the shell never waits on them.
void Files::setSearchContents(bool search)
{
    if (search == m_searchContents) {
        return;
    }
    m_searchContents = search;
    Q_EMIT searchContentsChanged();
    setBalooContents(search);
    if (!m_query.isEmpty()) {
        m_wait.start();
    }
}

void Files::setBalooContents(bool contents)
{
    QStringList steps;
    if (contents) {
        steps << QStringLiteral("balooctl6 config set contentIndexing true");
        // What was indexed so far was indexed by name alone. Stopping the indexer and
        // starting it again makes it take the contents of the files it has as well; the
        // index itself is kept. This runs on its own, as the first pass can take a while.
        steps << QStringLiteral("balooctl6 disable");
        steps << QStringLiteral("balooctl6 enable");
    } else {
        steps << QStringLiteral("balooctl6 config set contentIndexing false");
    }
    QProcess::startDetached(QStringLiteral("sh"), {QStringLiteral("-c"), steps.join(QStringLiteral("; "))});
}

void Files::setQuery(const QString &query)
{
    const QString trimmed = query.trimmed();
    if (trimmed == m_query) {
        return;
    }
    m_query = trimmed;
    Q_EMIT queryChanged();
    if (m_query.isEmpty()) {
        m_restart = false;
        m_search.kill();
        m_wait.stop();
        if (!m_results.isEmpty()) {
            m_results.clear();
            Q_EMIT resultsChanged();
        }
        Q_EMIT busyChanged();
        return;
    }
    m_wait.start();
}

QVariantList Files::results() const
{
    return m_results;
}

bool Files::busy() const
{
    return m_wait.isActive() || m_search.state() != QProcess::NotRunning;
}

QVariantList Files::recents() const
{
    return m_recents;
}

QVariantList Files::suggestions() const
{
    return m_suggestions;
}

void Files::search()
{
    if (m_search.state() != QProcess::NotRunning) {
        m_restart = true;
        m_search.kill();
        return;
    }
    m_searched = m_query;
    // What is typed goes to it by its standard input, which nobody else can read (find-files.cpp).
    QString words = m_searched;
    words.replace(QLatin1Char('\n'), QLatin1Char(' '));
    m_search.start(findFiles, QStringList());
    m_search.write((m_searchContents ? "contents\n" : "names\n") + words.toUtf8() + '\n');
    m_search.closeWriteChannel();
    Q_EMIT busyChanged();
}

void Files::finished()
{
    if (m_restart) {
        m_restart = false;
        if (!m_wait.isActive() && !m_query.isEmpty()) search();
        return;
    }
    if (m_searched != m_query) {
        Q_EMIT busyChanged();
        return;
    }
    QStringList paths;
    const QStringList lines = QString::fromUtf8(m_search.readAllStandardOutput()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString &line : lines) {
        const QString path = line.trimmed();
        if (!hiddenOrOutside(path) && QFileInfo::exists(path)) {
            paths.append(path);
        }
    }
    m_results = rank(paths);
    Q_EMIT resultsChanged();
    Q_EMIT busyChanged();
}

// Best first: names that start with the words, then those with a word starting with them,
// then the rest; with contents searched too, a file whose name has nothing of the words but
// whose text does comes after them. Within each, the newest first.
QVariantList Files::rank(const QStringList &paths) const
{
    struct Found {
        QVariantMap file;
        int fit;
        qint64 modified;
    };
    QList<Found> found;
    const QString wanted = m_query.toLower();
    for (const QString &path : paths) {
        QVariantMap file = describe(path);
        const QString name = file.value(QStringLiteral("name")).toString().toLower();
        int fit = 3;
        if (name.startsWith(wanted)) {
            fit = 0;
        } else if (name.contains(QLatin1Char(' ') + wanted) || name.contains(QLatin1Char('-') + wanted)
                   || name.contains(QLatin1Char('_') + wanted)) {
            fit = 1;
        } else if (!m_searchContents || nameHasWords(name, wanted)) {
            fit = 2;
        }
        // A file found by what it says: a line of it, so that the row can show why it is
        // there, as Search does. Only words read from a text file are shown.
        if (fit == 3) {
            const QString snippet = snippetOf(path);
            if (!snippet.isEmpty()) {
                file.insert(QStringLiteral("snippet"), snippet);
            }
        }
        found.append({file, fit, file.value(QStringLiteral("modified")).toLongLong()});
    }
    std::stable_sort(found.begin(), found.end(), [](const Found &a, const Found &b) {
        return a.fit != b.fit ? a.fit < b.fit : a.modified > b.modified;
    });
    QVariantList list;
    for (int i = 0; i < found.size() && i < mostResults; ++i) {
        list.append(found.at(i).file);
    }
    return list;
}

// A line of the file's text around the words searched for, its spaces run together and
// kept to about 120 characters, or "" where the file has no text to read or does not say
// them. At most 256 KB of the file is read.
QString Files::snippetOf(const QString &path) const
{
    static const QMimeDatabase mimes;
    const QFileInfo info(path);
    if (info.size() == 0 || !textLike(mimes.mimeTypeForFile(info))) {
        return QString();
    }
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return QString();
    }
    const QByteArray bytes = file.read(256 * 1024);
    QString text;
    if (bytes.startsWith("\xff\xfe") || bytes.startsWith("\xfe\xff")) {
        text = QString::fromUtf16(reinterpret_cast<const char16_t *>(bytes.constData() + 2), (bytes.size() - 2) / 2);
    } else {
        text = QString::fromUtf8(bytes);
    }
    const QString wanted = m_query.toLower();
    const QString lower = text.toLower();
    int at = lower.indexOf(wanted);
    if (at < 0) {
        const QStringList words = wanted.split(QLatin1Char(' '), Qt::SkipEmptyParts);
        for (const QString &word : words) {
            at = lower.indexOf(word);
            if (at >= 0) {
                break;
            }
        }
    }
    if (at < 0) {
        return QString();
    }
    // The line it is on, or, for a line with no end in what was read, a band of the text
    // around it; then the words around the match within that.
    int start = text.lastIndexOf(QLatin1Char('\n'), at);
    start = start < 0 ? 0 : start + 1;
    int end = text.indexOf(QLatin1Char('\n'), at);
    end = end < 0 ? text.size() : end;
    const int from = std::max(start, at - 200);
    const int to = std::min(end, at + 300);
    QString line = text.mid(from, to - from).simplified();
    if (line.size() > 120) {
        const qsizetype match = std::max<qsizetype>(0, line.toLower().indexOf(wanted));
        qsizetype cut = std::max<qsizetype>(0, match - 40);
        qsizetype stop = std::min(line.size(), cut + 120);
        if (stop == line.size()) {
            cut = std::max<qsizetype>(0, stop - 120);
        }
        const bool endsLater = stop < line.size();
        line = line.mid(cut, stop - cut).trimmed();
        if (cut > 0) {
            line.prepend(QStringLiteral("\u2026"));
        }
        if (endsLater) {
            line.append(QStringLiteral("\u2026"));
        }
    }
    return line;
}

namespace
{
// The launcher entry of the app a file of this type opens in (org.kde.okular.desktop), as
// the desktop's default apps say; "" for none. Kept, as it is asked for every file shown.
QString openerOf(const QString &mime)
{
    static QHash<QString, QString> known;
    const auto at = known.constFind(mime);
    if (at != known.cend()) {
        return *at;
    }
    const KService::Ptr service = KApplicationTrader::preferredService(mime);
    const QString entry = service ? service->storageId() : QString();
    known.insert(mime, entry);
    return entry;
}
}

QVariantMap Files::describe(const QString &path) const
{
    static const QMimeDatabase mimes;
    const QFileInfo info(path);
    const QMimeType mime = mimes.mimeTypeForFile(info);
    QString folder = info.absolutePath();
    if (folder.startsWith(home())) {
        folder = QStringLiteral("~") + folder.mid(home().size());
    }
    return {
        {QStringLiteral("name"), info.fileName()},
        {QStringLiteral("path"), info.absoluteFilePath()},
        {QStringLiteral("folder"), folder},
        {QStringLiteral("isDir"), info.isDir()},
        {QStringLiteral("mime"), mime.name()},
        {QStringLiteral("kind"), info.isDir() ? QStringLiteral("Folder") : mime.comment()},
        {QStringLiteral("icon"), info.isDir() ? QStringLiteral("folder") : mime.iconName()},
        {QStringLiteral("preview"), info.isDir() ? QString() : previewOf(path, mime)},
        {QStringLiteral("modified"), info.lastModified().toMSecsSinceEpoch()},
        // The app it opens in, for the badge on its picture and Files' chips; a folder has
        // none (it opens in Files, which WaveOS does not mark).
        {QStringLiteral("opener"), info.isDir() ? QString() : openerOf(mime.name())},
    };
}

void Files::refresh()
{
    // Opened lately: the list every app adds to (recently-used.xbel).
    struct Opened {
        QString path;
        QString when;
    };
    QList<Opened> opened;
    QFile xbel(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/recently-used.xbel"));
    if (xbel.open(QIODevice::ReadOnly)) {
        QXmlStreamReader reader(&xbel);
        while (!reader.atEnd()) {
            if (reader.readNext() == QXmlStreamReader::StartElement && reader.name() == QStringLiteral("bookmark")) {
                const QUrl url(reader.attributes().value(QStringLiteral("href")).toString());
                const QString when = reader.attributes().value(QStringLiteral("visited")).toString();
                const QString path = url.toLocalFile();
                if (url.isLocalFile() && !hiddenOrOutside(path) && QFileInfo::exists(path)) {
                    opened.append({path, when.isEmpty() ? reader.attributes().value(QStringLiteral("modified")).toString() : when});
                }
            }
        }
    }
    std::sort(opened.begin(), opened.end(), [](const Opened &a, const Opened &b) {
        return a.when > b.when;
    });
    m_recents.clear();
    QStringList seen;
    for (const Opened &one : std::as_const(opened)) {
        if (m_recents.size() >= mostRecents) {
            break;
        }
        if (!seen.contains(one.path)) {
            seen.append(one.path);
            m_recents.append(describe(one.path));
        }
    }

    // Changed lately, where people keep things.
    struct Changed {
        QString path;
        qint64 when;
    };
    QList<Changed> changed;
    for (const auto location : {QStandardPaths::DesktopLocation, QStandardPaths::DocumentsLocation, QStandardPaths::DownloadLocation,
                                QStandardPaths::PicturesLocation}) {
        const QString folder = QStandardPaths::writableLocation(location);
        if (folder.isEmpty() || folder == home()) {
            continue;
        }
        QDirIterator walk(folder, QDir::Files | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
        int looked = 0;
        while (walk.hasNext() && looked < 3000) {
            ++looked;
            const QString path = walk.next();
            if (!hiddenOrOutside(path)) {
                changed.append({path, walk.fileInfo().lastModified().toMSecsSinceEpoch()});
            }
        }
    }
    std::sort(changed.begin(), changed.end(), [](const Changed &a, const Changed &b) {
        return a.when > b.when;
    });
    m_suggestions.clear();
    for (const Changed &one : std::as_const(changed)) {
        if (m_suggestions.size() >= mostSuggestions) {
            break;
        }
        if (!seen.contains(one.path)) {
            m_suggestions.append(describe(one.path));
        }
    }
    Q_EMIT recentsChanged();
}

void Files::open(const QString &path)
{
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void Files::reveal(const QString &path)
{
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("/org/freedesktop/FileManager1"),
                                                       QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("ShowItems"));
    call << QStringList{QUrl::fromLocalFile(path).toString()} << QString();
    QDBusConnection::sessionBus().asyncCall(call);
}
