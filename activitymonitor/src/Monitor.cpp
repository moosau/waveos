#include "Monitor.h"

#include <KService>

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHostAddress>
#include <QLocale>
#include <QProcess>
#include <QRegularExpression>

#include <algorithm>
#include <cerrno>
#include <csignal>
#include <cstring>
#include <functional>
#include <pwd.h>
#include <sys/types.h>
#include <unistd.h>

namespace
{
// How many samples the graphs keep: more than the widest graph has points for.
constexpr int HistoryLength = 150;

QByteArray readAll(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return file.readAll();
}

// "Key:   value kB" lines (/proc/meminfo, /proc/<pid>/status), as numbers; a size in kB is
// given in bytes.
QHash<QByteArray, quint64> fields(const QByteArray &text)
{
    QHash<QByteArray, quint64> result;
    for (const QByteArray &line : text.split('\n')) {
        const int colon = line.indexOf(':');
        if (colon <= 0) {
            continue;
        }
        const QList<QByteArray> parts = line.mid(colon + 1).simplified().split(' ');
        bool ok = false;
        quint64 value = parts.value(0).toULongLong(&ok);
        if (!ok) {
            continue;
        }
        if (parts.value(1) == "kB") {
            value *= 1024;
        }
        result.insert(line.left(colon), value);
    }
    return result;
}

// The uid on a status file's Uid: line (its real uid).
uint uidOf(const QByteArray &status)
{
    const int at = status.indexOf("\nUid:");
    if (at < 0) {
        return 0;
    }
    return status.mid(at + 5, 32).simplified().split(' ').value(0).toUInt();
}

// The unit a process runs in, from its cgroup ("app-org.kde.konsole-1234.scope"), or "".
QString unitOf(int pid)
{
    const QByteArray text = readAll(QStringLiteral("/proc/%1/cgroup").arg(pid));
    const int slash = text.lastIndexOf('/');
    if (slash < 0) {
        return {};
    }
    return QString::fromUtf8(text.mid(slash + 1)).trimmed();
}

// The launcher entry an app's unit was started for, as systemd's naming of apps has it:
// app[-<launcher>]-<id>[@<random>].service, or app[-<launcher>]-<id>-<random>.scope, with
// the id's dashes escaped. Every way of reading it is tried, longest first.
QStringList desktopIdsOf(const QString &unit)
{
    if (!unit.startsWith(QLatin1String("app-"))) {
        return {};
    }
    QString name = unit.mid(4);
    if (name.endsWith(QLatin1String(".service"))) {
        name.chop(8);
        const int at = name.indexOf(QLatin1Char('@'));
        if (at >= 0) {
            name.truncate(at);
        }
    } else if (name.endsWith(QLatin1String(".scope"))) {
        name.chop(6);
        const int dash = name.lastIndexOf(QLatin1Char('-'));
        if (dash > 0) {
            name.truncate(dash);
        }
    } else {
        return {};
    }
    QStringList ids;
    QString rest = name;
    while (!rest.isEmpty()) {
        ids << QString(rest).replace(QLatin1String("\\x2d"), QLatin1String("-"));
        const int dash = rest.indexOf(QLatin1Char('-'));
        if (dash < 0) {
            break;
        }
        rest = rest.mid(dash + 1);
    }
    return ids;
}

// The launcher entries of the apps, by the program each starts, for apps that were not
// started in a unit of their own: what is listed in the launcher first.
const QHash<QString, KService::Ptr> &appsByProgram()
{
    static QHash<QString, KService::Ptr> programs = [] {
        QHash<QString, KService::Ptr> found;
        const KService::List services = KService::allServices();
        for (const KService::Ptr &service : services) {
            if (!service->isApplication()) {
                continue;
            }
            const QString program = QFileInfo(service->exec().section(QLatin1Char(' '), 0, 0)).fileName();
            if (program.isEmpty() || program == QLatin1String("env") || program.contains(QLatin1Char('='))) {
                continue;
            }
            if (!found.contains(program) || (found[program]->noDisplay() && !service->noDisplay())) {
                found.insert(program, service);
            }
        }
        return found;
    }();
    return programs;
}

// A table cell's value for a sortable role, as one comparable thing.
double numberFor(const QVariant &value)
{
    return value.typeId() == QMetaType::Bool ? (value.toBool() ? 1 : 0) : value.toDouble();
}

QString address(const QByteArray &hex, bool six)
{
    const QList<QByteArray> parts = hex.split(':');
    if (parts.size() != 2) {
        return {};
    }
    const QByteArray host = QByteArray::fromHex(parts[0]);
    const int port = parts[1].toInt(nullptr, 16);
    QHostAddress where;
    if (!six && host.size() == 4) {
        // The kernel writes the address as a number in the machine's (little-endian) order.
        where.setAddress(QStringLiteral("%1.%2.%3.%4").arg(quint8(host[3])).arg(quint8(host[2])).arg(quint8(host[1])).arg(quint8(host[0])));
    } else if (six && host.size() == 16) {
        // Four words, each in the machine's order.
        QByteArray ordered(16, 0);
        for (int word = 0; word < 4; ++word) {
            for (int byte = 0; byte < 4; ++byte) {
                ordered[word * 4 + byte] = host[word * 4 + 3 - byte];
            }
        }
        where.setAddress(reinterpret_cast<const quint8 *>(ordered.constData()));
        // An IPv4 address carried as IPv6 (::ffff:a.b.c.d) is written as the IPv4 one.
        bool four = false;
        const quint32 ip = where.toIPv4Address(&four);
        if (four) {
            where = QHostAddress(ip);
        }
    }
    const QString text = where.isNull() ? QStringLiteral("*") : where.toString();
    return (six && !text.contains(QLatin1Char('.')) ? QLatin1Char('[') + text + QLatin1Char(']') : text) + QLatin1Char(':')
        + (port ? QString::number(port) : QStringLiteral("*"));
}

const char *const TcpStates[] = {"", "ESTABLISHED", "SYN_SENT", "SYN_RECV", "FIN_WAIT1", "FIN_WAIT2", "TIME_WAIT",
                                 "CLOSE", "CLOSE_WAIT", "LAST_ACK", "LISTEN", "CLOSING"};
}

