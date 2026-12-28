#include "Brightness.h"

#include <QDBusConnection>
#include <QDBusPendingCall>
#include <QtConcurrent/QtConcurrentRun>
#include <QFutureWatcher>
#include <QDBusMessage>
#include <QDBusServiceWatcher>
#include <QDBusVariant>
#include <QVariant>

namespace
{
const QString service = QStringLiteral("org.kde.ScreenBrightness");
const QString root = QStringLiteral("/org/kde/ScreenBrightness");
const QString interface = QStringLiteral("org.kde.ScreenBrightness");
const QString displayInterface = QStringLiteral("org.kde.ScreenBrightness.Display");
// SetBrightness's flag that keeps Plasma from drawing its own brightness bubble.
constexpr uint suppressIndicator = 0x1;

QVariant dbusProperty(const QString &path, const QString &iface, const QString &name)
{
    QDBusMessage call = QDBusMessage::createMethodCall(service, path, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    call << iface << name;
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call, QDBus::Block, 2000);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
        return {};
    }
    return reply.arguments().constFirst().value<QDBusVariant>().variant();
}
}

Brightness::Brightness(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(service, root, interface, QStringLiteral("BrightnessChanged"), this,
                SLOT(brightnessChanged(QString, int, QString, QString)));
    // The service starts after the shell, or comes back after a restart.
    auto *watcher = new QDBusServiceWatcher(service, bus, QDBusServiceWatcher::WatchForRegistration, this);
    connect(watcher, &QDBusServiceWatcher::serviceRegistered, this, &Brightness::find);
    find();
}

void Brightness::find()
{
    struct Display { QString path, name; int maximum = 0, value = 0; };
    const auto request = ++m_request;
    auto *watcher = new QFutureWatcher<Display>(this);
    connect(watcher, &QFutureWatcher<Display>::finished, this, [this, watcher, request] {
        watcher->deleteLater();
        if (request != m_request) return;
        const auto result = watcher->result();
        m_path = result.path;
        m_display = result.name;
        m_max = result.maximum;
        m_value = result.value;
        Q_EMIT changed();
    });
    watcher->setFuture(QtConcurrent::run([] {
        Display result;
        const QStringList displays = dbusProperty(root, interface, QStringLiteral("DisplaysDBusNames")).toStringList();
        for (const QString &display : displays) {
            const QString path = root + QLatin1Char('/') + display;
            const int max = dbusProperty(path, displayInterface, QStringLiteral("MaxBrightness")).toInt();
            if (max <= 0) {
                continue;
            }
            const bool internal = dbusProperty(path, displayInterface, QStringLiteral("IsInternal")).toBool();
            if (result.path.isEmpty() || internal) {
                result.path = path;
                result.name = display;
                result.maximum = max;
                result.value = dbusProperty(path, displayInterface, QStringLiteral("Brightness")).toInt();
            }
            if (internal) {
                break;
            }
        }
        return result;
    }));
}

bool Brightness::available() const
{
    return !m_path.isEmpty() && m_max > 0;
}

qreal Brightness::level() const
{
    return m_max > 0 ? qreal(m_value) / m_max : 0;
}

void Brightness::setLevel(qreal level)
{
    if (!available()) {
        return;
    }
    // Never quite dark: a screen at nothing cannot be seen to be brought back.
    const int value = qBound(m_max / 100, int(qRound(level * m_max)), m_max);
    if (value == m_value) {
        return;
    }
    m_value = value;
    QDBusMessage call = QDBusMessage::createMethodCall(service, m_path, displayInterface, QStringLiteral("SetBrightness"));
    call << value << suppressIndicator;
    QDBusConnection::sessionBus().asyncCall(call);
    Q_EMIT changed();
}

void Brightness::brightnessChanged(const QString &display, int value, const QString &, const QString &)
{
    if (display != m_display || value == m_value) {
        return;
    }
    m_value = value;
    Q_EMIT changed();
}
