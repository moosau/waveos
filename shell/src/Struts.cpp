#include "Struts.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCall>
#include <QList>

namespace
{
const QString plasmaService = QStringLiteral("org.kde.plasmashell");
const QString strutPath = QStringLiteral("/StrutManager");
const QString strutInterface = QStringLiteral("org.kde.PlasmaShell.StrutManager");
}

Struts::Struts(QObject *parent)
    : QObject(parent)
    , m_plasma(plasmaService, QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForRegistration)
{
    qDBusRegisterMetaType<QList<QRect>>();
    // Plasma forgets what it was told when it stops; tell it again when it is back.
    connect(&m_plasma, &QDBusServiceWatcher::serviceRegistered, this, [this] {
        for (auto it = m_free.cbegin(); it != m_free.cend(); ++it) {
            tell(it.key(), it.value());
        }
    });
}

void Struts::keepFree(const QString &screenName, const QRect &area)
{
    if (screenName.isEmpty() || !area.isValid() || m_free.value(screenName) == area) {
        return;
    }
    m_free.insert(screenName, area);
    tell(screenName, area);
}

void Struts::tell(const QString &screenName, const QRect &area) const
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    // Plasma keeps it under the name the shell has on the bus, and drops it when the
    // shell goes.
    const QString self = bus.baseService();

    QDBusMessage rect = QDBusMessage::createMethodCall(plasmaService, strutPath, strutInterface, QStringLiteral("setAvailableScreenRect"));
    rect << self << screenName << area;
    bus.asyncCall(rect);

    QDBusMessage region = QDBusMessage::createMethodCall(plasmaService, strutPath, strutInterface, QStringLiteral("setAvailableScreenRegion"));
    region << self << screenName << QVariant::fromValue(QList<QRect>{area});
    bus.asyncCall(region);
}