Monitor::Monitor(QObject *parent)
    : QAbstractListModel(parent)
{
    m_ticksPerSecond = sysconf(_SC_CLK_TCK);
    m_pageSize = sysconf(_SC_PAGESIZE);
    m_uid = getuid();
    m_clock.start();

    // Each process's network traffic: libksysguard's helper, which may watch the network
    // (it is installed with that capability), says every second how many bytes each process
    // received and sent; they are added up here from when the window opened.
    m_network = new QProcess(this);
    connect(m_network, &QProcess::readyReadStandardOutput, this, &Monitor::readNetworkHelper);
    m_network->start(QStringLiteral(KSYSGUARD_NETWORK_HELPER), QStringList());

    // Normally: every 5 seconds.
    m_timer.setInterval(5000);
    connect(&m_timer, &QTimer::timeout, this, &Monitor::sample);
    m_timer.start();
    // A first look at once, and a second a moment later, so the percentages (which need
    // two looks) are there as the window opens.
    sample();
    QTimer::singleShot(1000, this, &Monitor::sample);
}

Monitor::~Monitor()
{
    m_network->kill();
    m_network->waitForFinished(1000);
}

int Monitor::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

QHash<int, QByteArray> Monitor::roleNames() const
{
    return {
        {NameRole, "name"}, {IconRole, "icon"}, {PidRole, "pid"}, {PpidRole, "ppid"}, {UserRole, "user"},
        {CpuRole, "cpu"}, {CpuTimeRole, "cpuTime"}, {ThreadsRole, "threads"}, {WakeupsRole, "wakeups"},
        {MemoryRole, "memory"}, {CompressedRole, "compressed"}, {EnergyRole, "energy"},
        {PreventingSleepRole, "preventingSleep"}, {BytesReadRole, "bytesRead"}, {BytesWrittenRole, "bytesWritten"},
        {SentRole, "sent"}, {ReceivedRole, "received"}, {DepthRole, "depth"}, {AppRole, "app"},
    };
}

QVariant Monitor::value(const Process &p, int role) const
{
    switch (role) {
    case NameRole: return p.name;
    case IconRole: return p.icon;
    case PidRole: return p.pid;
    case PpidRole: return p.ppid;
    case UserRole: return p.user;
    case CpuRole: return p.cpu;
    case CpuTimeRole: return p.cpuTime;
    case ThreadsRole: return p.threads;
    case WakeupsRole: return p.wakeups;
    case MemoryRole: return p.memory;
    case CompressedRole: return p.compressed;
    case EnergyRole: return p.energy;
    case PreventingSleepRole: return p.preventingSleep;
    case BytesReadRole: return p.bytesRead;
    case BytesWrittenRole: return p.bytesWritten;
    case SentRole: return p.sent;
    case ReceivedRole: return p.received;
    case DepthRole: return p.depth;
    case AppRole: return p.app;
    }
    return {};
}

QVariant Monitor::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_rows.size()) {
        return {};
    }
    return value(m_rows.at(index.row()), role);
}

void Monitor::setFilter(int filter)
{
    if (filter == m_filter) {
        return;
    }
    m_filter = filter;
    Q_EMIT filterChanged();
    applyView();
}

void Monitor::setSortKey(const QString &key)
{
    if (key == m_sortKey) {
        return;
    }
    m_sortKey = key;
    Q_EMIT sortChanged();
    applyView();
}

void Monitor::setSortDescending(bool descending)
{
    if (descending == m_descending) {
        return;
    }
    m_descending = descending;
    Q_EMIT sortChanged();
    applyView();
}

void Monitor::setSearch(const QString &search)
{
    if (search == m_search) {
        return;
    }
    m_search = search;
    Q_EMIT searchChanged();
    applyView();
}

void Monitor::setInterval(int interval)
{
    if (interval == m_timer.interval() || interval < 500) {
        return;
    }
    m_timer.setInterval(interval);
    Q_EMIT intervalChanged();
}

QVariantList Monitor::kept() const
{
    QVariantList list;
    for (int pid : m_kept) {
        list << pid;
    }
    return list;
}

void Monitor::setKept(const QVariantList &pids)
{
    m_kept.clear();
    for (const QVariant &pid : pids) {
        m_kept.insert(pid.toInt());
    }
    Q_EMIT filterChanged();
    if (m_filter == SelectedProcesses) {
        applyView();
    }
}

void Monitor::refresh()
{
    sample();
}

int Monitor::rowOf(int pid) const
{
    for (int i = 0; i < m_rows.size(); ++i) {
        if (m_rows[i].pid == pid) {
            return i;
        }
    }
    return -1;
}

bool Monitor::ownProcess(int pid) const
{
    for (const Process &p : m_all) {
        if (p.pid == pid) {
            return p.uid == m_uid && !p.kernel;
        }
    }
    return false;
}

