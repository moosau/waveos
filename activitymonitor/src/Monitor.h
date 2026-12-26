#pragma once

#include <QAbstractListModel>
#include <QElapsedTimer>
#include <QHash>
#include <QSet>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class QProcess;

// What Activity Monitor shows: every process, read from /proc each time the window is
// brought up to date, as a list the table draws (a row a process, sorted and filtered as
// the window asks), and the figures and graphs at the foot of each tab, for the whole
// computer. Each process's network traffic comes from libksysguard's network helper, which may
// watch the network (it is installed with that capability); everything else is the
// kernel's own accounts.
class Monitor : public QAbstractListModel
{
    Q_OBJECT
    // Which processes are listed: the View menu's choices.
    Q_PROPERTY(int filter READ filter WRITE setFilter NOTIFY filterChanged)
    // The column sorted by (a role's name) and which way.
    Q_PROPERTY(QString sortKey READ sortKey WRITE setSortKey NOTIFY sortChanged)
    Q_PROPERTY(bool sortDescending READ sortDescending WRITE setSortDescending NOTIFY sortChanged)
    // The search field's text: only processes whose name, user or number has it are listed.
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY searchChanged)
    // How often it looks again, in milliseconds (View > Update Frequency).
    Q_PROPERTY(int interval READ interval WRITE setInterval NOTIFY intervalChanged)
    // The processes chosen in the table, by number, for View > Selected Processes.
    Q_PROPERTY(QVariantList kept READ kept WRITE setKept NOTIFY filterChanged)
    // The figures at the foot of the tabs, and the graphs' samples (oldest first).
    Q_PROPERTY(QVariantMap stats READ stats NOTIFY updated)
    Q_PROPERTY(QVariantMap history READ history NOTIFY updated)

public:
    enum Filter {
        AllProcesses,
        AllHierarchically,
        MyProcesses,
        SystemProcesses,
        OtherUserProcesses,
        ActiveProcesses,
        InactiveProcesses,
        WindowedProcesses,
        SelectedProcesses,
    };
    Q_ENUM(Filter)

    enum Role {
        NameRole = Qt::UserRole + 1,
        IconRole,
        PidRole,
        PpidRole,
        UserRole,
        CpuRole,
        CpuTimeRole,
        ThreadsRole,
        WakeupsRole,
        MemoryRole,
        CompressedRole,
        EnergyRole,
        PreventingSleepRole,
        BytesReadRole,
        BytesWrittenRole,
        SentRole,
        ReceivedRole,
        DepthRole,
        AppRole,
    };

    explicit Monitor(QObject *parent = nullptr);
    ~Monitor() override;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int filter() const { return m_filter; }
    void setFilter(int filter);
    QString sortKey() const { return m_sortKey; }
    void setSortKey(const QString &key);
    bool sortDescending() const { return m_descending; }
    void setSortDescending(bool descending);
    QString search() const { return m_search; }
    void setSearch(const QString &search);
    int interval() const { return m_timer.interval(); }
    void setInterval(int interval);
    QVariantList kept() const;
    void setKept(const QVariantList &pids);
    QVariantMap stats() const { return m_stats; }
    QVariantMap history() const { return m_history; }

    // The row a process is on now, or -1.
    Q_INVOKABLE int rowOf(int pid) const;
    // Everything the inspector shows of a process: its parent, user, figures, memory, and
    // the files and connections it has open (where they may be read).
    Q_INVOKABLE QVariantMap inspect(int pid) const;
    // Asks a process to quit (SIGTERM), or makes it (SIGKILL), or sends it another signal.
    // A process of another user's is signalled as the administrator, through polkit
    // (pkexec), which asks for the password. Gives "" or what went wrong.
    Q_INVOKABLE QString signal(int pid, int signal);
    // Whether a process is the user's own, so needs no password to be quit.
    Q_INVOKABLE bool ownProcess(int pid) const;
    // Looks again now.
    Q_INVOKABLE void refresh();
    // Formats for the table and the footer.
    Q_INVOKABLE static QString formatBytes(double bytes, bool binary = true);
    Q_INVOKABLE static QString formatTime(double seconds);
    Q_INVOKABLE static QString formatCount(double count);

Q_SIGNALS:
    void filterChanged();
    void sortChanged();
    void searchChanged();
    void intervalChanged();
    void updated();
    // A signal sent as the administrator has come back.
    void signalFailed(int pid, const QString &message);

private:
    struct Process {
        int pid = 0;
        int ppid = 0;
        uint uid = 0;
        QString name;
        QString icon;
        QString user;
        bool app = false;
        bool kernel = false;
        double cpu = 0;
        double cpuTime = 0;
        int threads = 0;
        double wakeups = 0;
        double memory = 0;
        double compressed = 0;
        double energy = 0;
        bool preventingSleep = false;
        double bytesRead = -1;
        double bytesWritten = -1;
        double sent = 0;
        double received = 0;
        int depth = 0;
        char state = 'S';
    };
    // What is kept of a process from one look to the next, to count what it did between.
    struct Previous {
        quint64 ticks = 0;
        quint64 switches = 0;
        quint64 started = 0;
    };

    void sample();
    void readProcesses(double seconds);
    void readSystem(double seconds);
    void readNetworkHelper();
    void readInhibitors();
    void applyView();
    bool listed(const Process &process) const;
    QString appFor(int pid, const QString &exe, const QString &name, QString *icon) const;
    QVariant value(const Process &process, int role) const;
    void push(const QString &series, double value);

    QTimer m_timer;
    QElapsedTimer m_clock;
    qint64 m_lastSample = -1;
    long m_ticksPerSecond = 100;
    long m_pageSize = 4096;
    uint m_uid = 0;

    QList<Process> m_all;
    QList<Process> m_rows;
    QHash<int, Previous> m_previous;
    QHash<uint, QString> m_users;
    mutable QHash<QString, QPair<QString, QString>> m_apps;
    QHash<int, double> m_sent;
    QHash<int, double> m_received;
    QSet<int> m_inhibitors;
    QSet<int> m_kept;
    QProcess *m_network = nullptr;
    int m_inhibitorCountdown = 0;

    int m_filter = MyProcesses;
    QString m_sortKey = QStringLiteral("cpu");
    bool m_descending = true;
    QString m_search;

    // The whole computer's counters at the last look.
    QList<quint64> m_cpuTicks;
    quint64 m_diskReads = 0, m_diskWrites = 0, m_diskReadBytes = 0, m_diskWriteBytes = 0;
    quint64 m_netInPackets = 0, m_netOutPackets = 0, m_netInBytes = 0, m_netOutBytes = 0;
    bool m_haveCounters = false;
    QVariantMap m_stats;
    QVariantMap m_history;
};
