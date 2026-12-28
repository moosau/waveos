#include "Bluetooth.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QVariantMap>

#include <algorithm>

using Interfaces = QMap<QString, QVariantMap>;
using Objects = QMap<QDBusObjectPath, Interfaces>;
Q_DECLARE_METATYPE(Interfaces)
Q_DECLARE_METATYPE(Objects)

namespace
{
const QString service = QStringLiteral("org.bluez");
const QString adapterInterface = QStringLiteral("org.bluez.Adapter1");
const QString deviceInterface = QStringLiteral("org.bluez.Device1");
const QString properties = QStringLiteral("org.freedesktop.DBus.Properties");

QDBusConnection bus()
{
    return QDBusConnection::systemBus();
}

// BlueZ is started by the system when there is an adapter; asking for it otherwise
// makes the bus try to start it and wait half a minute.
bool running()
{
    return bus().interface() && bus().interface()->isServiceRegistered(service);
}

void writeProperty(const QString &path, const QString &interface, const QString &name, const QVariant &value)
{
    QDBusMessage message = QDBusMessage::createMethodCall(service, path, properties, QStringLiteral("Set"));
    message.setArguments({interface, name, QVariant::fromValue(QDBusVariant(value))});
    bus().asyncCall(message);
}
}

Bluetooth::Bluetooth(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<Interfaces>();
    qDBusRegisterMetaType<Objects>();
    m_poll.setInterval(2000);
    connect(&m_poll, &QTimer::timeout, this, &Bluetooth::refresh);
    refresh();
}

bool Bluetooth::available() const
{
    return !m_adapter.isEmpty();
}

bool Bluetooth::powered() const
{
    return m_powered;
}

bool Bluetooth::discovering() const
{
    return m_discovering;
}

QString Bluetooth::alias() const
{
    return m_alias;
}

QVariantList Bluetooth::devices() const
{
    return m_devices;
}

bool Bluetooth::active() const
{
    return m_active;
}

QString Bluetooth::problem() const
{
    return m_problem;
}

void Bluetooth::setActive(bool active)
{
    if (m_active == active) {
        return;
    }
    m_active = active;
    if (active) {
        refresh();
        m_poll.start();
    } else {
        m_poll.stop();
    }
    setDiscovery(active && m_powered);
    Q_EMIT activeChanged();
}

void Bluetooth::refresh()
{
    if (!running()) {
        if (!m_adapter.isEmpty() || !m_devices.isEmpty()) {
            m_adapter.clear();
            m_devices.clear();
            Q_EMIT changed();
        }
        return;
    }
    const QDBusMessage call = QDBusMessage::createMethodCall(service, QStringLiteral("/"), QStringLiteral("org.freedesktop.DBus.ObjectManager"), QStringLiteral("GetManagedObjects"));
    auto *watcher = new QDBusPendingCallWatcher(bus().asyncCall(call, 3000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        const QDBusPendingReply<Objects> reply = *watcher;
        if (reply.isError()) {
            return;
        }
        const Objects objects = reply.value();
        const bool wasPowered = m_powered;
        m_adapter.clear();
        QVariantList found;
        for (auto object = objects.cbegin(); object != objects.cend(); ++object) {
            const Interfaces &interfaces = object.value();
            if (m_adapter.isEmpty() && interfaces.contains(adapterInterface)) {
                const QVariantMap adapter = interfaces.value(adapterInterface);
                m_adapter = object.key().path();
                m_powered = adapter.value(QStringLiteral("Powered")).toBool();
                m_discovering = adapter.value(QStringLiteral("Discovering")).toBool();
                m_alias = adapter.value(QStringLiteral("Alias")).toString();
            }
            if (!interfaces.contains(deviceInterface)) {
                continue;
            }
            // With more than one adapter, each has its own devices; only this one's count.
            // Devices are kept after the adapter in the list, so it is known by then.
            const QString adapterOf = interfaces.value(deviceInterface).value(QStringLiteral("Adapter")).value<QDBusObjectPath>().path();
            if (!m_adapter.isEmpty() && !adapterOf.isEmpty() && adapterOf != m_adapter) {
                continue;
            }
            const QVariantMap device = interfaces.value(deviceInterface);
            const bool paired = device.value(QStringLiteral("Paired")).toBool();
            const QString name = device.value(QStringLiteral("Alias"), device.value(QStringLiteral("Name"))).toString();
            // A device nearby that has not said its name is only an address; WaveOS leaves
            // those out until it does.
            if (!paired && !device.contains(QStringLiteral("Name"))) {
                continue;
            }
            const QString icon = device.value(QStringLiteral("Icon")).toString();
            found.append(QVariantMap{
                {QStringLiteral("path"), object.key().path()},
                {QStringLiteral("name"), name},
                {QStringLiteral("icon"), icon.isEmpty() ? QStringLiteral("network-bluetooth-symbolic") : icon + QStringLiteral("-symbolic")},
                {QStringLiteral("paired"), paired},
                {QStringLiteral("connected"), device.value(QStringLiteral("Connected")).toBool()},
                {QStringLiteral("busy"), m_busy.contains(object.key().path())},
            });
        }
        std::sort(found.begin(), found.end(), [](const QVariant &a, const QVariant &b) {
            const QVariantMap left = a.toMap();
            const QVariantMap right = b.toMap();
            if (left.value(QStringLiteral("paired")) != right.value(QStringLiteral("paired"))) {
                return left.value(QStringLiteral("paired")).toBool();
            }
            return left.value(QStringLiteral("name")).toString().localeAwareCompare(right.value(QStringLiteral("name")).toString()) < 0;
        });
        m_devices = found;
        if (m_active && m_powered && !wasPowered) {
            setDiscovery(true);
        }
        Q_EMIT changed();
    });
}

