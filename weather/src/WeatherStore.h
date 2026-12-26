#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// What Weather keeps and knows outside its window: the forecasts it last fetched, kept on
// disk so that it shows the last weather when it is offline (and so that the desktop's
// Weather widgets, which read the same files, do too); whether Location Services is on, as
// Settings' Privacy & Security switches it (geoclue's configuration, and the answer kept for
// Weather in the portal's permission store); and where knighttimed last found the computer
// through GeoClue, for when GeoClue cannot be asked directly.
class WeatherStore : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Location Services is on, and Weather may use it.
    Q_PROPERTY(bool locationAllowed READ locationAllowed NOTIFY locationAllowedChanged)
    // Location Services as a whole is off (rather than Weather alone being refused).
    Q_PROPERTY(bool locationServicesOff READ locationServicesOff NOTIFY locationAllowedChanged)
    // Where knighttimed last put the computer ({latitude, longitude}), or empty.
    Q_PROPERTY(QVariantMap lastKnownLocation READ lastKnownLocation NOTIFY lastKnownLocationChanged)

public:
    explicit WeatherStore(QObject *parent = nullptr);

    bool locationAllowed() const;
    bool locationServicesOff() const;
    QVariantMap lastKnownLocation() const;

    // The forecast kept for a place ("here", or "<latitude>,<longitude>" to two places), as
    // the JSON it was written as; "" when there is none.
    Q_INVOKABLE QString readCache(const QString &key) const;
    Q_INVOKABLE void writeCache(const QString &key, const QString &json) const;
    // Opens Settings at Privacy & Security, where Location Services is switched on.
    Q_INVOKABLE void openLocationSettings() const;
    // Looks again at Location Services and at where the computer was last found.
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void locationAllowedChanged();
    void lastKnownLocationChanged();

private:
    QString cacheDir() const;

    bool m_servicesOff = false;
    bool m_refused = false;
    QVariantMap m_lastKnown;
    QFileSystemWatcher m_watcher;
};
