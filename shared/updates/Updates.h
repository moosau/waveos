#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>

// Whether a newer release of WaveOS is waiting, and how an update is going. Both are found
// out and done by programs that run apart from the shell and Settings (updater/ in the
// repository), which leave what they know in files under /var/lib/waveos; this reads them,
// starts the update when it is asked for, and asks for a check.
//
// Two ways of looking at the same files: the shell's dialog, which tells of an update
// once, as news (`offered`, `state`), and Settings' Software Update, which always shows
// where things stand (`available`, `status`), whatever was put off or hidden.
class Updates : public QObject
{
    Q_OBJECT
    // The shell's: a newer release was found and has not been put off.
    Q_PROPERTY(bool offered READ offered NOTIFY changed)
    // A newer release was found, put off or not.
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(QString version READ version NOTIFY changed)
    Q_PROPERTY(QString notes READ notes NOTIFY changed)
    // When the release was published, "2026-11-17T09:30:00Z", or "" when not known.
    Q_PROPERTY(QString released READ released NOTIFY changed)
    // The version installed now.
    Q_PROPERTY(QString installed READ installed NOTIFY changed)
    // The shell's: an update followed in this session: "" before, then "running", "done"
    // or "failed".
    Q_PROPERTY(QString state READ state NOTIFY changed)
    // The stage it is at while running, or why it failed.
    Q_PROPERTY(QString detail READ detail NOTIFY changed)
    // Settings': where the update stands since the computer last started, whoever started
    // it: "", "running", "done" (installed; the computer has not restarted since) or
    // "failed".
    Q_PROPERTY(QString status READ status NOTIFY changed)
    // How far a running update has got, 0 to 1, or -1 before there is anything to go by.
    Q_PROPERTY(double progress READ progress NOTIFY changed)
    // About how many minutes are left, or -1 while that cannot be told yet.
    Q_PROPERTY(int minutesLeft READ minutesLeft NOTIFY changed)
    // This computer has what it takes to ask for releases (a token; updater/install.sh).
    Q_PROPERTY(bool canCheck READ canCheck NOTIFY changed)
    // When the update was put off to, in seconds since 1970, or 0 when it was not (or
    // that time went by with the computer off).
    Q_PROPERTY(qint64 scheduledAt READ scheduledAt NOTIFY changed)
    // A check asked for here is going on.
    Q_PROPERTY(bool checking READ checking NOTIFY changed)
    // The last check asked for here could not be made.
    Q_PROPERTY(bool checkFailed READ checkFailed NOTIFY changed)

public:
    explicit Updates(QObject *parent = nullptr);

    bool offered() const;
    bool available() const;
    QString version() const;
    QString notes() const;
    QString released() const;
    QString installed() const;
    QString state() const;
    QString detail() const;
    QString status() const;
    double progress() const;
    int minutesLeft() const;
    qint64 scheduledAt() const;
    bool canCheck() const;
    bool checking() const;
    bool checkFailed() const;

    Q_INVOKABLE void accept();
    // Not now: this release is not offered again; the next one is.
    Q_INVOKABLE void later();
    // The update is over and has been read about.
    Q_INVOKABLE void acknowledge();
    Q_INVOKABLE void restart();
    // Look for a newer release now, as the daily check does.
    Q_INVOKABLE void check();
    // Update at `when` (seconds since 1970), in the background, and restart when it is
    // done; the computer is woken for it if it is asleep. A later call moves the time.
    Q_INVOKABLE void schedule(qint64 when);
    Q_INVOKABLE void unschedule();

Q_SIGNALS:
    void changed();

private:
    void read();

    QFileSystemWatcher m_watcher;
    // While an update runs, the minutes left are told again as time goes by.
    QTimer m_ticker;
    QProcess m_checker;
    bool m_newer = false;
    QString m_version;
    QString m_notes;
    QString m_released;
    QString m_installed;
    QString m_putOff;
    QString m_state;
    QString m_detail;
    QString m_status;
    QString m_statusDetail;
    int m_stagesDone = 0;
    int m_stages = 0;
    qint64 m_startedAt = 0;
    qint64 m_scheduledAt = 0;
    bool m_canCheck = false;
    bool m_checking = false;
    bool m_checkFailed = false;
    // The update was started, or seen running, while this shell was up. What an
    // earlier session left behind is history, not news.
    bool m_followed = false;
};