void Monitor::sample()
{
    const qint64 now = m_clock.elapsed();
    const double seconds = m_lastSample < 0 ? 0 : (now - m_lastSample) / 1000.0;
    m_lastSample = now;
    if (--m_inhibitorCountdown <= 0) {
        readInhibitors();
        m_inhibitorCountdown = 3;
    }
    readProcesses(seconds);
    readSystem(seconds);
    applyView();
    Q_EMIT updated();
}

QString Monitor::appFor(int pid, const QString &exe, const QString &name, QString *icon) const
{
    Q_UNUSED(name);
    const QString unit = unitOf(pid);
    const QString key = unit + QLatin1Char('|') + exe;
    auto cached = m_apps.constFind(key);
    if (cached != m_apps.constEnd()) {
        *icon = cached->second;
        return cached->first;
    }
    KService::Ptr service;
    for (const QString &id : desktopIdsOf(unit)) {
        service = KService::serviceByDesktopName(id);
        if (!service) {
            service = KService::serviceByStorageId(id);
        }
        if (service) {
            break;
        }
    }
    if (!service && !exe.isEmpty()) {
        service = appsByProgram().value(exe);
    }
    QPair<QString, QString> found;
    // An entry kept out of the launcher (a notifier, a service) names no app anyone opened.
    if (service && !service->name().isEmpty() && !service->noDisplay()) {
        found = {service->name(), service->icon()};
    }
    m_apps.insert(key, found);
    *icon = found.second;
    return found.first;
}

void Monitor::readProcesses(double seconds)
{
    QList<Process> all;
    QHash<int, Previous> previous;
    Process kernel;
    kernel.pid = 0;
    kernel.name = QStringLiteral("kernel_task");
    kernel.user = QStringLiteral("root");
    kernel.kernel = true;
    quint64 kernelTicks = 0;
    quint64 kernelTicksBefore = 0;
    // The program each process runs and the unit it is in, to tell an app's own process
    // from those it started.
    QHash<int, QString> programs;
    QHash<int, QString> units;

    const QStringList entries = QDir(QStringLiteral("/proc")).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &entry : entries) {
        bool numeric = false;
        const int pid = entry.toInt(&numeric);
        if (!numeric) {
            continue;
        }
        const QByteArray stat = readAll(QStringLiteral("/proc/%1/stat").arg(pid));
        const int open = stat.indexOf('(');
        const int close = stat.lastIndexOf(')');
        if (open < 0 || close < open) {
            continue;
        }
        Process p;
        p.pid = pid;
        p.name = QString::fromUtf8(stat.mid(open + 1, close - open - 1));
        // The fields after the name, from the state (field 3) on.
        const QList<QByteArray> f = stat.mid(close + 2).split(' ');
        if (f.size() < 20) {
            continue;
        }
        p.state = f[0].isEmpty() ? 'S' : f[0][0];
        p.ppid = f[1].toInt();
        const quint64 ticks = f[11].toULongLong() + f[12].toULongLong();
        p.threads = f[17].toInt();
        const quint64 started = f[19].toULongLong();
        const quint64 flags = f[6].toULongLong();
        // Kernel threads (PF_KTHREAD) are counted together as the kernel's own.
        p.kernel = (flags & 0x00200000) || pid == 2 || p.ppid == 2;

        Previous now;
        now.ticks = ticks;
        now.started = started;
        const Previous before = m_previous.value(pid);
        const bool known = m_previous.contains(pid) && before.started == started;
        if (p.kernel) {
            kernel.threads += 1;
            kernelTicks += ticks;
            kernelTicksBefore += known ? before.ticks : ticks;
            previous.insert(pid, now);
            continue;
        }

        const QByteArray status = readAll(QStringLiteral("/proc/%1/status").arg(pid));
        const auto s = fields(status);
        p.uid = uidOf(status);
        now.switches = s.value("voluntary_ctxt_switches");
        previous.insert(pid, now);

        p.cpuTime = double(ticks) / m_ticksPerSecond;
        if (known && seconds > 0) {
            p.cpu = 100.0 * double(ticks - before.ticks) / m_ticksPerSecond / seconds;
            // Each time it went to sleep of its own accord and was woken again.
            p.wakeups = double(now.switches - before.switches);
        }
        // Its own memory in RAM (what it alone holds), and what of it has been put out to
        // swap (on zram or zswap, compressed).
        p.memory = s.value("RssAnon") + s.value("RssShmem");
        p.compressed = s.value("VmSwap");
        // An estimate, like an energy impact figure: processor time, and each wake up
        // counted as a little more (a sleeping processor woken costs power).
        p.energy = p.cpu + (seconds > 0 ? 0.1 * p.wakeups / seconds : 0);
        p.preventingSleep = m_inhibitors.contains(pid);

        // What it read from and wrote to the disks: its own processes' only, the
        // others' being the administrator's to read.
        const auto io = fields(readAll(QStringLiteral("/proc/%1/io").arg(pid)));
        if (io.contains("read_bytes")) {
            p.bytesRead = io.value("read_bytes");
            p.bytesWritten = io.value("write_bytes") - std::min(io.value("write_bytes"), io.value("cancelled_write_bytes"));
        }
        p.sent = m_sent.value(pid);
        p.received = m_received.value(pid);

        // The full name where the kernel cuts it at 15 letters.
        const QFileInfo exe(QFile::symLinkTarget(QStringLiteral("/proc/%1/exe").arg(pid)));
        QString program = exe.fileName();
        const QByteArray cmdline = readAll(QStringLiteral("/proc/%1/cmdline").arg(pid));
        const QString first = QFileInfo(QString::fromUtf8(cmdline.left(cmdline.indexOf('\0')))).fileName();
        if (program.isEmpty()) {
            program = first;
        }
        if (p.name.size() >= 15) {
            if (first.startsWith(p.name)) {
                p.name = first;
            } else if (program.startsWith(p.name)) {
                p.name = program;
            }
        }
        programs.insert(pid, program);
        units.insert(pid, unitOf(pid));

        if (!m_users.contains(p.uid)) {
            const passwd *pw = getpwuid(p.uid);
            m_users.insert(p.uid, pw ? QString::fromLocal8Bit(pw->pw_name) : QString::number(p.uid));
        }
        p.user = m_users.value(p.uid);
        all << p;
    }

    // An app's own process shows the app's name and icon: the first
    // of its unit (its parent is in another), or a program an app's launcher entry starts
    // (its parent runs another program).
    for (Process &p : all) {
        const QString unit = units.value(p.pid);
        const bool ownUnit = unit.startsWith(QLatin1String("app-")) && units.value(p.ppid) != unit;
        const bool ownProgram = programs.value(p.ppid) != programs.value(p.pid);
        if (!ownUnit && !ownProgram) {
            continue;
        }
        QString icon;
        const QString app = appFor(p.pid, programs.value(p.pid), p.name, &icon);
        if (!app.isEmpty() && (ownUnit || appsByProgram().contains(programs.value(p.pid)))) {
            p.name = app;
            p.icon = icon;
            p.app = true;
        }
    }

    kernel.cpuTime = double(kernelTicks) / m_ticksPerSecond;
    if (seconds > 0) {
        kernel.cpu = 100.0 * double(kernelTicks - std::min(kernelTicks, kernelTicksBefore)) / m_ticksPerSecond / seconds;
        kernel.energy = kernel.cpu;
    }
    all.prepend(kernel);

    m_all = all;
    m_previous = previous;
    // The network's totals of processes that have gone are dropped with them.
    for (auto it = m_sent.begin(); it != m_sent.end();) {
        it = previous.contains(it.key()) ? std::next(it) : m_sent.erase(it);
    }
    for (auto it = m_received.begin(); it != m_received.end();) {
        it = previous.contains(it.key()) ? std::next(it) : m_received.erase(it);
    }
}

