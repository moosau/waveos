#include "Journal.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QSocketNotifier>
#include <QSysInfo>
#include <QTimer>
#include <QUrl>

#include <systemd/sd-id128.h>
#include <systemd/sd-journal.h>

namespace
{
// The most messages kept: the oldest go first beyond this.
constexpr int MostKept = 200000;
// Read at a time while the system log loads, between which the window draws.
constexpr int Batch = 4000;
// systemd-coredump's message for each crash it caught: its report is the message.
const char *const CoredumpMessage = "MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1";
const QString ReportsFolder = QStringLiteral("/var/log/waveos/reports");

QString field(sd_journal *journal, const char *name)
{
    const void *data = nullptr;
    size_t length = 0;
    if (sd_journal_get_data(journal, name, &data, &length) < 0) {
        return {};
    }
    const size_t prefix = strlen(name) + 1;
    if (length < prefix) {
        return {};
    }
    return QString::fromUtf8(static_cast<const char *>(data) + prefix, int(length - prefix));
}

QString lastPart(const QString &path)
{
    return path.mid(path.lastIndexOf(QLatin1Char('/')) + 1);
}
}

Journal::Journal(QObject *parent)
    : QAbstractListModel(parent)
{
}

Journal::~Journal()
{
    closeStream();
    if (m_boot) {
        sd_journal_close(m_boot);
    }
}

QString Journal::deviceName() const
{
    // The computer's own name, as Settings > Sharing sets it (its pretty name), or its
    // host name.
    const QByteArray info = [] {
        QFile file(QStringLiteral("/etc/machine-info"));
        return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
    }();
    for (const QByteArray &line : info.split('\n')) {
        if (line.startsWith("PRETTY_HOSTNAME=")) {
            QByteArray name = line.mid(16).trimmed();
            if (name.size() >= 2 && (name.startsWith('"') || name.startsWith('\''))) {
                name = name.mid(1, name.size() - 2);
            }
            if (!name.isEmpty()) {
                return QString::fromUtf8(name);
            }
        }
    }
    return QSysInfo::machineHostName();
}

int Journal::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

QHash<int, QByteArray> Journal::roleNames() const
{
    return {
        {TypeRole, "type"}, {TimeRole, "time"}, {DateRole, "date"}, {ProcessRole, "process"}, {PidRole, "pid"},
        {SubsystemRole, "subsystem"}, {CategoryRole, "category"}, {MessageRole, "message"}, {ExecutableRole, "executable"},
    };
}

QString Journal::timeText(qint64 usec)
{
    // As Console writes it: the time of day to the microsecond, and the offset from UTC.
    const QDateTime when = QDateTime::fromMSecsSinceEpoch(usec / 1000);
    const int offset = when.offsetFromUtc() / 60;
    return when.toString(QStringLiteral("HH:mm:ss.")) + QStringLiteral("%1").arg(usec % 1000000, 6, 10, QLatin1Char('0'))
        + (offset < 0 ? QLatin1Char('-') : QLatin1Char('+')) + QStringLiteral("%1%2").arg(qAbs(offset) / 60, 2, 10, QLatin1Char('0')).arg(qAbs(offset) % 60, 2, 10, QLatin1Char('0'));
}

QVariant Journal::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_rows.size()) {
        return {};
    }
    const Entry &e = m_all.at(m_rows.at(index.row()));
    switch (role) {
    case TypeRole: return e.type;
    case TimeRole: return timeText(e.usec);
    case DateRole: return QDateTime::fromMSecsSinceEpoch(e.usec / 1000);
    case ProcessRole: return e.process;
    case PidRole: return e.pid;
    case SubsystemRole: return e.subsystem;
    case CategoryRole: return e.category;
    case MessageRole: {
        // One line in the list; the whole message in the detail pane.
        const int newline = e.message.indexOf(QLatin1Char('\n'));
        return newline < 0 ? e.message : e.message.left(newline) + QStringLiteral(" …");
    }
    case ExecutableRole: return e.executable;
    }
    return {};
}

