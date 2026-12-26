#include "Alarms.h"
#include "Schedule.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>

#include <algorithm>

namespace
{
const QString listName = QStringLiteral("alarms");
const QString unitName = QStringLiteral("waveos-clock-alarms");

QJsonArray sorted(QJsonArray list)
{
    QList<QJsonValue> values(list.begin(), list.end());
    std::stable_sort(values.begin(), values.end(), [](const QJsonValue &a, const QJsonValue &b) {
        const int ta = a.toObject().value(QStringLiteral("hour")).toInt() * 60 + a.toObject().value(QStringLiteral("minute")).toInt();
        const int tb = b.toObject().value(QStringLiteral("hour")).toInt() * 60 + b.toObject().value(QStringLiteral("minute")).toInt();
        return ta < tb;
    });
    QJsonArray result;
    for (const QJsonValue &each : values) {
        result.append(each);
    }
    return result;
}

QList<int> daysOf(const QJsonObject &alarm)
{
    QList<int> days;
    for (const QJsonValue &each : alarm.value(QStringLiteral("days")).toArray()) {
        days.append(each.toInt());
    }
    std::sort(days.begin(), days.end());
    return days;
}

bool writeFile(const QString &path, const QByteArray &contents)
{
    QFile old(path);
    if (old.open(QIODevice::ReadOnly) && old.readAll() == contents) {
        return false;
    }
    QSaveFile file(path);
    if (file.open(QIODevice::WriteOnly)) {
        file.write(contents);
        file.commit();
    }
    return true;
}
}

Alarms::Alarms(QObject *parent)
    : QObject(parent)
{
    reload();
    // The list is replaced whole when written (by the program that rang an alarm too), so
    // its folder is watched rather than the file.
    m_watcher.addPath(Schedule::folder());
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &Alarms::reload);
    // The timer is made again at each start, should it have been lost.
    schedule(m_alarms);
}

void Alarms::reload()
{
    const QJsonArray list = sorted(Schedule::read(listName));
    if (list != m_alarms) {
        m_alarms = list;
        Q_EMIT alarmsChanged();
    }
}

void Alarms::store()
{
    m_alarms = sorted(m_alarms);
    Schedule::write(listName, m_alarms);
    Q_EMIT alarmsChanged();
    schedule(m_alarms);
}

QVariantList Alarms::alarms() const
{
    return m_alarms.toVariantList();
}

QVariantList Alarms::sounds() const
{
    return Schedule::sounds();
}

QString Alarms::save(const QVariantMap &alarm)
{
    QJsonObject object = QJsonObject::fromVariantMap(alarm);
    QString id = object.value(QStringLiteral("id")).toString();
    if (id.isEmpty()) {
        id = Schedule::newId();
        object.insert(QStringLiteral("id"), id);
        if (!object.contains(QStringLiteral("enabled"))) {
            object.insert(QStringLiteral("enabled"), true);
        }
        m_alarms.append(object);
    } else {
        for (int i = 0; i < m_alarms.size(); ++i) {
            if (m_alarms.at(i).toObject().value(QStringLiteral("id")).toString() == id) {
                QJsonObject changed = m_alarms.at(i).toObject();
                for (auto it = object.begin(); it != object.end(); ++it) {
                    changed.insert(it.key(), it.value());
                }
                // Changed, it may go off again today.
                changed.remove(QStringLiteral("rang"));
                m_alarms.replace(i, changed);
            }
        }
    }
    store();
    return id;
}

void Alarms::remove(const QString &id)
{
    for (int i = 0; i < m_alarms.size(); ++i) {
        if (m_alarms.at(i).toObject().value(QStringLiteral("id")).toString() == id) {
            m_alarms.removeAt(i);
            break;
        }
    }
    store();
}

void Alarms::setEnabled(const QString &id, bool enabled)
{
    save({{QStringLiteral("id"), id}, {QStringLiteral("enabled"), enabled}});
}