void Monitor::readNetworkHelper()
{
    // Lines of "hh:mm:ss|PID|<pid>|IN|<bytes>|OUT|<bytes>", one for each process that used
    // the network in the second; a line with only the time when none did.
    while (m_network->canReadLine()) {
        const QList<QByteArray> parts = m_network->readLine().trimmed().split('|');
        if (parts.size() < 7 || parts[1] != "PID") {
            continue;
        }
        const int pid = parts[2].toInt();
        if (pid <= 0) {
            continue;
        }
        m_received[pid] += parts[4].toDouble();
        m_sent[pid] += parts[6].toDouble();
    }
}

void Monitor::readInhibitors()
{
    // The processes keeping the computer awake: those holding logind's sleep or idle
    // inhibitors, in block mode.
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.login1"), QStringLiteral("/org/freedesktop/login1"),
                                                       QStringLiteral("org.freedesktop.login1.Manager"), QStringLiteral("ListInhibitors"));
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        const QDBusMessage reply = watcher->reply();
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
            return;
        }
        QSet<int> pids;
        const QDBusArgument list = reply.arguments().first().value<QDBusArgument>();
        list.beginArray();
        while (!list.atEnd()) {
            QString what, who, why, mode;
            uint uid = 0, pid = 0;
            list.beginStructure();
            list >> what >> who >> why >> mode >> uid >> pid;
            list.endStructure();
            if (mode == QLatin1String("block") && (what.contains(QLatin1String("sleep")) || what.contains(QLatin1String("idle")))) {
                pids.insert(int(pid));
            }
        }
        list.endArray();
        m_inhibitors = pids;
    });
}

void Monitor::push(const QString &series, double value)
{
    QVariantList list = m_history.value(series).toList();
    list << value;
    while (list.size() > HistoryLength) {
        list.removeFirst();
    }
    m_history.insert(series, list);
}

