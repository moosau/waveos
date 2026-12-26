#include "Store.h"

#include <QClipboard>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QImageReader>
#include <QLocale>
#include <QMap>
#include <QMimeData>
#include <QPageSize>
#include <QPdfWriter>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>
#include <QTextDocument>
#include <QUrl>
#include <QUuid>

namespace
{
// Thirty days: how long a deleted note is kept.
constexpr qint64 keptFor = 30LL * 24 * 3600 * 1000;

qint64 now()
{
    return QDateTime::currentMSecsSinceEpoch();
}

QString folderPath()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/waveos/waveos-notes");
    QDir().mkpath(dir + QStringLiteral("/attachments"));
    return dir;
}

// The pattern of a tag: a # and the name after it, letters and digits with - and _, as
// Notes makes them, but not a # in a word or a link's fragment (C#, /#section).
const QRegularExpression &tagPattern()
{
    static const QRegularExpression pattern(QStringLiteral("(?<![\\p{L}\\p{N}_/&])#([\\p{L}\\p{N}_-]+)"));
    return pattern;
}

// The tags in a note's text.
QStringList tagsIn(const QString &plain)
{
    QStringList tags;
    auto it = tagPattern().globalMatch(plain);
    while (it.hasNext()) {
        const QString name = it.next().captured(1);
        if (!tags.contains(name, Qt::CaseInsensitive)) {
            tags.append(name);
        }
    }
    return tags;
}
}

Store::Store(QObject *parent)
    : QObject(parent)
{
    open();
    purge();
}

void Store::open()
{
    m_db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), QStringLiteral("notes"));
    m_db.setDatabaseName(folderPath() + QStringLiteral("/notes.sqlite"));
    if (!m_db.open()) {
        qWarning("Notes: cannot open the notes: %s", qPrintable(m_db.lastError().text()));
        return;
    }
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("PRAGMA journal_mode=WAL"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS folders (id INTEGER PRIMARY KEY, name TEXT NOT NULL, position INTEGER DEFAULT 0)"));
    q.exec(QStringLiteral("CREATE TABLE IF NOT EXISTS notes (id INTEGER PRIMARY KEY, folder INTEGER NOT NULL, html TEXT DEFAULT '', "
                          "plain TEXT DEFAULT '', title TEXT DEFAULT '', created INTEGER, modified INTEGER, "
                          "pinned INTEGER DEFAULT 0, deleted INTEGER DEFAULT 0)"));
    // The first folder, Notes, is always there.
    q.exec(QStringLiteral("SELECT COUNT(*) FROM folders"));
    if (q.next() && q.value(0).toInt() == 0) {
        q.exec(QStringLiteral("INSERT INTO folders (id, name, position) VALUES (1, 'Notes', 0)"));
    }
}

void Store::purge()
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("DELETE FROM notes WHERE deleted > 0 AND deleted < ?"));
    q.addBindValue(now() - keptFor);
    q.exec();
}

void Store::touch()
{
    ++m_revision;
    Q_EMIT changed();
}

int Store::revision() const
{
    return m_revision;
}

QVariantList Store::folders() const
{
    QVariantList list;
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("SELECT f.id, f.name, (SELECT COUNT(*) FROM notes n WHERE n.folder = f.id AND n.deleted = 0) "
                          "FROM folders f ORDER BY f.id = 1 DESC, f.name COLLATE NOCASE"));
    while (q.next()) {
        list.append(QVariantMap{{QStringLiteral("id"), q.value(0)}, {QStringLiteral("name"), q.value(1)}, {QStringLiteral("count"), q.value(2)}});
    }
    return list;
}

int Store::deletedCount() const
{
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("SELECT COUNT(*) FROM notes WHERE deleted > 0"));
    return q.next() ? q.value(0).toInt() : 0;
}

QVariantList Store::tags() const
{
    // A tag's first spelling stands for it, as Notes shows #Work once for #work too.
    QMap<QString, QString> names;
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("SELECT plain FROM notes WHERE deleted = 0 ORDER BY id"));
    while (q.next()) {
        for (const QString &tag : tagsIn(q.value(0).toString())) {
            const QString key = tag.toCaseFolded();
            if (!names.contains(key)) {
                names.insert(key, tag);
            }
        }
    }
    QVariantList list;
    for (const QString &tag : names) {
        list.append(tag);
    }
    return list;
}

QVariantList Store::tagRanges(const QString &plain) const
{
    QVariantList list;
    auto it = tagPattern().globalMatch(plain);
    while (it.hasNext()) {
        const QRegularExpressionMatch match = it.next();
        list.append(QVariantMap{
            {QStringLiteral("start"), match.capturedStart()},
            {QStringLiteral("length"), match.capturedLength()},
            {QStringLiteral("name"), match.captured(1)},
        });
    }
    return list;
}

