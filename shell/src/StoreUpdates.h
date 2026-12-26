#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>

// How many updates the Store lists on its Updates page, for the system menu's App
// Store… entry ("3 updates", as the design reference's). The shell does not look for updates itself:
// the Store leaves the number in ~/.cache/waveos/store-updates whenever it looks,
// and this reads that file and follows it. When the number is more than a day old (the
// Store has not been opened since), this runs the Store with no window to look
// again (waveos-store --count-updates), at the lowest priority, at most once a day.
class StoreUpdates : public QObject
{
    Q_OBJECT
    // The number, or 0 when it is not known yet.
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    explicit StoreUpdates(QObject *parent = nullptr);

    int count() const { return m_count; }

Q_SIGNALS:
    void countChanged();

private:
    void read();
    void watch();
    // Runs the Store's count if the number is a day old and none was run in the last day.
    void freshen();

    QFileSystemWatcher m_watcher;
    QTimer m_daily;
    int m_count = 0;
    qint64 m_lastRun = 0;
};