void Monitor::readSystem(double seconds)
{
    QVariantMap stats;

    // The processors: /proc/stat's first line, all of them together.
    const QByteArray stat = readAll(QStringLiteral("/proc/stat"));
    QList<quint64> ticks;
    for (const QByteArray &part : stat.left(stat.indexOf('\n')).simplified().split(' ').mid(1)) {
        ticks << part.toULongLong();
    }
    while (ticks.size() < 8) {
        ticks << 0;
    }
    double system = 0, user = 0, idle = 100;
    if (m_cpuTicks.size() == ticks.size()) {
        QList<double> d;
        double total = 0;
        for (int i = 0; i < ticks.size(); ++i) {
            d << double(ticks[i] - std::min(ticks[i], m_cpuTicks[i]));
            total += i < 8 ? d.last() : 0;
        }
        if (total > 0) {
            user = 100 * (d[0] + d[1]) / total;
            system = 100 * (d[2] + d[5] + d[6] + d[7]) / total;
            idle = std::max(0.0, 100 - user - system);
        }
    }
    m_cpuTicks = ticks;
    stats.insert(QStringLiteral("cpuSystem"), system);
    stats.insert(QStringLiteral("cpuUser"), user);
    stats.insert(QStringLiteral("cpuIdle"), idle);
    int threads = 0;
    double energy = 0;
    for (const Process &p : std::as_const(m_all)) {
        threads += p.threads;
        energy += p.energy;
    }
    stats.insert(QStringLiteral("threads"), threads);
    stats.insert(QStringLiteral("processes"), m_all.size());
    stats.insert(QStringLiteral("energy"), energy);
    if (seconds > 0) {
        push(QStringLiteral("cpuSystem"), system);
        push(QStringLiteral("cpuUser"), user);
        push(QStringLiteral("energy"), energy);
    }

    // Memory categories: App Memory is what programs hold of their own,
    // Wired what the kernel holds and cannot give up, Cached Files the files kept in
    // memory, Compressed what zswap holds.
    const auto mem = fields(readAll(QStringLiteral("/proc/meminfo")));
    const double physical = mem.value("MemTotal");
    const double used = physical - mem.value("MemAvailable");
    stats.insert(QStringLiteral("physicalMemory"), physical);
    stats.insert(QStringLiteral("memoryUsed"), used);
    stats.insert(QStringLiteral("cachedFiles"), double(mem.value("Cached") + mem.value("Buffers")));
    stats.insert(QStringLiteral("swapUsed"), double(mem.value("SwapTotal") - mem.value("SwapFree")));
    stats.insert(QStringLiteral("appMemory"), double(mem.value("AnonPages")));
    stats.insert(QStringLiteral("wiredMemory"), double(mem.value("SUnreclaim") + mem.value("KernelStack") + mem.value("PageTables")));
    stats.insert(QStringLiteral("compressedMemory"), double(mem.value("Zswap")));
    // Memory pressure: how full memory is, and how much the computer has had to wait for
    // memory lately (the kernel's pressure stall figures), which colour the graph: green
    // while nothing waits, yellow, then red.
    double stalled = 0;
    const QByteArray pressure = readAll(QStringLiteral("/proc/pressure/memory"));
    const QRegularExpressionMatch some = QRegularExpression(QStringLiteral("some avg10=([0-9.]+)")).match(QString::fromLatin1(pressure));
    if (some.hasMatch()) {
        stalled = some.captured(1).toDouble();
    }
    const double level = stalled >= 30 ? 2 : stalled >= 5 ? 1 : 0;
    stats.insert(QStringLiteral("pressureLevel"), level);
    if (seconds > 0) {
        push(QStringLiteral("memoryPressure"), physical > 0 ? std::clamp(used / physical * 100 * 0.5 + stalled, 0.0, 100.0) : 0);
        push(QStringLiteral("memoryPressureLevel"), level);
    }

    // The disks (whole disks, not their partitions): every read and write, and the bytes.
    quint64 reads = 0, writes = 0, readBytes = 0, writeBytes = 0;
    for (const QByteArray &line : readAll(QStringLiteral("/proc/diskstats")).split('\n')) {
        const QList<QByteArray> f = line.simplified().split(' ');
        if (f.size() < 14) {
            continue;
        }
        const QString name = QString::fromLatin1(f[2]);
        if (!QFile::exists(QStringLiteral("/sys/block/%1/device").arg(name))) {
            continue;
        }
        reads += f[3].toULongLong();
        readBytes += f[5].toULongLong() * 512;
        writes += f[7].toULongLong();
        writeBytes += f[9].toULongLong() * 512;
    }
    // The network, every interface but the loopback.
    quint64 inPackets = 0, outPackets = 0, inBytes = 0, outBytes = 0;
    for (const QByteArray &line : readAll(QStringLiteral("/proc/net/dev")).split('\n')) {
        const int colon = line.indexOf(':');
        if (colon < 0 || line.left(colon).trimmed() == "lo") {
            continue;
        }
        const QList<QByteArray> f = line.mid(colon + 1).simplified().split(' ');
        if (f.size() < 10) {
            continue;
        }
        inBytes += f[0].toULongLong();
        inPackets += f[1].toULongLong();
        outBytes += f[8].toULongLong();
        outPackets += f[9].toULongLong();
    }
    auto rate = [seconds, this](quint64 now, quint64 before) {
        return m_haveCounters && seconds > 0 ? double(now - std::min(now, before)) / seconds : 0.0;
    };
    const double readsRate = rate(reads, m_diskReads), writesRate = rate(writes, m_diskWrites);
    const double readBytesRate = rate(readBytes, m_diskReadBytes), writeBytesRate = rate(writeBytes, m_diskWriteBytes);
    const double inPacketsRate = rate(inPackets, m_netInPackets), outPacketsRate = rate(outPackets, m_netOutPackets);
    const double inBytesRate = rate(inBytes, m_netInBytes), outBytesRate = rate(outBytes, m_netOutBytes);
    stats.insert(QStringLiteral("diskReads"), double(reads));
    stats.insert(QStringLiteral("diskWrites"), double(writes));
    stats.insert(QStringLiteral("diskReadsRate"), readsRate);
    stats.insert(QStringLiteral("diskWritesRate"), writesRate);
    stats.insert(QStringLiteral("diskReadBytes"), double(readBytes));
    stats.insert(QStringLiteral("diskWriteBytes"), double(writeBytes));
    stats.insert(QStringLiteral("diskReadBytesRate"), readBytesRate);
    stats.insert(QStringLiteral("diskWriteBytesRate"), writeBytesRate);
    stats.insert(QStringLiteral("netInPackets"), double(inPackets));
    stats.insert(QStringLiteral("netOutPackets"), double(outPackets));
    stats.insert(QStringLiteral("netInPacketsRate"), inPacketsRate);
    stats.insert(QStringLiteral("netOutPacketsRate"), outPacketsRate);
    stats.insert(QStringLiteral("netInBytes"), double(inBytes));
    stats.insert(QStringLiteral("netOutBytes"), double(outBytes));
    stats.insert(QStringLiteral("netInBytesRate"), inBytesRate);
    stats.insert(QStringLiteral("netOutBytesRate"), outBytesRate);
    if (m_haveCounters && seconds > 0) {
        push(QStringLiteral("diskReads"), readsRate);
        push(QStringLiteral("diskWrites"), writesRate);
        push(QStringLiteral("diskReadBytes"), readBytesRate);
        push(QStringLiteral("diskWriteBytes"), writeBytesRate);
        push(QStringLiteral("netInPackets"), inPacketsRate);
        push(QStringLiteral("netOutPackets"), outPacketsRate);
        push(QStringLiteral("netInBytes"), inBytesRate);
        push(QStringLiteral("netOutBytes"), outBytesRate);
    }
    m_diskReads = reads;
    m_diskWrites = writes;
    m_diskReadBytes = readBytes;
    m_diskWriteBytes = writeBytes;
    m_netInPackets = inPackets;
    m_netOutPackets = outPackets;
    m_netInBytes = inBytes;
    m_netOutBytes = outBytes;
    m_haveCounters = true;

    // The battery, where there is one.
    const QDir supplies(QStringLiteral("/sys/class/power_supply"));
    for (const QString &supply : supplies.entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::System)) {
        const QString base = supplies.filePath(supply) + QLatin1Char('/');
        if (readAll(base + QStringLiteral("type")).trimmed() != "Battery") {
            continue;
        }
        const double charge = readAll(base + QStringLiteral("capacity")).trimmed().toDouble();
        const QByteArray state = readAll(base + QStringLiteral("status")).trimmed();
        double now = readAll(base + QStringLiteral("energy_now")).trimmed().toDouble();
        double full = readAll(base + QStringLiteral("energy_full")).trimmed().toDouble();
        double power = readAll(base + QStringLiteral("power_now")).trimmed().toDouble();
        if (now <= 0) {
            now = readAll(base + QStringLiteral("charge_now")).trimmed().toDouble();
            full = readAll(base + QStringLiteral("charge_full")).trimmed().toDouble();
            power = readAll(base + QStringLiteral("current_now")).trimmed().toDouble();
        }
        stats.insert(QStringLiteral("battery"), true);
        stats.insert(QStringLiteral("batteryCharge"), charge);
        stats.insert(QStringLiteral("batteryCharging"), state == "Charging");
        stats.insert(QStringLiteral("batteryState"), QString::fromLatin1(state));
        double hours = -1;
        if (power > 0 && state == "Discharging") {
            hours = now / power;
        } else if (power > 0 && state == "Charging") {
            hours = (full - now) / power;
        }
        stats.insert(QStringLiteral("batteryHours"), hours);
        if (seconds > 0) {
            push(QStringLiteral("battery"), charge);
        }
        break;
    }
    m_stats = stats;
}