QVariantList Store::notes(int folder, const QString &search, const QString &tag) const
{
    QString sql = QStringLiteral("SELECT id, folder, title, plain, created, modified, pinned, deleted, html FROM notes WHERE ");
    if (folder == DeletedFolder) {
        sql += QStringLiteral("deleted > 0");
    } else if (folder == AllFolders) {
        sql += QStringLiteral("deleted = 0");
    } else {
        sql += QStringLiteral("deleted = 0 AND folder = ?");
    }
    const QStringList words = search.simplified().split(QLatin1Char(' '), Qt::SkipEmptyParts);
    for (int i = 0; i < words.size(); ++i) {
        sql += QStringLiteral(" AND (plain LIKE ? ESCAPE '\\' OR title LIKE ? ESCAPE '\\')");
    }
    sql += folder == DeletedFolder ? QStringLiteral(" ORDER BY deleted DESC") : QStringLiteral(" ORDER BY pinned DESC, modified DESC");

    QSqlQuery q(m_db);
    q.prepare(sql);
    if (folder >= 0) {
        q.addBindValue(folder);
    }
    for (QString word : words) {
        word.replace(QLatin1Char('\\'), QStringLiteral("\\\\")).replace(QLatin1Char('%'), QStringLiteral("\\%")).replace(QLatin1Char('_'), QStringLiteral("\\_"));
        q.addBindValue(QLatin1Char('%') + word + QLatin1Char('%'));
        q.addBindValue(QLatin1Char('%') + word + QLatin1Char('%'));
    }
    q.exec();

    static const QRegularExpression image(QStringLiteral("<img[^>]*src=\"([^\"]+)\""));
    const QString wantedTag = tag.trimmed();
    QVariantList list;
    while (q.next()) {
        const QString plain = q.value(3).toString();
        if (!wantedTag.isEmpty()) {
            const QStringList inNote = tagsIn(plain);
            if (wantedTag == QStringLiteral("*") ? inNote.isEmpty() : !inNote.contains(wantedTag, Qt::CaseInsensitive)) {
                continue;
            }
        }
        // The preview: the text after the title, on one line.
        QString preview = plain.section(QLatin1Char('\n'), 1).simplified();
        preview.remove(QChar(0xFFFC)); // what stands for a picture in the text
        const QRegularExpressionMatch picture = image.match(q.value(8).toString());
        list.append(QVariantMap{
            {QStringLiteral("id"), q.value(0)},
            {QStringLiteral("folder"), q.value(1)},
            {QStringLiteral("title"), q.value(2).toString().isEmpty() ? QStringLiteral("New Note") : q.value(2)},
            {QStringLiteral("preview"), preview.left(160)},
            {QStringLiteral("created"), q.value(4)},
            {QStringLiteral("modified"), q.value(5)},
            {QStringLiteral("pinned"), q.value(6).toBool()},
            {QStringLiteral("deleted"), q.value(7)},
            {QStringLiteral("image"), picture.hasMatch() ? picture.captured(1) : QString()},
        });
    }
    return list;
}

QVariantMap Store::note(int id) const
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("SELECT id, folder, html, title, created, modified, pinned, deleted FROM notes WHERE id = ?"));
    q.addBindValue(id);
    q.exec();
    if (!q.next()) {
        return {};
    }
    return {
        {QStringLiteral("id"), q.value(0)},
        {QStringLiteral("folder"), q.value(1)},
        {QStringLiteral("html"), q.value(2)},
        {QStringLiteral("title"), q.value(3)},
        {QStringLiteral("created"), q.value(4)},
        {QStringLiteral("modified"), q.value(5)},
        {QStringLiteral("pinned"), q.value(6).toBool()},
        {QStringLiteral("deleted"), q.value(7)},
    };
}

QString Store::titleOf(const QString &plain) const
{
    const QStringList lines = plain.split(QLatin1Char('\n'));
    for (const QString &line : lines) {
        QString text = line;
        text.remove(QChar(0xFFFC));
        text = text.simplified();
        if (!text.isEmpty()) {
            return text.left(200);
        }
    }
    return {};
}

int Store::createNote(int folder)
{
    if (folder < 0) {
        folder = 1;
    }
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT INTO notes (folder, html, plain, title, created, modified) VALUES (?, '', '', '', ?, ?)"));
    q.addBindValue(folder);
    q.addBindValue(now());
    q.addBindValue(now());
    q.exec();
    const int id = q.lastInsertId().toInt();
    touch();
    return id;
}

