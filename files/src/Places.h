#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class KFilePlacesModel;

// What the sidebar's Locations lists: this computer's disk, the disks and memory sticks
// plugged in and the volumes mounted (KIO's places: KFilePlacesModel, which also mounts
// and ejects them), and the network.
class Places : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{title, url, symbol, index, ejectable, setupNeeded}]
    Q_PROPERTY(QVariantList locations READ locations NOTIFY locationsChanged)

public:
    explicit Places(QObject *parent = nullptr);

    QVariantList locations() const;

    // Mounts the place first if it must be; ready() gives where to go.
    Q_INVOKABLE void open(int index);
    Q_INVOKABLE void eject(int index);

Q_SIGNALS:
    void locationsChanged();
    void ready(const QString &url);
    void failed(const QString &message);

private:
    void update();

    KFilePlacesModel *m_places;
    QVariantList m_locations;
};