bool Monitor::listed(const Process &p) const
{
    switch (m_filter) {
    case MyProcesses:
        if (p.uid != m_uid || p.kernel) {
            return false;
        }
        break;
    case SystemProcesses:
        // Those of root and of the system's own accounts.
        if (!(p.kernel || p.uid < 1000 || p.uid == 65534)) {
            return false;
        }
        break;
    case OtherUserProcesses:
        if (p.uid == m_uid || p.kernel) {
            return false;
        }
        break;
    case ActiveProcesses:
        if (p.cpu <= 0 && p.state != 'R') {
            return false;
        }
        break;
    case InactiveProcesses:
        if (p.cpu > 0 || p.state == 'R') {
            return false;
        }
        break;
    case WindowedProcesses:
        if (!p.app) {
            return false;
        }
        break;
    case SelectedProcesses:
        if (!m_kept.contains(p.pid)) {
            return false;
        }
        break;
    default:
        break;
    }
    if (!m_search.isEmpty()) {
        return p.name.contains(m_search, Qt::CaseInsensitive) || p.user.contains(m_search, Qt::CaseInsensitive)
            || QString::number(p.pid) == m_search;
    }
    return true;
}

void Monitor::applyView()
{
    const QHash<int, QByteArray> roles = roleNames();
    const int role = roles.key(m_sortKey.toUtf8(), CpuRole);
    const bool descending = m_descending;
    auto before = [this, role, descending](const Process &a, const Process &b) {
        const QVariant va = value(a, role);
        const QVariant vb = value(b, role);
        int order;
        if (va.typeId() == QMetaType::QString) {
            order = QString::localeAwareCompare(va.toString(), vb.toString());
        } else {
            const double na = numberFor(va), nb = numberFor(vb);
            order = na < nb ? -1 : na > nb ? 1 : 0;
        }
        if (order == 0) {
            return a.pid < b.pid;
        }
        return descending ? order > 0 : order < 0;
    };

    QList<Process> rows;
    for (const Process &p : std::as_const(m_all)) {
        if (listed(p)) {
            rows << p;
        }
    }
    std::stable_sort(rows.begin(), rows.end(), before);

    if (m_filter == AllHierarchically && m_search.isEmpty()) {
        // Each process under its parent, the children in the order sorted.
        QHash<int, QList<int>> children;
        QSet<int> present;
        for (const Process &p : std::as_const(rows)) {
            present.insert(p.pid);
        }
        QList<int> roots;
        for (int i = 0; i < rows.size(); ++i) {
            const Process &p = rows[i];
            if (p.pid != 0 && p.ppid != p.pid && present.contains(p.ppid)) {
                children[p.ppid] << i;
            } else {
                roots << i;
            }
        }
        QList<Process> tree;
        std::function<void(int, int)> add = [&](int index, int depth) {
            Process p = rows[index];
            p.depth = depth;
            tree << p;
            for (int child : children.value(p.pid)) {
                add(child, depth + 1);
            }
        };
        for (int root : std::as_const(roots)) {
            add(root, 0);
        }
        rows = tree;
    }

    // The rows are changed in place, and only those beyond the old count are added or
    // taken away, so the table keeps where it was scrolled to.
    const int oldCount = m_rows.size();
    const int newCount = rows.size();
    if (newCount < oldCount) {
        beginRemoveRows({}, newCount, oldCount - 1);
        m_rows = rows;
        endRemoveRows();
    } else if (newCount > oldCount) {
        beginInsertRows({}, oldCount, newCount - 1);
        m_rows = rows;
        endInsertRows();
    } else {
        m_rows = rows;
    }
    const int changed = std::min(oldCount, newCount);
    if (changed > 0) {
        Q_EMIT dataChanged(index(0), index(changed - 1));
    }
}

