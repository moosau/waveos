#include "Cities.h"

#include <QDateTime>
#include <QFile>
#include <QLocale>
#include <QRegularExpression>
#include <QTimeZone>
#include <QtMath>

#include <algorithm>
#include <cmath>

namespace
{
const QString zoneinfo = QStringLiteral("/usr/share/zoneinfo/");

// "+4230" or "+423000": degrees, minutes and perhaps seconds, of `degreeDigits` digits.
double angle(const QString &text, int degreeDigits)
{
    const double sign = text.startsWith(QLatin1Char('-')) ? -1 : 1;
    const QString digits = text.mid(1);
    const double degrees = digits.left(degreeDigits).toDouble();
    const double minutes = digits.mid(degreeDigits, 2).toDouble();
    const double seconds = digits.size() > degreeDigits + 2 ? digits.mid(degreeDigits + 2, 2).toDouble() : 0;
    return sign * (degrees + minutes / 60 + seconds / 3600);
}

// The time as the system writes it, with an ordinary space before AM and PM.
QString shortTime(const QTime &time)
{
    QString text = QLocale::system().toString(time, QLocale::ShortFormat);
    text.replace(QChar(0x202F), QLatin1Char(' '));
    return text;
}

// The sun on a day of the year: the equation of time (minutes) and its declination
// (radians), by NOAA's approximation, at `hour` UTC.
void sunOn(int dayOfYear, double hour, double *equationOfTime, double *declination)
{
    const double g = 2 * M_PI / 365 * (dayOfYear - 1 + (hour - 12) / 24);
    *equationOfTime = 229.18 * (0.000075 + 0.001868 * std::cos(g) - 0.032077 * std::sin(g)
                                - 0.014615 * std::cos(2 * g) - 0.040849 * std::sin(2 * g));
    *declination = 0.006918 - 0.399912 * std::cos(g) + 0.070257 * std::sin(g) - 0.006758 * std::cos(2 * g)
                   + 0.000907 * std::sin(2 * g) - 0.002697 * std::cos(3 * g) + 0.00148 * std::sin(3 * g);
}
}

Cities::Cities(QObject *parent)
    : QObject(parent)
{
    QHash<QString, QString> countries;
    QFile names(zoneinfo + QStringLiteral("iso3166.tab"));
    if (names.open(QIODevice::ReadOnly | QIODevice::Text)) {
        while (!names.atEnd()) {
            const QString line = QString::fromUtf8(names.readLine()).trimmed();
            if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) {
                continue;
            }
            const QStringList fields = line.split(QLatin1Char('\t'));
            if (fields.size() >= 2) {
                countries.insert(fields.at(0), fields.at(1));
            }
        }
    }
    // zone.tab has a zone for every country, zone1970.tab the ones shared by several.
    read(zoneinfo + QStringLiteral("zone.tab"), countries);
    read(zoneinfo + QStringLiteral("zone1970.tab"), countries);
    std::sort(m_cities.begin(), m_cities.end(), [](const City &a, const City &b) {
        return QString::localeAwareCompare(a.name, b.name) < 0;
    });
    for (int i = 0; i < m_cities.size(); ++i) {
        m_byZone.insert(m_cities.at(i).zone, i);
    }
}

void Cities::read(const QString &path, const QHash<QString, QString> &countries)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return;
    }
    static const QRegularExpression place(QStringLiteral("^([+-]\\d{4,6})([+-]\\d{5,7})$"));
    while (!file.atEnd()) {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) {
            continue;
        }
        const QStringList fields = line.split(QLatin1Char('\t'));
        if (fields.size() < 3) {
            continue;
        }
        const QString zone = fields.at(2);
        bool known = false;
        for (const City &each : std::as_const(m_cities)) {
            if (each.zone == zone) {
                known = true;
                break;
            }
        }
        const QRegularExpressionMatch match = place.match(fields.at(1));
        if (known || !match.hasMatch() || !QTimeZone(zone.toUtf8()).isValid()) {
            continue;
        }
        City city;
        city.zone = zone;
        city.name = zone.section(QLatin1Char('/'), -1).replace(QLatin1Char('_'), QLatin1Char(' '));
        city.country = countries.value(fields.at(0).section(QLatin1Char(','), 0, 0));
        city.latitude = angle(match.captured(1), 2);
        city.longitude = angle(match.captured(2), 3);
        m_cities.append(city);
    }
}

QString Cities::localZone() const
{
    return QString::fromUtf8(QTimeZone::systemTimeZoneId());
}

QVariantMap Cities::toMap(const City &city) const
{
    return {
        {QStringLiteral("zone"), city.zone},
        {QStringLiteral("city"), city.name},
        {QStringLiteral("country"), city.country},
        {QStringLiteral("latitude"), city.latitude},
        {QStringLiteral("longitude"), city.longitude},
    };
}