QString Alarms::repeatText(const QVariantList &list)
{
    QList<int> days;
    for (const QVariant &each : list) {
        days.append(each.toInt());
    }
    std::sort(days.begin(), days.end());
    if (days.isEmpty()) {
        return {};
    }
    if (days.size() == 7) {
        return QStringLiteral("Every day");
    }
    if (days == QList<int>{1, 2, 3, 4, 5}) {
        return QStringLiteral("Weekdays");
    }
    if (days == QList<int>{6, 7}) {
        return QStringLiteral("Weekends");
    }
    static const char *names[] = {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"};
    // Sunday first, as the week is written in the United States.
    QStringList parts;
    if (days.contains(7)) {
        parts.append(QStringLiteral("Sun"));
    }
    for (int day : std::as_const(days)) {
        if (day >= 1 && day <= 6) {
            parts.append(QString::fromLatin1(names[day - 1]));
        }
    }
    return parts.join(QStringLiteral(", "));
}

void Alarms::schedule(const QJsonArray &alarms)
{
    static const char *names[] = {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"};
    QStringList calendar;
    for (const QJsonValue &each : alarms) {
        const QJsonObject alarm = each.toObject();
        if (!alarm.value(QStringLiteral("enabled")).toBool()) {
            continue;
        }
        const QList<int> days = daysOf(alarm);
        QStringList weekdays;
        for (int day : days) {
            if (day >= 1 && day <= 7) {
                weekdays.append(QString::fromLatin1(names[day - 1]));
            }
        }
        const QString time = QStringLiteral("%1:%2:00")
                                 .arg(alarm.value(QStringLiteral("hour")).toInt(), 2, 10, QLatin1Char('0'))
                                 .arg(alarm.value(QStringLiteral("minute")).toInt(), 2, 10, QLatin1Char('0'));
        const QString line = (weekdays.isEmpty() || weekdays.size() == 7 ? QString() : weekdays.join(QLatin1Char(',')) + QLatin1Char(' '))
                             + QStringLiteral("*-*-* ") + time;
        if (!calendar.contains(line)) {
            calendar.append(line);
        }
    }

    const QString units = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/systemd/user");
    QDir().mkpath(units);
    const QString timerPath = units + QLatin1Char('/') + unitName + QStringLiteral(".timer");
    const QString servicePath = units + QLatin1Char('/') + unitName + QStringLiteral(".service");

    if (calendar.isEmpty()) {
        if (QFile::exists(timerPath)) {
            Schedule::systemctl({QStringLiteral("disable"), QStringLiteral("--now"), unitName + QStringLiteral(".timer")});
            QFile::remove(timerPath);
            QFile::remove(servicePath);
            Schedule::systemctl({QStringLiteral("daemon-reload")});
        }
        return;
    }

    QByteArray service =
        "# Written by the Clock (waveos-clock): rings the alarms that are due.\n"
        "[Unit]\n"
        "Description=Clock alarms\n"
        "\n"
        "[Service]\n"
        "Type=oneshot\n";
    service += "ExecStart=" + Schedule::program().toUtf8() + " --fire\n";

    QByteArray timer =
        "# Written by the Clock (waveos-clock): a time for each alarm that is on.\n"
        "[Unit]\n"
        "Description=Clock alarms\n"
        "\n"
        "[Timer]\n";
    for (const QString &line : std::as_const(calendar)) {
        timer += "OnCalendar=" + line.toUtf8() + "\n";
    }
    timer += "AccuracySec=1s\n"
             "\n"
             "[Install]\n"
             "WantedBy=timers.target\n";

    const bool changed = writeFile(servicePath, service) | writeFile(timerPath, timer);
    if (changed) {
        Schedule::systemctl({QStringLiteral("daemon-reload")});
        Schedule::systemctl({QStringLiteral("enable"), unitName + QStringLiteral(".timer")});
        Schedule::systemctl({QStringLiteral("restart"), unitName + QStringLiteral(".timer")});
    } else {
        Schedule::systemctl({QStringLiteral("start"), unitName + QStringLiteral(".timer")});
    }
}

int Alarms::fire()
{
    QJsonArray alarms = Schedule::read(listName);
    const QDateTime now = QDateTime::currentDateTime();
    int rung = 0;
    bool changed = false;
    for (int i = 0; i < alarms.size(); ++i) {
        QJsonObject alarm = alarms.at(i).toObject();
        if (!alarm.value(QStringLiteral("enabled")).toBool()) {
            continue;
        }
        const QList<int> days = daysOf(alarm);
        const QDateTime due(now.date(), QTime(alarm.value(QStringLiteral("hour")).toInt(), alarm.value(QStringLiteral("minute")).toInt()));
        const qint64 late = due.secsTo(now);
        // Due this minute, or a little before should the timer have been slow.
        if (late < 0 || late > 120 || (!days.isEmpty() && !days.contains(now.date().dayOfWeek()))) {
            continue;
        }
        if (alarm.value(QStringLiteral("rang")).toInteger() == due.toSecsSinceEpoch()) {
            continue;
        }
        alarm.insert(QStringLiteral("rang"), due.toSecsSinceEpoch());
        if (days.isEmpty()) {
            alarm.insert(QStringLiteral("enabled"), false);
        }
        alarms.replace(i, alarm);
        changed = true;
        const QString id = alarm.value(QStringLiteral("id")).toString();
        // Each alarm rings in a program of its own, which stays while it rings and snoozes.
        Schedule::systemdRun({QStringLiteral("--collect"),
                              QStringLiteral("--unit=waveos-clock-ring-%1-%2").arg(id).arg(due.toSecsSinceEpoch()),
                              Schedule::program(), QStringLiteral("--ring"), QStringLiteral("alarm:") + id});
        ++rung;
    }
    if (changed) {
        Schedule::write(listName, alarms);
        schedule(alarms);
    }
    return rung;
}
