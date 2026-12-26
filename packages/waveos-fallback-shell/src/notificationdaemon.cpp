#include "notificationdaemon.h"
#include "waveosprefs.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDebug>
#include <QTime>

NotificationServer::NotificationServer(WaveOSPrefs *prefs, QObject *parent)
    : QDBusVirtualObject(parent)
    , m_prefs(prefs)
{
    m_dnd = m_prefs->dnd();
    m_expireTimer.setInterval(300);
    connect(&m_expireTimer, &QTimer::timeout, this, &NotificationServer::expireToasts);
    connect(m_prefs, &WaveOSPrefs::dndChanged, this, [this]() {
        const bool d = m_prefs->dnd();
        if (d == m_dnd)
            return;
        m_dnd = d;
        if (d) {
            m_toastIds.clear();
            emit toastsChanged();
        }
        emit dndChanged();
    });
}

QString NotificationServer::introspect(const QString &path) const
{
    Q_UNUSED(path);
    return QStringLiteral(R"XML(
<interface name="org.freedesktop.Notifications">
  <method name="Notify">
    <arg name="app_name" type="s" direction="in"/>
    <arg name="replaces_id" type="u" direction="in"/>
    <arg name="app_icon" type="s" direction="in"/>
    <arg name="summary" type="s" direction="in"/>
    <arg name="body" type="s" direction="in"/>
    <arg name="actions" type="as" direction="in"/>
    <arg name="hints" type="a{sv}" direction="in"/>
    <arg name="expire_timeout" type="i" direction="in"/>
    <arg name="id" type="u" direction="out"/>
  </method>
  <method name="CloseNotification">
    <arg name="id" type="u" direction="in"/>
  </method>
  <method name="GetCapabilities">
    <arg name="capabilities" type="as" direction="out"/>
  </method>
  <method name="GetServerInformation">
    <arg name="name" type="s" direction="out"/>
    <arg name="vendor" type="s" direction="out"/>
    <arg name="version" type="s" direction="out"/>
    <arg name="spec_version" type="s" direction="out"/>
  </method>
  <signal name="NotificationClosed">
    <arg name="id" type="u"/>
    <arg name="reason" type="u"/>
  </signal>
  <signal name="ActionInvoked">
    <arg name="id" type="u"/>
    <arg name="action_key" type="s"/>
  </signal>
</interface>
)XML");
}

bool NotificationServer::handleMessage(const QDBusMessage &message, const QDBusConnection &connection)
{
    if (message.interface() != QLatin1String("org.freedesktop.Notifications"))
        return false;

    const QList<QVariant> args = message.arguments();

    if (message.member() == QLatin1String("Notify")) {
        const QString appName = args.value(0).toString();
        const uint replacesId = args.value(1).toUInt();
        const QString appIcon = args.value(2).toString();
        const QString summary = args.value(3).toString();
        const QString body = args.value(4).toString();
        const QStringList actions = qdbus_cast<QStringList>(args.value(5));
        const int timeout = args.value(7).toInt();
        const uint id = addNote(appName, replacesId, appIcon, summary, body, actions, timeout);
        connection.send(message.createReply(id));
        return true;
    }
    if (message.member() == QLatin1String("CloseNotification")) {
        const uint id = args.value(0).toUInt();
        const int idx = indexOf(id);
        if (idx >= 0) {
            m_history.removeAt(idx);
            m_toastIds.removeAll(id);
            emit toastsChanged();
            emit notificationsChanged();
            sendClosed(id, 3);
        }
        connection.send(message.createReply());
        return true;
    }
    if (message.member() == QLatin1String("GetCapabilities")) {
        connection.send(message.createReply(QStringList{QStringLiteral("actions"), QStringLiteral("body"),
                                                        QStringLiteral("body-markup"),
                                                        QStringLiteral("icon-static")}));
        return true;
    }
    if (message.member() == QLatin1String("GetServerInformation")) {
        QDBusMessage reply = message.createReply();
        QDBusArgument arg;
        arg.beginStructure();
        arg << QStringLiteral("waveos-fallback-shell") << QStringLiteral("WaveOS") << QStringLiteral("0.10.0")
            << QStringLiteral("1.2");
        arg.endStructure();
        reply << QVariant::fromValue(arg);
        connection.send(reply);
        return true;
    }
    return false;
}

int NotificationServer::indexOf(uint id) const
{
    for (int i = 0; i < m_history.size(); ++i) {
        if (m_history.at(i).id == id)
            return i;
    }
    return -1;
}

