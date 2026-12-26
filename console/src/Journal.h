#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

class QSocketNotifier;
struct sd_journal;

// The system's log as Console lists it: every message the journal (journald) keeps, each
// with its type, time, process and the unit and program it came from. A device's log is
// streamed: nothing at first, then each message as it is written, while it is started; the
// system log (system.log) is every message since the computer started. The list shown is
// the messages that pass the filters (Errors and Faults, and the search). The reports are
// the crashes systemd-coredump caught (each one's report is in the journal) and the text
// reports WaveOS leaves in /var/log/waveos/reports.
class Journal : public QAbstractListModel
{
    Q_OBJECT
    // "stream" (the device), "boot" (system.log) or "" (a list of reports shows).
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    // Whether the device's messages are coming in (Start and Pause).
    Q_PROPERTY(bool streaming READ streaming WRITE setStreaming NOTIFY streamingChanged)
    Q_PROPERTY(bool errorsOnly READ errorsOnly WRITE setErrorsOnly NOTIFY filterChanged)
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY filterChanged)
    // What the search looks in: "any", "process", "subsystem", "message", "pid".
    Q_PROPERTY(QString searchField READ searchField WRITE setSearchField NOTIFY filterChanged)
    Q_PROPERTY(int total READ total NOTIFY countChanged)
    Q_PROPERTY(int shown READ shown NOTIFY countChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString deviceName READ deviceName CONSTANT)

public:
    enum Type { Fault, Error, Default, Info, Debug };
    Q_ENUM(Type)

    enum Role {
        TypeRole = Qt::UserRole + 1,
        TimeRole,
        DateRole,
        ProcessRole,
        PidRole,
        SubsystemRole,
        CategoryRole,
        MessageRole,
        ExecutableRole,
    };

    explicit Journal(QObject *parent = nullptr);
    ~Journal() override;

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString source() const { return m_source; }
    void setSource(const QString &source);
    bool streaming() const { return m_streaming; }
    void setStreaming(bool streaming);
    bool errorsOnly() const { return m_errorsOnly; }
    void setErrorsOnly(bool on);
    QString search() const { return m_search; }
    void setSearch(const QString &search);
    QString searchField() const { return m_searchField; }
    void setSearchField(const QString &field);
    int total() const { return m_all.size(); }
    int shown() const { return m_rows.size(); }
    bool loading() const { return m_loading; }
    QString deviceName() const;

    // Empties the list (Clear): the device's messages until now are not shown again.
    Q_INVOKABLE void clear();
    // Reads the system log again from the start (Reload).
    Q_INVOKABLE void reload();
    // One message, all its fields, for the detail pane: {process, pid, subsystem, ...}.
    Q_INVOKABLE QVariantMap message(int row) const;
    // The messages shown, as lines of text (Copy and Save).
    Q_INVOKABLE QString text(const QVariantList &rows) const;
    Q_INVOKABLE bool saveText(const QUrl &file, const QString &text) const;

    // The reports of a kind ("crash", "log"): [{id, process, date, kind}], newest first.
    Q_INVOKABLE QVariantList reports(const QString &kind) const;
    // A report's text.
    Q_INVOKABLE QString report(const QString &kind, const QString &id) const;

Q_SIGNALS:
    void sourceChanged();
    void streamingChanged();
    void filterChanged();
    void countChanged();
    void loadingChanged();
    // Messages were added at the end (the list follows them when it is at its end).
    void appended();

private:
    struct Entry {
        qint64 usec = 0;
        quint8 type = Default;
        int pid = 0;
        QString process;
        QString subsystem;
        QString category;
        QString message;
        QString executable;
    };

    void openStream();
    void closeStream();
    void readStream();
    void loadBoot();
    void loadMore();
    void add(const QVector<Entry> &entries);
    bool passes(const Entry &entry) const;
    void refilter();
    static Entry read(sd_journal *journal);
    static QString timeText(qint64 usec);

    QString m_source;
    bool m_streaming = false;
    bool m_errorsOnly = false;
    bool m_loading = false;
    QString m_search;
    QString m_searchField = QStringLiteral("any");
    QVector<Entry> m_all;
    QVector<int> m_rows;
    sd_journal *m_stream = nullptr;
    QSocketNotifier *m_notifier = nullptr;
    sd_journal *m_boot = nullptr;
};
