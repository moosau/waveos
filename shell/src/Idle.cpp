#include "Idle.h"

#include <KIdleTime>

#include <QDBusConnection>
#include <QTimer>

namespace
{
const int millisecondsPerMinute = 60 * 1000;
// Started by a click, it waits for the hand to leave the pointer, or the click's own end
// and the pointer's last movement would take it away again at once.
const int startDelay = 700;
}

Idle::Idle(QObject *parent)
    : QObject(parent)
{
    KIdleTime *watch = KIdleTime::instance();
    connect(watch, &KIdleTime::timeoutReached, this, [this, watch](int timeout) {
        if (timeout == m_timeout) {
            setAway(true);
            watch->catchNextResumeEvent();
        }
    });
    connect(watch, &KIdleTime::resumingFromIdle, this, [this] {
        setAway(false);
    });
    QDBusConnection::sessionBus().connect(QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("/ScreenSaver"),
                                          QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("ActiveChanged"), this, SLOT(setLocked(bool)));
}

bool Idle::locked() const
{
    return m_locked;
}

void Idle::setLocked(bool locked)
{
    if (locked != m_locked) {
        m_locked = locked;
        Q_EMIT lockedChanged();
    }
}

int Idle::minutes() const
{
    return m_minutes;
}

void Idle::setMinutes(int minutes)
{
    if (minutes == m_minutes) {
        return;
    }
    m_minutes = minutes;
    KIdleTime *watch = KIdleTime::instance();
    if (m_timeout) {
        watch->removeIdleTimeout(m_timeout);
        m_timeout = 0;
    }
    if (m_minutes > 0) {
        m_timeout = watch->addIdleTimeout(m_minutes * millisecondsPerMinute);
    }
    Q_EMIT minutesChanged();
}

void Idle::start()
{
    QTimer::singleShot(startDelay, this, [this] {
        setAway(true);
        KIdleTime::instance()->catchNextResumeEvent();
    });
}

bool Idle::away() const
{
    return m_away;
}

void Idle::setAway(bool away)
{
    if (away != m_away) {
        m_away = away;
        Q_EMIT awayChanged();
    }
}
