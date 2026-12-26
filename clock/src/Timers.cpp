#include "Timers.h"
#include "Schedule.h"

#include <QDateTime>

namespace
{
const QString listName = QStringLiteral("timers");
const QString recentsName = QStringLiteral("recent-timers");
// The recents list keeps this many.
const int recentsKept = 8;

QString unitOf(const QString &id)
{
    return QStringLiteral("waveos-clock-timer-") + id;
}

int indexOf(const QJsonArray &list, const QString &id)
{
    for (int i = 0; i < list.size(); ++i) {
        if (list.at(i).toObject().value(QStringLiteral("id")).toString() == id) {
            return i;
        }
    }
    return -1;
}
}

Timers::Timers(QObject *parent)
    : QObject(parent)
{
    reload();
    m_watcher.addPath(Schedule::folder());
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &Timers::reload);
}

void Timers::reload()
{
    const QJsonArray timers = Schedule::read(listName);
    const QJsonArray recents = Schedule::read(recentsName);
    if (timers != m_timers || recents != m_recents) {
        m_timers = timers;
        m_recents = recents;
        Q_EMIT timersChanged();
    }
}

void Timers::store()
{
    Schedule::write(listName, m_timers);
    Schedule::write(recentsName, m_recents);
    Q_EMIT timersChanged();
}

QVariantList Timers::timers() const
{
    return m_timers.toVariantList();
}

QVariantList Timers::recents() const
{
    return m_recents.toVariantList();
}

bool Timers::arm(const QString &id, qint64 milliseconds)
{
    // To the tenth of a second: the user manager's timers are otherwise up to a minute late.
    return Schedule::systemdRun({QStringLiteral("--collect"), QStringLiteral("--unit=") + unitOf(id),
                                 QStringLiteral("--on-active=%1ms").arg(qMax<qint64>(milliseconds, 1)),
                                 QStringLiteral("--timer-property=AccuracySec=100ms"), Schedule::program(),
                                 QStringLiteral("--ring"), QStringLiteral("timer:") + id});
}

void Timers::disarm(const QString &id)
{
    Schedule::systemctl({QStringLiteral("stop"), unitOf(id) + QStringLiteral(".timer")});
}

void Timers::remember(QJsonArray &recents, const QJsonObject &timer)
{
    const int duration = timer.value(QStringLiteral("duration")).toInt();
    const QString label = timer.value(QStringLiteral("label")).toString();
    for (int i = recents.size() - 1; i >= 0; --i) {
        const QJsonObject each = recents.at(i).toObject();
        if (each.value(QStringLiteral("duration")).toInt() == duration && each.value(QStringLiteral("label")).toString() == label) {
            recents.removeAt(i);
        }
    }
    recents.prepend(QJsonObject{{QStringLiteral("duration"), duration},
                                {QStringLiteral("label"), label},
                                {QStringLiteral("sound"), timer.value(QStringLiteral("sound"))}});
    while (recents.size() > recentsKept) {
        recents.removeLast();
    }
}

QString Timers::start(int seconds, const QString &label, const QString &sound)
{
    if (seconds <= 0) {
        return {};
    }
    const QString id = Schedule::newId();
    const QJsonObject timer{
        {QStringLiteral("id"), id},
        {QStringLiteral("label"), label},
        {QStringLiteral("duration"), seconds},
        {QStringLiteral("sound"), sound},
        {QStringLiteral("running"), true},
        {QStringLiteral("endsAt"), QDateTime::currentMSecsSinceEpoch() + seconds * qint64(1000)},
    };
    if (!arm(id, seconds * qint64(1000))) {
        return {};
    }
    m_timers.append(timer);
    remember(m_recents, timer);
    store();
    return id;
}

void Timers::pause(const QString &id)
{
    const int index = indexOf(m_timers, id);
    if (index < 0) {
        return;
    }
    QJsonObject timer = m_timers.at(index).toObject();
    if (!timer.value(QStringLiteral("running")).toBool()) {
        return;
    }
    disarm(id);
    timer.insert(QStringLiteral("running"), false);
    timer.insert(QStringLiteral("remaining"), qMax<qint64>(0, timer.value(QStringLiteral("endsAt")).toInteger() - QDateTime::currentMSecsSinceEpoch()));
    timer.remove(QStringLiteral("endsAt"));
    m_timers.replace(index, timer);
    store();
}

void Timers::resume(const QString &id)
{
    const int index = indexOf(m_timers, id);
    if (index < 0) {
        return;
    }
    QJsonObject timer = m_timers.at(index).toObject();
    if (timer.value(QStringLiteral("running")).toBool()) {
        return;
    }
    const qint64 remaining = timer.value(QStringLiteral("remaining")).toInteger();
    if (!arm(id, remaining)) {
        return;
    }
    timer.insert(QStringLiteral("running"), true);
    timer.insert(QStringLiteral("endsAt"), QDateTime::currentMSecsSinceEpoch() + remaining);
    timer.remove(QStringLiteral("remaining"));
    m_timers.replace(index, timer);
    store();
}

void Timers::cancel(const QString &id)
{
    const int index = indexOf(m_timers, id);
    if (index < 0) {
        return;
    }
    disarm(id);
    m_timers.removeAt(index);
    store();
}

void Timers::forgetRecent(int index)
{
    if (index >= 0 && index < m_recents.size()) {
        m_recents.removeAt(index);
        store();
    }
}

QJsonObject Timers::finish(const QString &id)
{
    QJsonArray timers = Schedule::read(listName);
    const int index = indexOf(timers, id);
    if (index < 0) {
        return {};
    }
    const QJsonObject timer = timers.at(index).toObject();
    timers.removeAt(index);
    Schedule::write(listName, timers);
    return timer;
}

void Timers::repeat(const QJsonObject &done)
{
    QJsonObject timer = done;
    const QString id = Schedule::newId();
    const qint64 duration = timer.value(QStringLiteral("duration")).toInt() * qint64(1000);
    timer.insert(QStringLiteral("id"), id);
    timer.insert(QStringLiteral("running"), true);
    timer.insert(QStringLiteral("endsAt"), QDateTime::currentMSecsSinceEpoch() + duration);
    timer.remove(QStringLiteral("remaining"));
    if (!arm(id, duration)) {
        return;
    }
    QJsonArray timers = Schedule::read(listName);
    timers.append(timer);
    Schedule::write(listName, timers);
}
