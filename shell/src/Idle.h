#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

// Says when nobody has touched the keyboard or pointer for a given number of minutes, and
// when somebody does again. The screen saver is shown between the two.
class Idle : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // 0 is never.
    Q_PROPERTY(int minutes READ minutes WRITE setMinutes NOTIFY minutesChanged)
    Q_PROPERTY(bool away READ away NOTIFY awayChanged)
    // The lock screen is up.
    Q_PROPERTY(bool locked READ locked NOTIFY lockedChanged)

public:
    explicit Idle(QObject *parent = nullptr);

    int minutes() const;
    void setMinutes(int minutes);
    bool away() const;
    bool locked() const;
    // Away now, without waiting: Control Center's Start Screen Saver. Until the next touch.
    Q_INVOKABLE void start();

Q_SIGNALS:
    void minutesChanged();
    void awayChanged();
    void lockedChanged();

private Q_SLOTS:
    void setLocked(bool locked);

private:
    void setAway(bool away);

    int m_minutes = 0;
    int m_timeout = 0;
    bool m_away = false;
    bool m_locked = false;
};
