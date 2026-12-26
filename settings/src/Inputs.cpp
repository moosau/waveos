#include "Inputs.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QGuiApplication>
#include <QScreen>
#include <QVariantMap>

namespace
{
const QString service = QStringLiteral("org.kde.KWin");
const QString root = QStringLiteral("/org/kde/KWin/InputDevice");
const QString manager = QStringLiteral("org.kde.KWin.InputDeviceManager");
const QString device = QStringLiteral("org.kde.KWin.InputDevice");
const QString properties = QStringLiteral("org.freedesktop.DBus.Properties");

// What Settings shows or changes of a device. KWin has more; these are the ones a page uses.
const QStringList wanted = {
    QStringLiteral("name"),
    QStringLiteral("enabled"),
    QStringLiteral("isVirtual"),
    QStringLiteral("keyboard"),
    QStringLiteral("alphaNumericKeyboard"),
    QStringLiteral("pointer"),
    QStringLiteral("touchpad"),
    QStringLiteral("touch"),
    QStringLiteral("tabletTool"),
    QStringLiteral("tabletPad"),
    QStringLiteral("leftHanded"),
    QStringLiteral("supportsLeftHanded"),
    QStringLiteral("pointerAcceleration"),
    QStringLiteral("supportsPointerAcceleration"),
    QStringLiteral("pointerAccelerationProfileFlat"),
    QStringLiteral("supportsPointerAccelerationProfileFlat"),
    QStringLiteral("naturalScroll"),
    QStringLiteral("supportsNaturalScroll"),
    QStringLiteral("scrollFactor"),
    QStringLiteral("tapToClick"),
    QStringLiteral("tapFingerCount"),
    QStringLiteral("tapAndDrag"),
    QStringLiteral("disableWhileTyping"),
    QStringLiteral("supportsDisableWhileTyping"),
    QStringLiteral("disableEventsOnExternalMouse"),
    QStringLiteral("supportsDisableEventsOnExternalMouse"),
    QStringLiteral("scrollTwoFinger"),
    QStringLiteral("supportsScrollTwoFinger"),
    QStringLiteral("scrollEdge"),
    QStringLiteral("supportsScrollEdge"),
    QStringLiteral("clickMethodClickfinger"),
    QStringLiteral("supportsClickMethodClickfinger"),
    QStringLiteral("clickMethodAreas"),
    QStringLiteral("supportsClickMethodAreas"),
    QStringLiteral("middleEmulation"),
    QStringLiteral("supportsMiddleEmulation"),
    QStringLiteral("outputName"),
    QStringLiteral("mapToWorkspace"),
    QStringLiteral("rotation"),
    QStringLiteral("supportsRotation"),
    QStringLiteral("pressureCurve"),
};

QVariant readProperty(const QString &sysName, const QString &name)
{
    QDBusMessage get = QDBusMessage::createMethodCall(service, root + QLatin1Char('/') + sysName, properties, QStringLiteral("Get"));
    get.setArguments({device, name});
    const QDBusReply<QDBusVariant> reply = QDBusConnection::sessionBus().call(get, QDBus::Block, 2000);
    return reply.isValid() ? reply.value().variant() : QVariant();
}
}

Inputs::Inputs(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(service, root, manager, QStringLiteral("deviceAdded"), this, SLOT(deviceListChanged()));
    bus.connect(service, root, manager, QStringLiteral("deviceRemoved"), this, SLOT(deviceListChanged()));
    connect(qGuiApp, &QGuiApplication::screenAdded, this, &Inputs::changed);
    connect(qGuiApp, &QGuiApplication::screenRemoved, this, &Inputs::changed);
    refresh();
}

QVariantList Inputs::devices() const
{
    return m_devices;
}

QVariantList Inputs::screens() const
{
    QVariantList list;
    for (QScreen *screen : QGuiApplication::screens()) {
        const QString model = screen->model().isEmpty() ? screen->name() : screen->manufacturer() + QLatin1Char(' ') + screen->model();
        list.append(QVariantMap{{QStringLiteral("name"), screen->name()}, {QStringLiteral("label"), model.trimmed()}});
    }
    return list;
}

void Inputs::deviceListChanged()
{
    refresh();
}

void Inputs::refresh()
{
    QDBusMessage list = QDBusMessage::createMethodCall(service, root, properties, QStringLiteral("Get"));
    list.setArguments({manager, QStringLiteral("devicesSysNames")});
    const QDBusReply<QDBusVariant> names = QDBusConnection::sessionBus().call(list, QDBus::Block, 2000);

    m_devices.clear();
    if (names.isValid()) {
        const QStringList sysNames = names.value().variant().toStringList();
        for (const QString &sysName : sysNames) {
            QVariantMap entry{{QStringLiteral("sysName"), sysName}};
            for (const QString &name : wanted) {
                const QVariant value = readProperty(sysName, name);
                if (value.isValid()) {
                    entry.insert(name, value);
                }
            }
            m_devices.append(entry);
        }
    }
    Q_EMIT changed();
}

void Inputs::set(const QString &sysName, const QString &name, const QVariant &value)
{
    // KWin's setters take exactly their own type; a number from QML is a double.
    QVariant typed = value;
    for (QVariant &entry : m_devices) {
        QVariantMap map = entry.toMap();
        if (map.value(QStringLiteral("sysName")).toString() != sysName) {
            continue;
        }
        const QVariant current = map.value(name);
        if (current.isValid() && current.typeId() != typed.typeId()) {
            typed.convert(current.metaType());
        }
        map.insert(name, typed);
        entry = map;
    }

    QDBusMessage message = QDBusMessage::createMethodCall(service, root + QLatin1Char('/') + sysName, properties, QStringLiteral("Set"));
    message.setArguments({device, name, QVariant::fromValue(QDBusVariant(typed))});
    QDBusConnection::sessionBus().call(message, QDBus::Block, 2000);
    Q_EMIT changed();
}