QString Monitor::signal(int pid, int number)
{
    if (pid <= 1) {
        return QStringLiteral("This process can't be quit.");
    }
    if (ownProcess(pid)) {
        if (::kill(pid, number) != 0) {
            return QString::fromLocal8Bit(strerror(errno));
        }
        QTimer::singleShot(300, this, &Monitor::sample);
        return {};
    }
    // Another user's: as the administrator, through polkit, which asks for the password.
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process, pid](int code) {
        process->deleteLater();
        // 126: the password was not given (the dialog cancelled); nothing to say.
        if (code != 0 && code != 126 && code != 127) {
            const QString error = QString::fromLocal8Bit(process->readAllStandardError()).trimmed();
            Q_EMIT signalFailed(pid, error.isEmpty() ? QStringLiteral("The process could not be signalled.") : error);
        }
        sample();
    });
    process->start(QStringLiteral("pkexec"), {QStringLiteral("/usr/bin/kill"), QStringLiteral("-s"), QString::number(number), QString::number(pid)});
    return {};
}

QVariantMap Monitor::inspect(int pid) const
{
    QVariantMap info;
    const Process *found = nullptr;
    for (const Process &p : m_all) {
        if (p.pid == pid) {
            found = &p;
            break;
        }
    }
    if (!found) {
        return info;
    }
    const Process &p = *found;
    info.insert(QStringLiteral("name"), p.name);
    info.insert(QStringLiteral("icon"), p.icon);
    info.insert(QStringLiteral("pid"), p.pid);
    info.insert(QStringLiteral("user"), QStringLiteral("%1 (%2)").arg(p.user).arg(p.uid));
    info.insert(QStringLiteral("cpu"), p.cpu);
    info.insert(QStringLiteral("own"), p.uid == m_uid && !p.kernel);
    QString parent = QStringLiteral("—");
    for (const Process &q : m_all) {
        if (q.pid == p.ppid) {
            parent = QStringLiteral("%1 (%2)").arg(q.name).arg(q.pid);
            break;
        }
    }
    if (p.kernel) {
        parent = QStringLiteral("—");
    }
    info.insert(QStringLiteral("parent"), parent);
    if (p.kernel) {
        info.insert(QStringLiteral("group"), QStringLiteral("kernel_task (0)"));
        info.insert(QStringLiteral("threads"), p.threads);
        return info;
    }

    const QByteArray stat = readAll(QStringLiteral("/proc/%1/stat").arg(pid));
    const QList<QByteArray> f = stat.mid(stat.lastIndexOf(')') + 2).split(' ');
    const int group = f.value(2).toInt();
    QString groupName = QString::number(group);
    for (const Process &q : m_all) {
        if (q.pid == group) {
            groupName = QStringLiteral("%1 (%2)").arg(q.name).arg(group);
            break;
        }
    }
    info.insert(QStringLiteral("group"), groupName);
    const auto s = fields(readAll(QStringLiteral("/proc/%1/status").arg(pid)));
    info.insert(QStringLiteral("realMemory"), formatBytes(s.value("VmRSS")));
    info.insert(QStringLiteral("virtualMemory"), formatBytes(s.value("VmSize")));
    info.insert(QStringLiteral("sharedMemory"), formatBytes(s.value("RssFile") + s.value("RssShmem")));
    info.insert(QStringLiteral("privateMemory"), formatBytes(s.value("RssAnon")));
    info.insert(QStringLiteral("swappedMemory"), formatBytes(s.value("VmSwap")));
    info.insert(QStringLiteral("threads"), p.threads);
    info.insert(QStringLiteral("switches"), formatCount(s.value("voluntary_ctxt_switches") + s.value("nonvoluntary_ctxt_switches")));
    info.insert(QStringLiteral("faults"), formatCount(f.value(7).toDouble() + f.value(9).toDouble()));
    info.insert(QStringLiteral("pageIns"), formatCount(f.value(9).toDouble()));
    info.insert(QStringLiteral("cpuTime"), formatTime(p.cpuTime));
    const double bootSeconds = readAll(QStringLiteral("/proc/uptime")).split(' ').value(0).toDouble();
    info.insert(QStringLiteral("runningFor"), formatTime(std::max(0.0, bootSeconds - f.value(19).toDouble() / m_ticksPerSecond)));
    QStringList command;
    for (const QByteArray &part : readAll(QStringLiteral("/proc/%1/cmdline").arg(pid)).split('\0')) {
        if (!part.isEmpty()) {
            command << QString::fromLocal8Bit(part);
        }
    }
    info.insert(QStringLiteral("command"), command.join(QLatin1Char(' ')));
    info.insert(QStringLiteral("executable"), QFile::symLinkTarget(QStringLiteral("/proc/%1/exe").arg(pid)));

    // What it has open: files by their paths, and its sockets as the connections they are.
    const QDir fds(QStringLiteral("/proc/%1/fd").arg(pid));
    const QStringList descriptors = fds.entryList(QDir::Files | QDir::System | QDir::NoDotAndDotDot);
    if (descriptors.isEmpty() && !QFileInfo(fds.path()).isReadable()) {
        info.insert(QStringLiteral("filesReadable"), false);
        return info;
    }
    info.insert(QStringLiteral("filesReadable"), true);
    QHash<QString, QString> sockets;
    const char *const tables[] = {"tcp", "tcp6", "udp", "udp6"};
    for (const char *table : tables) {
        const bool six = QByteArray(table).endsWith('6');
        const bool tcp = QByteArray(table).startsWith("tcp");
        const QList<QByteArray> lines = readAll(QStringLiteral("/proc/net/") + QLatin1String(table)).split('\n');
        for (int i = 1; i < lines.size(); ++i) {
            const QList<QByteArray> c = lines[i].simplified().split(' ');
            if (c.size() < 10) {
                continue;
            }
            const int state = c[3].toInt(nullptr, 16);
            QString text = QStringLiteral("%1 %2").arg(tcp ? QStringLiteral("TCP") : QStringLiteral("UDP"), address(c[1], six));
            if (tcp && state == 10) {
                text += QStringLiteral(" (LISTEN)");
            } else if (c[2] != "00000000:0000" && !c[2].startsWith("00000000000000000000000000000000:0000")) {
                text += QStringLiteral(" → ") + address(c[2], six);
                if (tcp && state > 0 && state < 12) {
                    text += QStringLiteral(" (%1)").arg(QLatin1String(TcpStates[state]));
                }
            }
            sockets.insert(QString::fromLatin1(c[9]), text);
        }
    }
    QStringList files;
    for (const QString &fd : descriptors) {
        // readlink itself: Qt makes "socket:[123]" a path in the current folder.
        char buffer[4096];
        const ssize_t n = readlink(QFile::encodeName(fds.filePath(fd)).constData(), buffer, sizeof buffer - 1);
        const QString link = n > 0 ? QString::fromLocal8Bit(buffer, n) : QString();
        const QString name = link;
        if (name.startsWith(QLatin1String("socket:["))) {
            const QString inode = name.mid(8, name.size() - 9);
            files << (sockets.contains(inode) ? sockets.value(inode) : QStringLiteral("socket"));
        } else if (name.startsWith(QLatin1String("pipe:["))) {
            files << QStringLiteral("pipe");
        } else if (name.startsWith(QLatin1String("anon_inode:"))) {
            files << name;
        } else if (!link.isEmpty()) {
            files << link;
        }
    }
    files.removeDuplicates();
    info.insert(QStringLiteral("files"), files);
    return info;
}

