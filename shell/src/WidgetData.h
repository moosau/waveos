#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// What the widgets show that QML cannot find out on its own: the time in other places
// (the system's time zone database, for World Clock), the pictures in ~/Pictures (for
// Photos), and where the computer is (for Weather). Nothing here is made up: where there
// is no answer, the widget is told so and says so.
class WidgetData : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // The pictures under ~/Pictures, as file URLs, in a fixed order; screenshots are left
    // out, as Photos' featured pictures leave them out.
    Q_PROPERTY(QStringList photos READ photos NOTIFY photosChanged)
    // Where the computer is, as knighttimed last found it through GeoClue for Night Shift
    // ({latitude, longitude}), or empty when it does not know.
    Q_PROPERTY(QVariantMap location READ location NOTIFY locationChanged)

public:
    explicit WidgetData(QObject *parent = nullptr);

    QStringList photos() const;
    QVariantMap location() const;

    // How far ahead of UTC a time zone (Asia/Tokyo) is now, in seconds; 0 for one the
    // system does not have.
    Q_INVOKABLE int offset(const QString &zone) const;
    // The system's own time zone (Europe/Paris).
    Q_INVOKABLE QString localZone() const;
    // Every place the time zone database names a zone after, for choosing a clock's city:
    // [{zone: "America/New_York", city: "New York", region: "America"}], by city.
    Q_INVOKABLE QVariantList zones() const;
    // A zone's city, as people write it: "New York" for America/New_York.
    Q_INVOKABLE QString cityOf(const QString &zone) const;
    // The forecast the Weather app last fetched for a place ("here", or "<latitude>,<longitude>"
    // to two places), as it keeps it in ~/.cache/waveos/weather: what the widgets show while
    // Open-Meteo cannot be reached. "" when there is none.
    Q_INVOKABLE QString weatherCache(const QString &key) const;
    // Looks again: at ~/Pictures, and at where the computer is.
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void photosChanged();
    void locationChanged();

private:
    void findPhotos();
    void readLocation();

    QStringList m_photos;
    QVariantMap m_location;
};
