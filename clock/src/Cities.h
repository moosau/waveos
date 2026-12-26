#pragma once

#include <QList>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

// The cities World Clock can show, from the time zone database the system already has
// (/usr/share/zoneinfo): zone.tab and zone1970.tab give each zone its principal city and
// that city's place on the globe, iso3166.tab the country's name. A city is its zone's
// last part ("America/Los_Angeles" is Los Angeles, in the United States).
class Cities : public QObject
{
    Q_OBJECT
    // The zone the computer is set to.
    Q_PROPERTY(QString localZone READ localZone CONSTANT)

public:
    explicit Cities(QObject *parent = nullptr);

    QString localZone() const;

    // Up to `limit` cities whose name, or country's, begins a word with `text`; those whose
    // name begins with it first. [{zone, city, country, latitude, longitude}].
    Q_INVOKABLE QVariantList search(const QString &text, int limit = 60) const;
    // One city by its zone, as search gives it; empty for a zone the database lacks.
    Q_INVOKABLE QVariantMap city(const QString &zone) const;
    // The city now: {time ("8:49 AM"), hour, minute, second (for the hands), day ("Today",
    // "Yesterday", "Tomorrow"), offset ("+6 HRS"), daytime, sunrise, sunset ("6:50 AM",
    // or "" where the sun does not rise or set today)}.
    Q_INVOKABLE QVariantMap now(const QString &zone) const;
    // Where the sun is overhead now, for the map's night: {latitude, longitude}.
    Q_INVOKABLE QVariantMap subsolarPoint() const;

private:
    struct City {
        QString zone;
        QString name;
        QString country;
        double latitude = 0;
        double longitude = 0;
    };
    void read(const QString &path, const QHash<QString, QString> &countries);
    QVariantMap toMap(const City &city) const;

    QList<City> m_cities;
    QHash<QString, int> m_byZone;
};
