#pragma once

#include <QFileSystemWatcher>
#include <QJsonArray>
#include <QJsonObject>
#include <QObject>
#include <QVariantList>

// The timers, as the Clock's Timers page shows them: several at once, each {id, label,
// duration (seconds), sound, running, endsAt (milliseconds since 1970, while it runs),
// remaining (milliseconds, while it is paused)}; and the durations used lately (recents).
// A running timer is a timer of the user manager (systemd-run --on-active), so it goes
// off with the Clock closed: it starts the Clock with --ring, which says so in a
// notification and rings until stopped (Ringer).
class Timers : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList timers READ timers NOTIFY timersChanged)
    Q_PROPERTY(QVariantList recents READ recents NOTIFY timersChanged)

public:
    explicit Timers(QObject *parent = nullptr);

    QVariantList timers() const;
    QVariantList recents() const;

    Q_INVOKABLE QString start(int seconds, const QString &label, const QString &sound);
    Q_INVOKABLE void pause(const QString &id);
    Q_INVOKABLE void resume(const QString &id);
    Q_INVOKABLE void cancel(const QString &id);
    Q_INVOKABLE void forgetRecent(int index);

    // For the program ringing a timer that has gone off: the timer, which leaves the list
    // (its duration goes to the recents), and the same again, started anew (Repeat).
    static QJsonObject finish(const QString &id);
    static void repeat(const QJsonObject &timer);

Q_SIGNALS:
    void timersChanged();

private:
    void reload();
    void store();
    static bool arm(const QString &id, qint64 milliseconds);
    static void disarm(const QString &id);
    static void remember(QJsonArray &recents, const QJsonObject &timer);

    QJsonArray m_timers;
    QJsonArray m_recents;
    QFileSystemWatcher m_watcher;
};