QString Monitor::formatBytes(double bytes, bool binary)
{
    const double unit = binary ? 1024 : 1000;
    if (bytes < 0) {
        return QString();
    }
    const char *const names[] = {"bytes", "KB", "MB", "GB", "TB"};
    int i = 0;
    while (bytes >= unit && i < 4) {
        bytes /= unit;
        ++i;
    }
    if (i == 0) {
        return QStringLiteral("%1 bytes").arg(QLocale().toString(qint64(bytes)));
    }
    return QStringLiteral("%1 %2").arg(QLocale().toString(bytes, 'f', bytes < 10 ? 2 : 1), QLatin1String(names[i]));
}

QString Monitor::formatTime(double seconds)
{
    // As Activity Monitor writes CPU Time: seconds with hundredths, then minutes, then
    // hours before them.
    const qint64 hundredths = qint64(seconds * 100 + 0.5);
    const qint64 whole = hundredths / 100;
    const int cents = hundredths % 100;
    const qint64 hours = whole / 3600;
    const int minutes = (whole / 60) % 60;
    const int secs = whole % 60;
    if (hours > 0) {
        return QStringLiteral("%1:%2:%3.%4").arg(hours).arg(minutes, 2, 10, QLatin1Char('0')).arg(secs, 2, 10, QLatin1Char('0')).arg(cents, 2, 10, QLatin1Char('0'));
    }
    if (minutes > 0) {
        return QStringLiteral("%1:%2.%3").arg(minutes).arg(secs, 2, 10, QLatin1Char('0')).arg(cents, 2, 10, QLatin1Char('0'));
    }
    return QStringLiteral("%1.%2").arg(secs).arg(cents, 2, 10, QLatin1Char('0'));
}

QString Monitor::formatCount(double count)
{
    return QLocale().toString(qint64(count + 0.5));
}