bool Store::saveNote(int id, const QString &html, const QString &plain)
{
    QSqlQuery old(m_db);
    old.prepare(QStringLiteral("SELECT html FROM notes WHERE id = ?"));
    old.addBindValue(id);
    old.exec();
    if (!old.next() || old.value(0).toString() == html) {
        return false;
    }
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE notes SET html = ?, plain = ?, title = ?, modified = ? WHERE id = ?"));
    q.addBindValue(html);
    q.addBindValue(plain);
    q.addBindValue(titleOf(plain));
    q.addBindValue(now());
    q.addBindValue(id);
    q.exec();
    touch();
    return true;
}

void Store::setPinned(int id, bool pinned)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE notes SET pinned = ? WHERE id = ?"));
    q.addBindValue(pinned ? 1 : 0);
    q.addBindValue(id);
    q.exec();
    touch();
}

void Store::deleteNote(int id)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("SELECT deleted FROM notes WHERE id = ?"));
    q.addBindValue(id);
    q.exec();
    if (!q.next()) {
        return;
    }
    QSqlQuery change(m_db);
    if (q.value(0).toLongLong() > 0) {
        change.prepare(QStringLiteral("DELETE FROM notes WHERE id = ?"));
    } else {
        change.prepare(QStringLiteral("UPDATE notes SET deleted = ?, pinned = 0 WHERE id = ?"));
        change.addBindValue(now());
    }
    change.addBindValue(id);
    change.exec();
    touch();
}

void Store::recoverNote(int id)
{
    QSqlQuery q(m_db);
    // Back to its folder, or to Notes if its folder has gone.
    q.prepare(QStringLiteral("UPDATE notes SET deleted = 0, folder = CASE WHEN folder IN (SELECT id FROM folders) THEN folder ELSE 1 END WHERE id = ?"));
    q.addBindValue(id);
    q.exec();
    touch();
}

void Store::moveNote(int id, int folder)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE notes SET folder = ?, deleted = 0 WHERE id = ?"));
    q.addBindValue(folder);
    q.addBindValue(id);
    q.exec();
    touch();
}

void Store::emptyRecentlyDeleted()
{
    QSqlQuery q(m_db);
    q.exec(QStringLiteral("DELETE FROM notes WHERE deleted > 0"));
    touch();
}

int Store::duplicateNote(int id)
{
    const QVariantMap original = note(id);
    if (original.isEmpty()) {
        return 0;
    }
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT INTO notes (folder, html, plain, title, created, modified) "
                             "SELECT folder, html, plain, title, ?, ? FROM notes WHERE id = ?"));
    q.addBindValue(now());
    q.addBindValue(now());
    q.addBindValue(id);
    q.exec();
    touch();
    return q.lastInsertId().toInt();
}

int Store::createFolder(const QString &name)
{
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("INSERT INTO folders (name) VALUES (?)"));
    q.addBindValue(name.trimmed().isEmpty() ? freeFolderName() : name.trimmed());
    q.exec();
    touch();
    return q.lastInsertId().toInt();
}

void Store::renameFolder(int id, const QString &name)
{
    if (name.trimmed().isEmpty()) {
        return;
    }
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE folders SET name = ? WHERE id = ?"));
    q.addBindValue(name.trimmed());
    q.addBindValue(id);
    q.exec();
    touch();
}

void Store::deleteFolder(int id)
{
    if (id == 1) {
        return;
    }
    QSqlQuery q(m_db);
    q.prepare(QStringLiteral("UPDATE notes SET deleted = ?, pinned = 0 WHERE folder = ? AND deleted = 0"));
    q.addBindValue(now());
    q.addBindValue(id);
    q.exec();
    q.prepare(QStringLiteral("DELETE FROM folders WHERE id = ?"));
    q.addBindValue(id);
    q.exec();
    touch();
}

QString Store::freeFolderName() const
{
    QStringList names;
    for (const QVariant &each : folders()) {
        names.append(each.toMap().value(QStringLiteral("name")).toString());
    }
    QString name = QStringLiteral("New Folder");
    for (int n = 2; names.contains(name, Qt::CaseInsensitive); ++n) {
        name = QStringLiteral("New Folder %1").arg(n);
    }
    return name;
}

QString Store::attachmentsFolder() const
{
    return folderPath() + QStringLiteral("/attachments");
}

bool Store::clipboardHasImage() const
{
    const QMimeData *data = QGuiApplication::clipboard()->mimeData();
    return data && data->hasImage();
}

QString Store::saveClipboardImage()
{
    const QMimeData *data = QGuiApplication::clipboard()->mimeData();
    if (!data || !data->hasImage()) {
        return {};
    }
    const QImage image = qvariant_cast<QImage>(data->imageData());
    if (image.isNull()) {
        return {};
    }
    const QString path = attachmentsFolder() + QLatin1Char('/') + QUuid::createUuid().toString(QUuid::WithoutBraces) + QStringLiteral(".png");
    return image.save(path, "PNG") ? QUrl::fromLocalFile(path).toString() : QString();
}

