#include "InputSources.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusPendingCallWatcher>
#include <QVariantMap>

namespace
{
const QString service = QStringLiteral("org.kde.keyboard");
const QString path = QStringLiteral("/Layouts");
const QString interface = QStringLiteral("org.kde.KeyboardLayouts");
}

InputSources::InputSources(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(service, path, interface, QStringLiteral("layoutListChanged"), this, SLOT(read()));
    bus.connect(service, path, interface, QStringLiteral("layoutChanged"), this, SLOT(layoutChanged(uint)));
    read();
}

QVariantList InputSources::sources() const
{
    return m_sources;
}

int InputSources::current() const
{
    return m_current;
}

void InputSources::read()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    const auto listRequest = ++m_listRequest;
    auto *layouts = new QDBusPendingCallWatcher(bus.asyncCall(
        QDBusMessage::createMethodCall(service, path, interface, QStringLiteral("getLayoutsList")), 2000), this);
    connect(layouts, &QDBusPendingCallWatcher::finished, this, [this, listRequest](QDBusPendingCallWatcher *reply) {
        reply->deleteLater();
        if (listRequest != m_listRequest) return;
        const auto list = reply->reply();
        m_sources.clear();
        if (list.type() == QDBusMessage::ReplyMessage) {
            // a(sss): the layout's short name, its variant, its full name.
            const QDBusArgument entries = list.arguments().value(0).value<QDBusArgument>();
            entries.beginArray();
            while (!entries.atEnd()) {
                QString shortName, variant, name;
                entries.beginStructure();
                entries >> shortName >> variant >> name;
                entries.endStructure();
                m_sources.append(QVariantMap{{QStringLiteral("label"), shortName.toUpper()}, {QStringLiteral("name"), name}});
            }
            entries.endArray();
        }
        Q_EMIT changed();
    });
    const auto indexRequest = ++m_indexRequest;
    auto *current = new QDBusPendingCallWatcher(bus.asyncCall(
        QDBusMessage::createMethodCall(service, path, interface, QStringLiteral("getLayout")), 2000), this);
    connect(current, &QDBusPendingCallWatcher::finished, this, [this, indexRequest](QDBusPendingCallWatcher *reply) {
        reply->deleteLater();
        if (indexRequest != m_indexRequest) return;
        const QDBusReply<uint> index(reply->reply());
        m_current = index.isValid() ? int(index.value()) : 0;
        Q_EMIT changed();
    });
}

void InputSources::layoutChanged(uint index)
{
    ++m_indexRequest;
    m_current = int(index);
    Q_EMIT changed();
}

void InputSources::select(int index)
{
    QDBusMessage message = QDBusMessage::createMethodCall(service, path, interface, QStringLiteral("setLayout"));
    message.setArguments({uint(index)});
    QDBusConnection::sessionBus().asyncCall(message);
}
