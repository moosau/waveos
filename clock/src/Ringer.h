#pragma once

#include <QJsonObject>
#include <QObject>
#include <QProcess>
#include <QTimer>

// An alarm or a timer going off, in a program of its own (waveos-clock --ring alarm:<id>
// or timer:<id>, started by the user manager): a notification through the desktop's
// notification server (the shell's), which stays on the screen until answered, and the
// alarm's sound, played again and again until then. An alarm's notification has Stop and
// Snooze (the sound stops and it rings again nine minutes later); a
// timer's has Stop and Repeat (the same timer again). Unanswered, it stops ringing after
// a quarter of an hour.
class Ringer : public QObject
{
    Q_OBJECT

public:
    explicit Ringer(const QString &what, QObject *parent = nullptr);
    // Whether there was something to ring: an alarm or timer by that id.
    bool valid() const;

private Q_SLOTS:
    void actionInvoked(uint id, const QString &action);
    void notificationClosed(uint id, uint reason);

private:
    void ring();
    void silence();
    void playOnce();
    void finish();

    bool m_alarm = true;
    QJsonObject m_item;
    QString m_sound;
    uint m_notification = 0;
    bool m_ringing = false;
    QProcess m_player;
    QTimer m_snooze;
    QTimer m_giveUp;
};