void Bluetooth::setPowered(bool on)
{
    if (m_adapter.isEmpty()) {
        return;
    }
    writeProperty(m_adapter, adapterInterface, QStringLiteral("Powered"), on);
    m_powered = on;
    Q_EMIT changed();
    if (m_active) {
        setDiscovery(on);
    }
}

void Bluetooth::setDiscovery(bool on)
{
    if (m_adapter.isEmpty() || on == m_discovering) {
        return;
    }
    bus().asyncCall(QDBusMessage::createMethodCall(service, m_adapter, adapterInterface, on ? QStringLiteral("StartDiscovery") : QStringLiteral("StopDiscovery")));
}

void Bluetooth::callDevice(const QString &path, const QString &method, const QString &doing)
{
    m_busy.append(path);
    m_problem.clear();
    refresh();
    // Pairing waits for the person to confirm a code on both devices.
    auto *watcher = new QDBusPendingCallWatcher(bus().asyncCall(QDBusMessage::createMethodCall(service, path, deviceInterface, method), 60000), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, path, method, doing] {
        watcher->deleteLater();
        m_busy.removeAll(path);
        if (watcher->isError()) {
            m_problem = QStringLiteral("Could not %1. Make sure the device is on and nearby.").arg(doing);
        } else if (method == QLatin1String("Pair")) {
            // Trusted, it may connect again by itself, as WaveOS lets a paired device do.
            writeProperty(path, deviceInterface, QStringLiteral("Trusted"), true);
            bus().asyncCall(QDBusMessage::createMethodCall(service, path, deviceInterface, QStringLiteral("Connect")));
        }
        refresh();
    });
}

void Bluetooth::connectDevice(const QString &path)
{
    for (const QVariant &entry : std::as_const(m_devices)) {
        const QVariantMap device = entry.toMap();
        if (device.value(QStringLiteral("path")) == path) {
            callDevice(path, device.value(QStringLiteral("paired")).toBool() ? QStringLiteral("Connect") : QStringLiteral("Pair"), QStringLiteral("connect"));
            return;
        }
    }
}

void Bluetooth::disconnectDevice(const QString &path)
{
    callDevice(path, QStringLiteral("Disconnect"), QStringLiteral("disconnect"));
}

void Bluetooth::forget(const QString &path)
{
    if (m_adapter.isEmpty()) {
        return;
    }
    QDBusMessage message = QDBusMessage::createMethodCall(service, m_adapter, adapterInterface, QStringLiteral("RemoveDevice"));
    message.setArguments({QVariant::fromValue(QDBusObjectPath(path))});
    bus().asyncCall(message);
    refresh();
}
