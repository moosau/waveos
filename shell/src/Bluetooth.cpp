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
const QString batteryInterface = QStringLiteral("org.bluez.Battery1");
const QString properties = QStringLiteral("org.freedesktop.DBus.Properties");

// How often it is read while Control Center is open, and otherwise.
const int activeInterval = 2500;
const int idleInterval = 60000;
// Connecting waits for the device to answer, which a headset may take a while to do.
const int connectTimeout = 30000;

QDBusConnection bus()
{
    return QDBusConnection::systemBus();
}

// BlueZ is started by the system when there is an adapter; asked for when it is not
// running, the bus would start it and wait half a minute for an adapter that is not there.
bool running()
{
    return bus().interface() && bus().interface()->isServiceRegistered(service);
}
}

Bluetooth::Bluetooth(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<Interfaces>();
    qDBusRegisterMetaType<Objects>();
    m_poll.setInterval(idleInterval);
    connect(&m_poll, &QTimer::timeout, this, &Bluetooth::refresh);
    m_poll.start();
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

QVariantList Bluetooth::devices() const
{
    return m_devices;
}

bool Bluetooth::active() const
{
    return m_active;
}

void Bluetooth::setActive(bool active)
{
    if (m_active == active) {
        return;
    }
    m_active = active;
    m_poll.setInterval(active ? activeInterval : idleInterval);
    if (active) {
        refresh();
    }
    Q_EMIT activeChanged();
}

void Bluetooth::refresh()
{
    if (!running()) {
        if (!m_adapter.isEmpty() || !m_devices.isEmpty()) {
            m_adapter.clear();
            m_devices.clear();
            m_powered = false;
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
        QString adapter;
        bool powered = false;
        for (auto object = objects.cbegin(); object != objects.cend(); ++object) {
            if (object.value().contains(adapterInterface)) {
                adapter = object.key().path();
                powered = object.value().value(adapterInterface).value(QStringLiteral("Powered")).toBool();
                break;
            }
        }
        QVariantList found;
        for (auto object = objects.cbegin(); object != objects.cend(); ++object) {
            if (!object.value().contains(deviceInterface)) {
                continue;
            }
            const QVariantMap device = object.value().value(deviceInterface);
            // Only the paired devices of the adapter in use, as WaveOS's Control Center lists.
            const QString adapterOf = device.value(QStringLiteral("Adapter")).value<QDBusObjectPath>().path();
            if (!device.value(QStringLiteral("Paired")).toBool() || (!adapterOf.isEmpty() && adapterOf != adapter)) {
                continue;
            }
            const QString icon = device.value(QStringLiteral("Icon")).toString();
            found.append(QVariantMap{
                {QStringLiteral("path"), object.key().path()},
                {QStringLiteral("name"), device.value(QStringLiteral("Alias"), device.value(QStringLiteral("Name"))).toString()},
                // BlueZ names the kind as the icon themes do: audio-headphones, input-mouse.
                {QStringLiteral("icon"), icon.isEmpty() ? QStringLiteral("bluetooth") : icon},
                {QStringLiteral("connected"), device.value(QStringLiteral("Connected")).toBool()},
                {QStringLiteral("busy"), m_busy.contains(object.key().path())},
                // Its charge, 0 to 100, from BlueZ's Battery1 when the device reports one
                // (the widgets' Battery shows it); -1 when it does not.
                {QStringLiteral("battery"), object.value().contains(batteryInterface)
                     ? object.value().value(batteryInterface).value(QStringLiteral("Percentage")).toInt() : -1},
            });
        }
        std::sort(found.begin(), found.end(), [](const QVariant &a, const QVariant &b) {
            const QVariantMap left = a.toMap();
            const QVariantMap right = b.toMap();
            if (left.value(QStringLiteral("connected")) != right.value(QStringLiteral("connected"))) {
                return left.value(QStringLiteral("connected")).toBool();
            }
            return left.value(QStringLiteral("name")).toString().localeAwareCompare(right.value(QStringLiteral("name")).toString()) < 0;
        });
        if (adapter != m_adapter || powered != m_powered || found != m_devices) {
            m_adapter = adapter;
            m_powered = powered;
            m_devices = found;
            Q_EMIT changed();
        }
    });
}

void Bluetooth::setPowered(bool on)
{
    if (m_adapter.isEmpty()) {
        return;
    }
    QDBusMessage message = QDBusMessage::createMethodCall(service, m_adapter, properties, QStringLiteral("Set"));
    message.setArguments({adapterInterface, QStringLiteral("Powered"), QVariant::fromValue(QDBusVariant(on))});
    auto *watcher = new QDBusPendingCallWatcher(bus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        refresh();
    });
    // Shown at once; BlueZ's word follows.
    m_powered = on;
    Q_EMIT changed();
}

void Bluetooth::callDevice(const QString &path, const QString &method)
{
    if (m_busy.contains(path)) {
        return;
    }
    m_busy.append(path);
    for (QVariant &entry : m_devices) {
        QVariantMap device = entry.toMap();
        if (device.value(QStringLiteral("path")) == path) {
            device.insert(QStringLiteral("busy"), true);
            entry = device;
        }
    }
    Q_EMIT changed();
    auto *watcher = new QDBusPendingCallWatcher(bus().asyncCall(QDBusMessage::createMethodCall(service, path, deviceInterface, method), connectTimeout), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, path] {
        watcher->deleteLater();
        m_busy.removeAll(path);
        refresh();
    });
}

void Bluetooth::connectDevice(const QString &path)
{
    callDevice(path, QStringLiteral("Connect"));
}

void Bluetooth::disconnectDevice(const QString &path)
{
    callDevice(path, QStringLiteral("Disconnect"));
}