QString Store::importFile(const QString &url)
{
    const QString source = QUrl(url).isLocalFile() ? QUrl(url).toLocalFile() : url;
    const QFileInfo info(source);
    if (!info.isFile()) {
        return {};
    }
    const QString path = attachmentsFolder() + QLatin1Char('/') + QUuid::createUuid().toString(QUuid::WithoutBraces)
                         + (info.suffix().isEmpty() ? QString() : QLatin1Char('.') + info.suffix().toLower());
    return QFile::copy(source, path) ? QUrl::fromLocalFile(path).toString() : QString();
}

bool Store::exportPdf(int id, const QString &url)
{
    const QVariantMap item = note(id);
    if (item.isEmpty()) {
        return false;
    }
    const QString path = QUrl(url).isLocalFile() ? QUrl(url).toLocalFile() : url;
    QPdfWriter writer(path);
    const QLocale::Country country = QLocale::system().territory();
    const bool letter = country == QLocale::UnitedStates || country == QLocale::Canada || country == QLocale::Mexico;
    writer.setPageSize(QPageSize(letter ? QPageSize::Letter : QPageSize::A4));
    writer.setPageMargins(QMarginsF(18, 18, 18, 18), QPageLayout::Millimeter);
    writer.setTitle(item.value(QStringLiteral("title")).toString());
    writer.setCreator(QStringLiteral("Notes"));
    QTextDocument document;
    document.setHtml(item.value(QStringLiteral("html")).toString());
    document.print(&writer);
    return QFileInfo::exists(path);
}

bool Store::exportText(int id, const QString &url)
{
    const QVariantMap item = note(id);
    if (item.isEmpty()) {
        return false;
    }
    QTextDocument document;
    document.setHtml(item.value(QStringLiteral("html")).toString());
    QString text = document.toPlainText();
    text.remove(QChar(0xFFFC));
    QSaveFile file(QUrl(url).isLocalFile() ? QUrl(url).toLocalFile() : url);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    file.write(text.toUtf8());
    if (!text.endsWith(QLatin1Char('\n'))) {
        file.write("\n");
    }
    return file.commit();
}

void Store::copyText(int id)
{
    const QVariantMap item = note(id);
    QTextDocument document;
    document.setHtml(item.value(QStringLiteral("html")).toString());
    auto *data = new QMimeData;
    data->setHtml(item.value(QStringLiteral("html")).toString());
    QString text = document.toPlainText();
    text.remove(QChar(0xFFFC));
    data->setText(text);
    QGuiApplication::clipboard()->setMimeData(data);
}

QString Store::shortDate(qint64 ms) const
{
    const QDateTime when = QDateTime::fromMSecsSinceEpoch(ms);
    const QDate today = QDate::currentDate();
    const qint64 days = when.date().daysTo(today);
    QString text;
    if (days == 0) {
        text = QLocale::system().toString(when.time(), QLocale::ShortFormat);
    } else if (days == 1) {
        text = QStringLiteral("Yesterday");
    } else if (days > 1 && days < 7) {
        text = QLocale::system().dayName(when.date().dayOfWeek());
    } else {
        text = QLocale::system().toString(when.date(), QStringLiteral("M/d/yy"));
    }
    text.replace(QChar(0x202F), QLatin1Char(' '));
    return text;
}

QString Store::longDate(qint64 ms) const
{
    const QDateTime when = QDateTime::fromMSecsSinceEpoch(ms);
    QString text = QLocale::system().toString(when.date(), QStringLiteral("MMMM d, yyyy")) + QStringLiteral(" at ")
                   + QLocale::system().toString(when.time(), QLocale::ShortFormat);
    text.replace(QChar(0x202F), QLatin1Char(' '));
    return text;
}

QString Store::section(qint64 ms) const
{
    const QDate date = QDateTime::fromMSecsSinceEpoch(ms).date();
    const QDate today = QDate::currentDate();
    const qint64 days = date.daysTo(today);
    if (days <= 0) {
        return QStringLiteral("Today");
    }
    if (days == 1) {
        return QStringLiteral("Yesterday");
    }
    if (days < 7) {
        return QStringLiteral("Previous 7 Days");
    }
    if (days < 30) {
        return QStringLiteral("Previous 30 Days");
    }
    if (date.year() == today.year()) {
        return QLocale::system().standaloneMonthName(date.month());
    }
    return QString::number(date.year());
}

int Store::daysLeft(qint64 deleted) const
{
    return qMax<qint64>(0, (deleted + keptFor - now() + 86399999) / 86400000);
}
