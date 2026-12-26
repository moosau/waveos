#include "Clipboard.h"

#include "FrontWindow.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMimeDatabase>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>

#include <signal.h>
#include <sys/prctl.h>
#include <unistd.h>

namespace
{
// How many copies are kept, and for how long.
constexpr int keptCopies = 200;
constexpr qint64 keptFor = qint64(7) * 24 * 60 * 60 * 1000;
// Longer than this, and a copy is cut short: the history is for finding things, not a
// store of whole documents.
constexpr int longestCopy = 20000;
// What the watcher puts between copies (ASCII record separator), and before the file of a
// picture in place of text (group separator).
constexpr char separator = '\x1e';
constexpr char pictureMark = '\x1d';

// The watcher, installed beside the shell (shell/clipboard).
QString helper()
{
    const QString beside = QCoreApplication::applicationDirPath() + QStringLiteral("/../libexec/waveos-clipboard");
    return QFile::exists(beside) ? beside : QStringLiteral("/usr/libexec/waveos-clipboard");
}

QString folder()
{
    const QString directory = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/waveos");
    QDir().mkpath(directory);
    return directory;
}

QString historyPath()
{
    return folder() + QStringLiteral("/clipboard.json");
}

// Where the watcher writes the pictures copied: a folder only the owner can read.
QString picturesPath()
{
    const QString pictures = folder() + QStringLiteral("/clipboard-pictures");
    QDir().mkpath(pictures);
    QFile::setPermissions(pictures, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    return pictures;
}

QByteArray fingerprint(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    QCryptographicHash hash(QCryptographicHash::Sha1);
    hash.addData(&file);
    return hash.result();
}
}

Clipboard::Clipboard(QObject *parent)
    : QObject(parent)
{
    load();
    forgetOld();
    // The watcher ends with the shell, however the shell ends. The shell is mostly stopped
    // by a signal (its keeper, pkill), which runs no destructor, and every watcher it had
    // started was left running: six were found after a day of restarts. So the kernel is
    // asked to end the watcher when the shell goes, and one whose shell has already gone
    // by the time it is told so ends at once. (The watcher also puts away any watcher of
    // an older shell still there when it starts: waveos-clipboard.c.)
    const pid_t shell = getpid();
    m_watcher.setChildProcessModifier([shell] {
        prctl(PR_SET_PDEATHSIG, SIGTERM);
        if (getppid() != shell) {
            _exit(0);
        }
    });
    connect(&m_watcher, &QProcess::readyReadStandardOutput, this, &Clipboard::arrived);
    connect(&m_watcher, &QProcess::finished, this, [this] {
        if (m_available) {
            m_available = false;
            Q_EMIT availableChanged();
        }
        // It ends when the session's compositor restarts; start it again a little later.
        QTimer::singleShot(5000, this, &Clipboard::watch);
    });
    watch();
}

Clipboard::~Clipboard()
{
    m_watcher.disconnect(this);
    m_watcher.kill();
    m_watcher.waitForFinished(500);
}

void Clipboard::setFrontWindow(FrontWindow *front)
{
    m_front = front;
}

QString Clipboard::frontApp() const
{
    if (!m_front || !m_front->known() || m_front->desktop()) {
        return {};
    }
    return m_front->desktopFile();
}

void Clipboard::watch()
{
    if (!QFile::exists(helper())) {
        return;
    }
    m_watcher.start(helper(), {QStringLiteral("watch"), picturesPath()});
    if (m_watcher.waitForStarted(2000) && !m_available) {
        m_available = true;
        Q_EMIT availableChanged();
    }
}

void Clipboard::arrived()
{
    m_pending += m_watcher.readAllStandardOutput();
    int at;
    while ((at = m_pending.indexOf(separator)) >= 0) {
        const QByteArray record = m_pending.left(at);
        m_pending.remove(0, at + 1);
        if (record.startsWith(pictureMark)) {
            addPicture(QString::fromUtf8(record.mid(1)));
        } else {
            add(QString::fromUtf8(record));
        }
    }
}

void Clipboard::add(const QString &text)
{
    if (text.trimmed().isEmpty()) {
        return;
    }
    // A line copied in a terminal often ends with its line break; the same words without
    // it are the same copy.
    QString kept = text.left(longestCopy);
    while (kept.endsWith(QLatin1Char('\n')) || kept.endsWith(QLatin1Char('\r'))) {
        kept.chop(1);
    }
    // The same text again goes back to the top, not in twice; it keeps the app it was
    // first copied in when it comes back from Search's own Clipboard.
    QString app = frontApp();
    for (int i = 0; i < m_copies.size(); ++i) {
        if (m_copies.at(i).picture.isEmpty() && m_copies.at(i).text == kept) {
            if (app.isEmpty()) {
                app = m_copies.at(i).app;
            }
            m_copies.removeAt(i);
            break;
        }
    }
    Copy copy;
    copy.text = kept;
    copy.time = QDateTime::currentMSecsSinceEpoch();
    copy.app = app;
    m_copies.prepend(copy);
    forgetOld();
    save();
    Q_EMIT changed();
}

void Clipboard::addPicture(const QString &path)
{
    QImageReader reader(path);
    const QSize size = reader.size();
    if (!size.isValid()) {
        QFile::remove(path);
        return;
    }
    // The same picture again goes back to the top, with the file it already had.
    const QByteArray print = fingerprint(path);
    QString app = frontApp();
    for (int i = 0; i < m_copies.size(); ++i) {
        const Copy &earlier = m_copies.at(i);
        if (!earlier.picture.isEmpty() && fingerprint(earlier.picture) == print) {
            if (app.isEmpty()) {
                app = earlier.app;
            }
            forget(i);
            break;
        }
    }
    Copy copy;
    copy.time = QDateTime::currentMSecsSinceEpoch();
    copy.app = app;
    copy.picture = path;
    copy.kind = QMimeDatabase().mimeTypeForFile(path).comment();
    copy.width = size.width();
    copy.height = size.height();
    m_copies.prepend(copy);
    forgetOld();
    save();
    Q_EMIT changed();
}

// Takes a copy out of the history, and its picture's file with it.
void Clipboard::forget(int index)
{
    if (!m_copies.at(index).picture.isEmpty()) {
        QFile::remove(m_copies.at(index).picture);
    }
    m_copies.removeAt(index);
}

void Clipboard::forgetOld()
{
    const qint64 oldest = QDateTime::currentMSecsSinceEpoch() - keptFor;
    while (!m_copies.isEmpty() && (m_copies.size() > keptCopies || m_copies.constLast().time < oldest)) {
        forget(int(m_copies.size()) - 1);
    }
}

QVariantMap Clipboard::described(const Copy &copy) const
{
    QVariantMap item{
        {QStringLiteral("text"), copy.text},
        {QStringLiteral("time"), copy.time},
        {QStringLiteral("app"), copy.app},
    };
    if (!copy.picture.isEmpty()) {
        item.insert(QStringLiteral("picture"), QUrl::fromLocalFile(copy.picture).toString());
        item.insert(QStringLiteral("kind"), copy.kind);
        item.insert(QStringLiteral("width"), copy.width);
        item.insert(QStringLiteral("height"), copy.height);
    }
    return item;
}

QVariantList Clipboard::items() const
{
    QVariantList list;
    for (const Copy &copy : m_copies) {
        list.append(described(copy));
    }
    return list;
}

bool Clipboard::available() const
{
    return m_available;
}

QVariantList Clipboard::matching(const QString &text) const
{
    const QStringList words = text.simplified().split(QLatin1Char(' '), Qt::SkipEmptyParts);
    QVariantList list;
    if (words.isEmpty()) {
        return list;
    }
    for (const Copy &copy : m_copies) {
        // A picture is found by what it is: "image", its kind, or the app it came from.
        const QString searched = copy.picture.isEmpty() ? copy.text
                                                        : QStringLiteral("image picture ") + copy.kind + QLatin1Char(' ') + copy.app.section(QLatin1Char('.'), -1);
        bool all = true;
        for (const QString &word : words) {
            if (!searched.contains(word, Qt::CaseInsensitive)) {
                all = false;
                break;
            }
        }
        if (all) {
            list.append(described(copy));
        }
    }
    return list;
}

void Clipboard::copy(qint64 time)
{
    for (const Copy &copy : std::as_const(m_copies)) {
        if (copy.time != time) {
            continue;
        }
        if (copy.picture.isEmpty()) {
            copyText(copy.text);
        } else {
            QFile file(copy.picture);
            if (file.open(QIODevice::ReadOnly)) {
                put(file.readAll(), QMimeDatabase().mimeTypeForFile(copy.picture).name());
            }
        }
        return;
    }
}

void Clipboard::copyText(const QString &text)
{
    put(text.toUtf8(), QString());
}

void Clipboard::copyData(const QByteArray &data, const QString &type)
{
    put(data, type);
}

// Has the helper put `data` on the clipboard, as text or as `type`. The helper stays behind
// to answer whoever pastes; the watcher then puts the copy at the top.
void Clipboard::put(const QByteArray &data, const QString &type)
{
    QProcess putter;
    QStringList arguments{QStringLiteral("copy")};
    if (!type.isEmpty()) {
        arguments.append(type);
    }
    putter.start(helper(), arguments);
    if (putter.waitForStarted(1000)) {
        putter.write(data);
        putter.closeWriteChannel();
        putter.waitForFinished(2000);
    }
}

void Clipboard::remove(qint64 time)
{
    for (int i = 0; i < m_copies.size(); ++i) {
        if (m_copies.at(i).time == time) {
            forget(i);
            save();
            Q_EMIT changed();
            return;
        }
    }
}

void Clipboard::clear()
{
    while (!m_copies.isEmpty()) {
        forget(0);
    }
    save();
    Q_EMIT changed();
}

void Clipboard::load()
{
    QFile file(historyPath());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonArray array = QJsonDocument::fromJson(file.readAll()).array();
    for (const QJsonValue &value : array) {
        const QJsonObject object = value.toObject();
        Copy copy;
        copy.text = object.value(QStringLiteral("text")).toString();
        copy.time = qint64(object.value(QStringLiteral("time")).toDouble());
        copy.app = object.value(QStringLiteral("app")).toString();
        copy.picture = object.value(QStringLiteral("picture")).toString();
        copy.kind = object.value(QStringLiteral("kind")).toString();
        copy.width = object.value(QStringLiteral("width")).toInt();
        copy.height = object.value(QStringLiteral("height")).toInt();
        // A picture whose file has gone is gone.
        if (!copy.picture.isEmpty() && !QFile::exists(copy.picture)) {
            continue;
        }
        m_copies.append(copy);
    }
}

void Clipboard::save() const
{
    QJsonArray array;
    for (const Copy &copy : m_copies) {
        QJsonObject object{{QStringLiteral("text"), copy.text}, {QStringLiteral("time"), double(copy.time)}};
        if (!copy.app.isEmpty()) {
            object.insert(QStringLiteral("app"), copy.app);
        }
        if (!copy.picture.isEmpty()) {
            object.insert(QStringLiteral("picture"), copy.picture);
            object.insert(QStringLiteral("kind"), copy.kind);
            object.insert(QStringLiteral("width"), copy.width);
            object.insert(QStringLiteral("height"), copy.height);
        }
        array.append(object);
    }
    QFile file(historyPath());
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
        file.write(QJsonDocument(array).toJson(QJsonDocument::Compact));
    }
}