QVariantList Cities::search(const QString &text, int limit) const
{
    const QString wanted = text.trimmed();
    QVariantList first;
    QVariantList then;
    for (const City &city : m_cities) {
        if (wanted.isEmpty() || city.name.startsWith(wanted, Qt::CaseInsensitive)) {
            first.append(toMap(city));
        } else if (city.name.contains(QLatin1Char(' ') + wanted, Qt::CaseInsensitive)
                   || city.country.startsWith(wanted, Qt::CaseInsensitive)
                   || city.country.contains(QLatin1Char(' ') + wanted, Qt::CaseInsensitive)) {
            then.append(toMap(city));
        }
        if (first.size() >= limit) {
            break;
        }
    }
    first.append(then);
    return first.mid(0, limit);
}

QVariantMap Cities::city(const QString &zone) const
{
    const auto found = m_byZone.constFind(zone);
    if (found != m_byZone.constEnd()) {
        return toMap(m_cities.at(*found));
    }
    // A zone the tables leave out (one only linked to another): its name, with no place.
    if (QTimeZone(zone.toUtf8()).isValid()) {
        City city;
        city.zone = zone;
        city.name = zone.section(QLatin1Char('/'), -1).replace(QLatin1Char('_'), QLatin1Char(' '));
        QVariantMap map = toMap(city);
        map.insert(QStringLiteral("unplaced"), true);
        return map;
    }
    return {};
}

QVariantMap Cities::now(const QString &zone) const
{
    const QTimeZone tz(zone.toUtf8());
    const QDateTime utc = QDateTime::currentDateTimeUtc();
    const QDateTime there = utc.toTimeZone(tz.isValid() ? tz : QTimeZone::systemTimeZone());
    const QDateTime here = utc.toLocalTime();

    // The difference from here, in hours, as World Clock writes it: "+1 HR", "-2 HRS",
    // "+5:30 HRS".
    const int seconds = there.offsetFromUtc() - here.offsetFromUtc();
    const int minutes = std::abs(seconds) / 60;
    QString offset = QString(seconds < 0 ? QStringLiteral("-") : QStringLiteral("+")) + QString::number(minutes / 60);
    if (minutes % 60 != 0) {
        offset += QStringLiteral(":%1").arg(minutes % 60, 2, 10, QLatin1Char('0'));
    }
    offset += minutes == 60 ? QStringLiteral(" HR") : QStringLiteral(" HRS");

    const qint64 days = here.date().daysTo(there.date());
    const QString day = days == 0 ? QStringLiteral("Today") : days < 0 ? QStringLiteral("Yesterday") : QStringLiteral("Tomorrow");

    QVariantMap result{
        {QStringLiteral("time"), shortTime(there.time())},
        {QStringLiteral("hour"), there.time().hour()},
        {QStringLiteral("minute"), there.time().minute()},
        {QStringLiteral("second"), there.time().second()},
        {QStringLiteral("day"), day},
        {QStringLiteral("offset"), offset},
        {QStringLiteral("sunrise"), QString()},
        {QStringLiteral("sunset"), QString()},
    };

    // Sunrise and sunset there today, and whether it is light: by the city's place.
    const auto found = m_byZone.constFind(zone);
    bool daytime = there.time().hour() >= 6 && there.time().hour() < 18;
    if (found != m_byZone.constEnd()) {
        const City &city = m_cities.at(*found);
        double equation = 0;
        double declination = 0;
        sunOn(there.date().dayOfYear(), 12 - city.longitude / 15, &equation, &declination);
        const double latitude = qDegreesToRadians(city.latitude);
        const double cosine = std::cos(qDegreesToRadians(90.833)) / (std::cos(latitude) * std::cos(declination))
                              - std::tan(latitude) * std::tan(declination);
        if (cosine > 1) {
            daytime = false; // the sun stays down all day (polar night)
        } else if (cosine < -1) {
            daytime = true; // the midnight sun
        } else {
            const double hourAngle = qRadiansToDegrees(std::acos(cosine));
            const QDateTime midnight(there.date(), QTime(0, 0), QTimeZone::UTC);
            const QDateTime rise = midnight.addSecs(qRound64((720 - 4 * (city.longitude + hourAngle) - equation) * 60)).toTimeZone(tz);
            const QDateTime set = midnight.addSecs(qRound64((720 - 4 * (city.longitude - hourAngle) - equation) * 60)).toTimeZone(tz);
            result.insert(QStringLiteral("sunrise"), shortTime(rise.time()));
            result.insert(QStringLiteral("sunset"), shortTime(set.time()));
            const QTime t = there.time();
            daytime = rise.time() < set.time() ? (t >= rise.time() && t < set.time()) : (t >= rise.time() || t < set.time());
        }
    }
    result.insert(QStringLiteral("daytime"), daytime);
    return result;
}

QVariantMap Cities::subsolarPoint() const
{
    const QDateTime utc = QDateTime::currentDateTimeUtc();
    const double hour = utc.time().msecsSinceStartOfDay() / 3600000.0;
    double equation = 0;
    double declination = 0;
    sunOn(utc.date().dayOfYear(), hour, &equation, &declination);
    double longitude = (720 - hour * 60 - equation) / 4;
    while (longitude < -180) {
        longitude += 360;
    }
    while (longitude > 180) {
        longitude -= 360;
    }
    return {{QStringLiteral("latitude"), qRadiansToDegrees(declination)}, {QStringLiteral("longitude"), longitude}};
}