uint NotificationServer::addNote(const QString &appName, uint replacesId, const QString &appIcon,
                                 const QString &summary, const QString &body, const QStringList &actions,
                                 int expireTimeout)
{
    Note n;
    n.appName = appName.isEmpty() ? QStringLiteral("Notification") : appName;
    n.appIcon = appIcon;
    n.summary = summary;
    n.body = body;
    n.actions = actions;
    n.time = QDateTime::currentDateTime();

    int timeoutMs = expireTimeout < 0 ? m_prefs->bannerTimeoutMs() : expireTimeout;
    if (timeoutMs > 30000)
        timeoutMs = 30000;

    const int existing = replacesId ? indexOf(replacesId) : -1;
    if (existing >= 0) {
        n.id = replacesId;
        n.time = m_history.at(existing).time;
        m_history[existing] = n;
        m_toastIds.removeAll(n.id);
    } else {
        n.id = m_nextId++;
        m_history.append(n);
        while (m_history.size() > 60)
            m_history.removeFirst();
    }
    if (timeoutMs > 0)
        m_history[indexOf(n.id)].expiresAt = QDateTime::currentMSecsSinceEpoch() + timeoutMs;
    else
        m_history[indexOf(n.id)].expiresAt = 0;

    if (!m_dnd)
        m_toastIds.append(n.id);

    if (!m_expireTimer.isActive())
        m_expireTimer.start();
    emit toastsChanged();
    emit notificationsChanged();
    return n.id;
}

void NotificationServer::expireToasts()
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    bool changed = false;
    for (int i = 0; i < m_history.size(); ++i) {
        Note &n = m_history[i];
        if (n.expiresAt > 0 && now >= n.expiresAt) {
            if (m_toastIds.removeAll(n.id) > 0) {
                changed = true;
                sendClosed(n.id, 1);
            }
            n.expiresAt = 0;
        }
    }
    if (changed)
        emit toastsChanged();
}

void NotificationServer::sendClosed(uint id, uint reason)
{
    QDBusMessage sig = QDBusMessage::createSignal(QStringLiteral("/org/freedesktop/Notifications"),
                                                  QStringLiteral("org.freedesktop.Notifications"),
                                                  QStringLiteral("NotificationClosed"));
    sig << id << reason;
    QDBusConnection::sessionBus().send(sig);
}

QVariantMap NotificationServer::noteToMap(const Note &n) const
{
    QVariantMap m;
    m[QStringLiteral("id")] = n.id;
    m[QStringLiteral("appName")] = n.appName;
    m[QStringLiteral("appIcon")] = n.appIcon;
    m[QStringLiteral("summary")] = n.summary;
    m[QStringLiteral("body")] = n.body;
    m[QStringLiteral("actions")] = n.actions;
    m[QStringLiteral("time")] = n.time.toString(QStringLiteral("h:mm AP"));
    m[QStringLiteral("dateTime")] = n.time.toString(QStringLiteral("MMM d, h:mm AP"));
    return m;
}

QVariantList NotificationServer::toasts() const
{
    QVariantList list;
    for (int i = m_toastIds.size() - 1; i >= 0; --i) {
        const int idx = indexOf(m_toastIds.at(i));
        if (idx >= 0)
            list.append(noteToMap(m_history.at(idx)));
    }
    return list;
}

QVariantList NotificationServer::notifications() const
{
    QVariantList list;
    for (int i = m_history.size() - 1; i >= 0; --i)
        list.append(noteToMap(m_history.at(i)));
    return list;
}

void NotificationServer::setDnd(bool dnd)
{
    if (m_dnd == dnd)
        return;
    m_prefs->setDnd(dnd); // the prefs signal updates m_dnd and emits dndChanged
}

void NotificationServer::dismissToast(uint id)
{
    if (m_toastIds.removeAll(id) > 0) {
        emit toastsChanged();
        sendClosed(id, 2);
    }
}

void NotificationServer::dismissNotification(uint id)
{
    const int idx = indexOf(id);
    if (idx < 0)
        return;
    m_history.removeAt(idx);
    m_toastIds.removeAll(id);
    emit toastsChanged();
    emit notificationsChanged();
    sendClosed(id, 3);
}

void NotificationServer::clearAll()
{
    const QList<uint> ids = m_toastIds;
    m_history.clear();
    m_toastIds.clear();
    emit toastsChanged();
    emit notificationsChanged();
    for (uint id : ids)
        sendClosed(id, 3);
}