Journal::Entry Journal::read(sd_journal *journal)
{
    Entry e;
    uint64_t usec = 0;
    sd_journal_get_realtime_usec(journal, &usec);
    e.usec = qint64(usec);
    // journald's priorities as Console's types: emergency to critical are Faults, errors
    // Errors, warnings and notices Default, information Info, debugging Debug.
    const QString priority = field(journal, "PRIORITY");
    const int level = priority.isEmpty() ? 6 : priority.toInt();
    e.type = level <= 2 ? Fault : level == 3 ? Error : level <= 5 ? Default : level == 6 ? Info : Debug;
    e.pid = field(journal, "_PID").toInt();
    e.executable = field(journal, "_EXE");
    e.process = field(journal, "_COMM");
    if (e.process.isEmpty()) {
        e.process = field(journal, "SYSLOG_IDENTIFIER");
    }
    if (e.process.isEmpty()) {
        e.process = field(journal, "_TRANSPORT") == QLatin1String("kernel") ? QStringLiteral("kernel") : lastPart(e.executable);
    }
    // The unit it ran in is its subsystem; the name it logs under its category.
    e.subsystem = field(journal, "_SYSTEMD_USER_UNIT");
    if (e.subsystem.isEmpty()) {
        e.subsystem = field(journal, "_SYSTEMD_UNIT");
    }
    e.category = field(journal, "SYSLOG_IDENTIFIER");
    e.message = field(journal, "MESSAGE");
    return e;
}

bool Journal::passes(const Entry &e) const
{
    if (m_errorsOnly && e.type > Error) {
        return false;
    }
    if (m_search.isEmpty()) {
        return true;
    }
    // Every word must be found, in the field chosen or in any.
    for (const QString &word : m_search.split(QLatin1Char(' '), Qt::SkipEmptyParts)) {
        bool found;
        if (m_searchField == QLatin1String("process")) {
            found = e.process.contains(word, Qt::CaseInsensitive);
        } else if (m_searchField == QLatin1String("subsystem")) {
            found = e.subsystem.contains(word, Qt::CaseInsensitive) || e.category.contains(word, Qt::CaseInsensitive);
        } else if (m_searchField == QLatin1String("message")) {
            found = e.message.contains(word, Qt::CaseInsensitive);
        } else if (m_searchField == QLatin1String("pid")) {
            found = QString::number(e.pid) == word;
        } else {
            found = e.message.contains(word, Qt::CaseInsensitive) || e.process.contains(word, Qt::CaseInsensitive)
                || e.subsystem.contains(word, Qt::CaseInsensitive) || e.category.contains(word, Qt::CaseInsensitive)
                || QString::number(e.pid) == word;
        }
        if (!found) {
            return false;
        }
    }
    return true;
}

void Journal::refilter()
{
    beginResetModel();
    m_rows.clear();
    for (int i = 0; i < m_all.size(); ++i) {
        if (passes(m_all[i])) {
            m_rows << i;
        }
    }
    endResetModel();
    Q_EMIT countChanged();
}

void Journal::add(const QVector<Entry> &entries)
{
    if (entries.isEmpty()) {
        return;
    }
    if (m_all.size() + entries.size() > MostKept) {
        // The oldest go, a tenth at a time.
        const int drop = std::min<int>(m_all.size(), m_all.size() + entries.size() - MostKept + MostKept / 10);
        m_all.remove(0, drop);
        m_all += entries;
        refilter();
        Q_EMIT appended();
        return;
    }
    QVector<int> added;
    for (int i = 0; i < entries.size(); ++i) {
        if (passes(entries[i])) {
            added << m_all.size() + i;
        }
    }
    m_all += entries;
    if (!added.isEmpty()) {
        beginInsertRows({}, m_rows.size(), m_rows.size() + added.size() - 1);
        m_rows += added;
        endInsertRows();
    }
    Q_EMIT countChanged();
    Q_EMIT appended();
}

void Journal::setSource(const QString &source)
{
    if (source == m_source) {
        return;
    }
    setStreaming(false);
    if (m_boot) {
        sd_journal_close(m_boot);
        m_boot = nullptr;
    }
    m_source = source;
    beginResetModel();
    m_all.clear();
    m_rows.clear();
    endResetModel();
    Q_EMIT countChanged();
    Q_EMIT sourceChanged();
    if (source == QLatin1String("boot")) {
        loadBoot();
    }
}

void Journal::setStreaming(bool streaming)
{
    if (streaming == m_streaming || (streaming && m_source != QLatin1String("stream"))) {
        return;
    }
    m_streaming = streaming;
    if (streaming) {
        openStream();
    } else {
        closeStream();
    }
    Q_EMIT streamingChanged();
}

void Journal::openStream()
{
    if (sd_journal_open(&m_stream, SD_JOURNAL_LOCAL_ONLY) < 0) {
        m_stream = nullptr;
        return;
    }
    // From now on: what was written before Start is not shown, as Console's streaming.
    sd_journal_seek_tail(m_stream);
    sd_journal_previous(m_stream);
    const int fd = sd_journal_get_fd(m_stream);
    if (fd >= 0) {
        m_notifier = new QSocketNotifier(fd, QSocketNotifier::Read, this);
        connect(m_notifier, &QSocketNotifier::activated, this, &Journal::readStream);
    }
    // The journal's descriptor wakes for most changes; a slow look as well catches the rest.
    auto *timer = new QTimer(m_notifier ? static_cast<QObject *>(m_notifier) : this);
    timer->setObjectName(QStringLiteral("streamTimer"));
    connect(timer, &QTimer::timeout, this, &Journal::readStream);
    timer->start(1000);
}

