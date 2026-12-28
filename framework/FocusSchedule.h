#pragma once

#include <KConfigGroup>
#include <QDateTime>
#include <QTimeZone>

namespace FocusSchedule {
// Local wall-clock minutes. An overnight interval belongs to the day it starts.
inline QDateTime scheduledEnd(QDateTime now, int start, int end)
{
    if (!now.isValid() || start < 0 || start >= 1440 || end < 0 || end >= 1440 || start == end)
        return {};
    // Resolve both boundaries before comparing instants. A repeated hour must
    // not start a second occurrence. A skipped hour advances across the gap.
    const auto boundary = [&now](QDate date, int minute) {
        return QDateTime(date, QTime(minute / 60, minute % 60), now.timeZone(),
                         QDateTime::TransitionResolution::RelativeToBefore);
    };
    const auto today = now.date();
    const auto first = boundary(today, start);
    const auto day = now < first ? today.addDays(-1) : today;
    const auto until = boundary(day.addDays(end < start ? 1 : 0), end);
    return now >= boundary(day, start) && now < until ? until : QDateTime();
}

inline QDateTime dailyEnd(const KConfigGroup &group, const QDateTime &now)
{
    if (!group.readEntry("WaveSchedule", false))
        return {};
    return scheduledEnd(now, group.readEntry("WaveStart", 1320), group.readEntry("WaveEnd", 420));
}

inline bool active(const KConfigGroup &group, const QDateTime &now)
{
    return group.readEntry("Until", QDateTime()) > now
        || (dailyEnd(group, now).isValid() && !(group.readEntry("WavePausedUntil", QDateTime()) > now));
}

// Off cancels just this occurrence. Future scheduled days are unaffected.
inline void setManual(KConfigGroup group, const QDateTime &now, int minutes)
{
    const auto flags = KConfigBase::Persistent | KConfigBase::Notify;
    group.deleteEntry("WavePausedUntil", flags);
    if (minutes == 0) {
        group.deleteEntry("Until", flags);
        const auto end = dailyEnd(group, now);
        if (end.isValid())
            group.writeEntry("WavePausedUntil", end, flags);
    } else {
        group.writeEntry("Until", minutes < 0 ? QDateTime(QDate(2100, 1, 1), QTime(0, 0))
                                             : now.addSecs(60LL * minutes), flags);
    }
    group.sync();
}
}
