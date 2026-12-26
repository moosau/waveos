#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>

// Bluetooth for Control Center, through BlueZ on the system bus: whether there is an
// adapter, whether it is on, and the devices paired with it, to connect or disconnect.
// Finding and pairing new devices is Settings' (settings/src/Bluetooth.cpp); Control
// Center, as WaveOS's, lists only what is paired already.
//
// BlueZ runs only where there is an adapter. Where there is none (the VM, a desktop with
// no radio) `available` is false, and Control Center says Bluetooth is not available, as
// WaveOS's Bluetooth menu does on a computer without it.
class Bluetooth : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(bool powered READ powered NOTIFY changed)
    // [{path, name, icon, connected, busy, battery}], connected ones first, then by name.
    Q_PROPERTY(QVariantList devices READ devices NOTIFY changed)
    // While Control Center is open it is read every few seconds, so a device that
    // connects by itself shows; otherwise once a minute.
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)

public:
    explicit Bluetooth(QObject *parent = nullptr);

    bool available() const;
    bool powered() const;
    QVariantList devices() const;
    bool active() const;
    void setActive(bool active);

    Q_INVOKABLE void setPowered(bool on);
    Q_INVOKABLE void connectDevice(const QString &path);
    Q_INVOKABLE void disconnectDevice(const QString &path);
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();
    void activeChanged();

private:
    void callDevice(const QString &path, const QString &method);

    QString m_adapter;
    bool m_powered = false;
    QVariantList m_devices;
    QStringList m_busy;
    bool m_active = false;
    QTimer m_poll;
};
