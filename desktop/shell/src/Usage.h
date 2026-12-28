#pragma once

#include <QJsonObject>
#include <QObject>
#include <QTimer>

class FrontWindow;

// How long the screen is on and what is in front while it is, kept for Settings: Battery's
// Screen On Usage and Screen Time. Once a minute, while the screen is not locked, a minute
// is counted to the hour it is in and to the app in front (none while the desktop is), in
// ~/.local/share/waveos/usage.json:
//     { "2026-12-01T13": { "screen": 34, "apps": { "org.kde.konsole": 12, ... } }, ... }
// Hours older than 31 days are dropped.
class Usage : public QObject
{
    Q_OBJECT

public:
    explicit Usage(FrontWindow *front, QObject *parent = nullptr);

private:
    void tick();
    void recordMinute();
    QString file() const;

    FrontWindow *m_front;
    QTimer m_timer;
    QJsonObject m_hours;
};
