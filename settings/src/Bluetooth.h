#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>

// Bluetooth through BlueZ: the adapter, whether it is on, and the devices it knows of
// or finds nearby. Pairing asks the agent the desktop already runs (BlueDevil) for any
// code to confirm.
class Bluetooth : public QObject
{
    Q_OBJECT
    // There is an adapter to use.
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(bool powered READ powered NOTIFY changed)
    Q_PROPERTY(bool discovering READ discovering NOTIFY changed)
    // The name others see this computer by.
    Q_PROPERTY(QString alias READ alias NOTIFY changed)
    // [{path, name, icon, paired, connected, busy}], paired devices first.
    Q_PROPERTY(QVariantList devices READ devices NOTIFY changed)
    // While a page shows Bluetooth, it is looked at often and nearby devices are sought.
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // What went wrong the last time something was asked of a device, or "".
    Q_PROPERTY(QString problem READ problem NOTIFY changed)

public:
    explicit Bluetooth(QObject *parent = nullptr);

    bool available() const;
    bool powered() const;
    bool discovering() const;
    QString alias() const;
    QVariantList devices() const;
    bool active() const;
    void setActive(bool active);
    QString problem() const;

    Q_INVOKABLE void setPowered(bool on);
    Q_INVOKABLE void connectDevice(const QString &path);
    Q_INVOKABLE void disconnectDevice(const QString &path);
    Q_INVOKABLE void forget(const QString &path);
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();
    void activeChanged();

private:
    void callDevice(const QString &path, const QString &method, const QString &doing);
    void setDiscovery(bool on);

    QString m_adapter;
    bool m_powered = false;
    bool m_discovering = false;
    QString m_alias;
    QVariantList m_devices;
    QStringList m_busy;
    bool m_active = false;
    QString m_problem;
    QTimer m_poll;
};
