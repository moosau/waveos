#pragma once

#include <QColor>
#include <QObject>
#include <QPointF>
#include <QQuickPaintedItem>
#include <QStringList>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// The time zone the computer keeps its clock in, and every one it could, from systemd's
// timedated (its tool, timedatectl), as Settings > Date & Time reads and sets it. Setting
// one is allowed without a password for an administrator at the computer, and asks for
// one otherwise. Nothing here waits for the tool; what it says arrives when it has said it.
class TimeZones : public QObject
{
    Q_OBJECT
    // The zone in use, by its name in the zone database ("Europe/Paris").
    Q_PROPERTY(QString zone READ zone NOTIFY zoneChanged)
    // Every zone timedated accepts.
    Q_PROPERTY(QStringList zones READ zones NOTIFY zonesChanged)
    // A zone is being set.
    Q_PROPERTY(bool setting READ setting NOTIFY zoneChanged)
    // What went wrong the last time a zone was set, or nothing.
    Q_PROPERTY(QString trouble READ trouble NOTIFY zoneChanged)

public:
    explicit TimeZones(QObject *parent = nullptr);

    QString zone() const;
    QStringList zones() const;
    bool setting() const;
    QString trouble() const;

    Q_INVOKABLE void choose(const QString &zone);
    // A zone's city ("New York") and the region it is in ("America"), as people read them.
    Q_INVOKABLE static QString cityOf(const QString &zone);
    Q_INVOKABLE static QString regionOf(const QString &zone);
    // A zone's time as people name it ("Central European Standard Time"), and its offset
    // from UTC as a clock shows it ("GMT+1").
    Q_INVOKABLE static QString nameOf(const QString &zone);
    Q_INVOKABLE static QString offsetOf(const QString &zone);
    // The zones whose city starts with what is typed, then those it is in, at most `most`:
    // [{zone, city, region}].
    Q_INVOKABLE QVariantList search(const QString &typed, int most = 8) const;

Q_SIGNALS:
    void zoneChanged();
    void zonesChanged();

private:
    void readZone();

    QString m_zone;
    QStringList m_zones;
    QString m_setting;
    QString m_trouble;
};

// The world as the time zones divide it, drawn flat (longitude across, latitude down,
// from far north to far south, the poles left out), for choosing a zone by where it is.
// The zones' shapes are Plasma's own
// (timezonefiles/timezones.json, what its clock's map draws); where each zone's city is,
// the zone database's (zoneinfo/zone1970.tab and zone.tab). The zone chosen is filled in
// one colour, the others with the same time now in a lighter one, the rest of the land
// in another.
class ZoneMap : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString zone READ zone WRITE setZone NOTIFY lookChanged)
    Q_PROPERTY(QColor landColor MEMBER m_land NOTIFY lookChanged)
    Q_PROPERTY(QColor bandColor MEMBER m_band NOTIFY lookChanged)
    Q_PROPERTY(QColor chosenColor MEMBER m_chosen NOTIFY lookChanged)
    Q_PROPERTY(QColor borderColor MEMBER m_border NOTIFY lookChanged)
    // How tall the map is for its width, for laying it out.
    Q_PROPERTY(qreal aspect READ aspect CONSTANT)

public:
    explicit ZoneMap(QQuickItem *parent = nullptr);

    QString zone() const;
    void setZone(const QString &zone);
    qreal aspect() const;

    void paint(QPainter *painter) override;

    // The zone at a point of the map, or nothing over the sea.
    Q_INVOKABLE QString zoneAt(qreal x, qreal y) const;
    // Where a zone's city is on the map; (-1, -1) for a zone with no place.
    Q_INVOKABLE QPointF placeOf(const QString &zone) const;

Q_SIGNALS:
    void lookChanged();

private:
    // From longitude and latitude to the map's points, and back.
    QPointF toMap(const QPointF &lonLat) const;
    QPointF fromMap(const QPointF &point) const;

    QString m_zone;
    QColor m_land;
    QColor m_band;
    QColor m_chosen;
    QColor m_border;
};