void Journal::closeStream()
{
    delete m_notifier;
    m_notifier = nullptr;
    if (m_stream) {
        sd_journal_close(m_stream);
        m_stream = nullptr;
    }
    for (QObject *child : children()) {
        if (child->objectName() == QLatin1String("streamTimer")) {
            delete child;
        }
    }
}

void Journal::readStream()
{
    if (!m_stream) {
        return;
    }
    sd_journal_process(m_stream);
    QVector<Entry> entries;
    while (sd_journal_next(m_stream) > 0) {
        entries << read(m_stream);
    }
    add(entries);
}

void Journal::loadBoot()
{
    if (sd_journal_open(&m_boot, SD_JOURNAL_LOCAL_ONLY) < 0) {
        m_boot = nullptr;
        return;
    }
    // Every message since the computer started.
    sd_id128_t boot;
    if (sd_id128_get_boot(&boot) >= 0) {
        char text[SD_ID128_STRING_MAX];
        const QByteArray match = QByteArray("_BOOT_ID=") + sd_id128_to_string(boot, text);
        sd_journal_add_match(m_boot, match.constData(), 0);
    }
    sd_journal_seek_head(m_boot);
    m_loading = true;
    Q_EMIT loadingChanged();
    QTimer::singleShot(0, this, &Journal::loadMore);
}

void Journal::loadMore()
{
    if (!m_boot) {
        return;
    }
    QVector<Entry> entries;
    int r = 0;
    while (entries.size() < Batch && (r = sd_journal_next(m_boot)) > 0) {
        entries << read(m_boot);
    }
    add(entries);
    if (r > 0) {
        QTimer::singleShot(0, this, &Journal::loadMore);
    } else {
        m_loading = false;
        Q_EMIT loadingChanged();
    }
}

void Journal::setErrorsOnly(bool on)
{
    if (on == m_errorsOnly) {
        return;
    }
    m_errorsOnly = on;
    Q_EMIT filterChanged();
    refilter();
}

void Journal::setSearch(const QString &search)
{
    if (search == m_search) {
        return;
    }
    m_search = search;
    Q_EMIT filterChanged();
    refilter();
}

void Journal::setSearchField(const QString &field)
{
    if (field == m_searchField) {
        return;
    }
    m_searchField = field;
    Q_EMIT filterChanged();
    if (!m_search.isEmpty()) {
        refilter();
    }
}

void Journal::clear()
{
    beginResetModel();
    m_all.clear();
    m_rows.clear();
    endResetModel();
    Q_EMIT countChanged();
}

void Journal::reload()
{
    if (m_source == QLatin1String("boot")) {
        const QString source = m_source;
        m_source.clear();
        setSource(source);
    }
}

QVariantMap Journal::message(int row) const
{
    if (row < 0 || row >= m_rows.size()) {
        return {};
    }
    const Entry &e = m_all.at(m_rows.at(row));
    static const char *const Types[] = {"Fault", "Error", "Default", "Info", "Debug"};
    return {
        {QStringLiteral("process"), e.process},
        {QStringLiteral("pid"), e.pid},
        {QStringLiteral("subsystem"), e.subsystem},
        {QStringLiteral("category"), e.category},
        {QStringLiteral("executable"), e.executable},
        {QStringLiteral("message"), e.message},
        {QStringLiteral("type"), QString::fromLatin1(Types[e.type])},
        {QStringLiteral("timestamp"), QDateTime::fromMSecsSinceEpoch(e.usec / 1000).toString(QStringLiteral("yyyy-MM-dd ")) + timeText(e.usec)},
    };
}

QString Journal::text(const QVariantList &rows) const
{
    static const char *const Types[] = {"Fault", "Error", "Default", "Info", "Debug"};
    QStringList lines;
    auto line = [](const Entry &e) {
        return QStringLiteral("%1\t%2\t%3\t%4[%5]\t%6")
            .arg(QDateTime::fromMSecsSinceEpoch(e.usec / 1000).toString(QStringLiteral("yyyy-MM-dd")), timeText(e.usec),
                 QString::fromLatin1(Types[e.type]), e.process)
            .arg(e.pid)
            .arg(e.message);
    };
    if (rows.isEmpty()) {
        for (int index : m_rows) {
            lines << line(m_all.at(index));
        }
    } else {
        for (const QVariant &row : rows) {
            const int r = row.toInt();
            if (r >= 0 && r < m_rows.size()) {
                lines << line(m_all.at(m_rows.at(r)));
            }
        }
    }
    return lines.join(QLatin1Char('\n')) + QLatin1Char('\n');
}

