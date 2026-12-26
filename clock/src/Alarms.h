#pragma once

#include <QFileSystemWatcher>
#include <QJsonArray>
#include <QObject>
#include <QVariantList>
#include <QVariantMap>

// The alarms, as the Clock's Alarms page lists them: each {id, hour, minute, days (the
// days of the week it repeats on, 1 for Monday to 7 for Sunday; none for once), label,
// sound, snooze, enabled}. They go off whether the Clock is open or not: the user
// manager (systemd) has a timer for them, waveos-clock-alarms.timer, which this writes
// whenever they change, with a time for each one that is on; at that time it starts the
// Clock with --fire, which rings those that are due (Ringer) and switches off the ones
// that go off once.
class Alarms : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList alarms READ alarms NOTIFY alarmsChanged)
    Q_PROPERTY(QVariantList sounds READ sounds CONSTANT)

public:
    explicit Alarms(QObject *parent = nullptr);

    QVariantList alarms() const;
    QVariantList sounds() const;

    // Adds an alarm (no id) or changes one; gives its id.
    Q_INVOKABLE QString save(const QVariantMap &alarm);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE void setEnabled(const QString &id, bool enabled);
    // When it repeats, as the list says it: "Every day", "Weekdays", "Weekends",
    // "Mon, Wed, Fri", or "" for once.
    Q_INVOKABLE static QString repeatText(const QVariantList &days);

    // Run by the user manager's timer (--fire): rings every alarm due now. Gives how many.
    static int fire();
    // Writes the user manager's timer for the alarms that are on, and starts or stops it.
    static void schedule(const QJsonArray &alarms);

Q_SIGNALS:
    void alarmsChanged();

private:
    void reload();
    void store();

    QJsonArray m_alarms;
    QFileSystemWatcher m_watcher;
};
