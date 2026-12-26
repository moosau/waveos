#include "InputSources.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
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
    const QDBusMessage list = bus.call(QDBusMessage::createMethodCall(service, path, interface, QStringLiteral("getLayoutsList")), QDBus::Block, 2000);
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
    const QDBusReply<uint> index = bus.call(QDBusMessage::createMethodCall(service, path, interface, QStringLiteral("getLayout")), QDBus::Block, 2000);
    m_current = index.isValid() ? int(index.value()) : 0;
    Q_EMIT changed();
}

void InputSources::layoutChanged(uint index)
{
    m_current = int(index);
    Q_EMIT changed();
}

void InputSources::select(int index)
{
    QDBusMessage message = QDBusMessage::createMethodCall(service, path, interface, QStringLiteral("setLayout"));
    message.setArguments({uint(index)});
    QDBusConnection::sessionBus().asyncCall(message);
}