bool Journal::saveText(const QUrl &file, const QString &text) const
{
    QFile out(file.toLocalFile());
    if (!out.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    return out.write(text.toUtf8()) >= 0;
}

QVariantList Journal::reports(const QString &kind) const
{
    QVariantList list;
    if (kind == QLatin1String("crash")) {
        sd_journal *journal = nullptr;
        if (sd_journal_open(&journal, SD_JOURNAL_LOCAL_ONLY) < 0) {
            return list;
        }
        sd_journal_add_match(journal, CoredumpMessage, 0);
        sd_journal_seek_tail(journal);
        while (list.size() < 500 && sd_journal_previous(journal) > 0) {
            char *cursor = nullptr;
            if (sd_journal_get_cursor(journal, &cursor) < 0) {
                continue;
            }
            uint64_t usec = 0;
            sd_journal_get_realtime_usec(journal, &usec);
            QString process = field(journal, "COREDUMP_COMM");
            const QString exe = field(journal, "COREDUMP_EXE");
            if (process.isEmpty()) {
                process = lastPart(exe);
            }
            list << QVariantMap{
                {QStringLiteral("id"), QString::fromUtf8(cursor)},
                {QStringLiteral("process"), process},
                {QStringLiteral("date"), QLocale().toString(QDateTime::fromMSecsSinceEpoch(qint64(usec) / 1000), QLocale::ShortFormat)},
                {QStringLiteral("kind"), field(journal, "COREDUMP_SIGNAL_NAME")},
            };
            free(cursor);
        }
        sd_journal_close(journal);
    } else if (kind == QLatin1String("log")) {
        const QFileInfoList files = QDir(ReportsFolder).entryInfoList(QDir::Files | QDir::Readable, QDir::Time);
        for (const QFileInfo &file : files) {
            list << QVariantMap{
                {QStringLiteral("id"), file.absoluteFilePath()},
                {QStringLiteral("process"), file.fileName()},
                {QStringLiteral("date"), QLocale().toString(file.lastModified(), QLocale::ShortFormat)},
                {QStringLiteral("kind"), QLocale().formattedDataSize(file.size())},
            };
        }
    }
    return list;
}

QString Journal::report(const QString &kind, const QString &id) const
{
    if (kind == QLatin1String("log")) {
        if (!id.startsWith(ReportsFolder + QLatin1Char('/'))) {
            return {};
        }
        QFile file(id);
        if (!file.open(QIODevice::ReadOnly)) {
            return QStringLiteral("The report can't be read.");
        }
        // The first two megabytes: more is more than anyone reads in a window.
        QString text = QString::fromUtf8(file.read(2 * 1024 * 1024));
        if (!file.atEnd()) {
            text += QStringLiteral("\n…");
        }
        return text;
    }
    sd_journal *journal = nullptr;
    if (sd_journal_open(&journal, SD_JOURNAL_LOCAL_ONLY) < 0) {
        return {};
    }
    QString text;
    if (sd_journal_seek_cursor(journal, id.toUtf8().constData()) >= 0 && sd_journal_next(journal) > 0) {
        // The report systemd-coredump wrote: what crashed, how, and where each thread was.
        const QStringList heading = {
            QStringLiteral("Process:         %1 [%2]").arg(field(journal, "COREDUMP_COMM"), field(journal, "COREDUMP_PID")),
            QStringLiteral("Path:            %1").arg(field(journal, "COREDUMP_EXE")),
            QStringLiteral("Command:         %1").arg(field(journal, "COREDUMP_CMDLINE")),
            QStringLiteral("User:            %1").arg(field(journal, "COREDUMP_UID")),
            QStringLiteral("Signal:          %1 (%2)").arg(field(journal, "COREDUMP_SIGNAL_NAME"), field(journal, "COREDUMP_SIGNAL")),
            QStringLiteral("Unit:            %1").arg(field(journal, "COREDUMP_USER_UNIT").isEmpty() ? field(journal, "COREDUMP_UNIT") : field(journal, "COREDUMP_USER_UNIT")),
            QStringLiteral("Package:         %1").arg(field(journal, "COREDUMP_PACKAGE_NAME") + QLatin1Char(' ') + field(journal, "COREDUMP_PACKAGE_VERSION")),
        };
        text = heading.join(QLatin1Char('\n')) + QStringLiteral("\n\n") + field(journal, "MESSAGE");
    }
    sd_journal_close(journal);
    return text;
}
