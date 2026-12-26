#include "Shortcuts.h"

#include <QCollator>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QKeySequence>
#include <QVariantMap>

#include <algorithm>

namespace
{
const QString service = QStringLiteral("org.kde.kglobalaccel");
const QString accel = QStringLiteral("org.kde.KGlobalAccel");
const QString componentInterface = QStringLiteral("org.kde.kglobalaccel.Component");

QVariantList toVariants(const QList<int> &codes)
{
    QVariantList list;
    for (int code : codes) {
        list.append(code);
    }
    return list;
}
}

Shortcuts::Shortcuts(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<QList<int>>();
    qDBusRegisterMetaType<QList<QDBusObjectPath>>();
    refresh();
}

QVariantList Shortcuts::actions() const
{
    return m_actions;
}

void Shortcuts::refresh()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    const QDBusMessage components = bus.call(QDBusMessage::createMethodCall(service, QStringLiteral("/kglobalaccel"), accel, QStringLiteral("allComponents")), QDBus::Block, 3000);

    QVariantList found;
    QList<QDBusObjectPath> list;
    if (components.type() == QDBusMessage::ReplyMessage) {
        const QVariant first = components.arguments().value(0);
        if (first.canConvert<QDBusArgument>()) {
            first.value<QDBusArgument>() >> list;
        } else {
            list = first.value<QList<QDBusObjectPath>>();
        }
    }
    for (const QDBusObjectPath &path : std::as_const(list)) {
        const QDBusMessage reply = bus.call(QDBusMessage::createMethodCall(service, path.path(), componentInterface, QStringLiteral("allShortcutInfos")), QDBus::Block, 3000);
        if (reply.type() != QDBusMessage::ReplyMessage) {
            continue;
        }
        // a(ssssssaiai): action, its name, component, its name, context, its name, keys, defaults.
        const QDBusArgument infos = reply.arguments().value(0).value<QDBusArgument>();
        infos.beginArray();
        while (!infos.atEnd()) {
            QString context, contextName, component, componentName, action, actionName;
            QList<int> keys, defaults;
            infos.beginStructure();
            infos >> action >> actionName >> component >> componentName >> context >> contextName >> keys >> defaults;
            infos.endStructure();
            if (actionName.isEmpty() || action.startsWith(QLatin1Char('_'))) {
                continue;
            }
            keys.removeAll(0);
            defaults.removeAll(0);
            QStringList texts;
            for (int code : std::as_const(keys)) {
                texts.append(text(code));
            }
            found.append(QVariantMap{
                {QStringLiteral("component"), component},
                {QStringLiteral("componentName"), componentName.isEmpty() ? component : componentName},
                {QStringLiteral("action"), action},
                {QStringLiteral("actionName"), actionName},
                {QStringLiteral("keys"), texts},
                {QStringLiteral("codes"), toVariants(keys)},
                {QStringLiteral("defaults"), toVariants(defaults)},
                {QStringLiteral("custom"), keys != defaults},
            });
        }
        infos.endArray();
    }

    QCollator collator;
    std::sort(found.begin(), found.end(), [&collator](const QVariant &a, const QVariant &b) {
        const QVariantMap left = a.toMap();
        const QVariantMap right = b.toMap();
        const int byProgram = collator.compare(left.value(QStringLiteral("componentName")).toString(), right.value(QStringLiteral("componentName")).toString());
        if (byProgram != 0) {
            return byProgram < 0;
        }
        return collator.compare(left.value(QStringLiteral("actionName")).toString(), right.value(QStringLiteral("actionName")).toString()) < 0;
    });
    m_actions = found;
    Q_EMIT changed();
}

void Shortcuts::setKeys(const QString &component, const QString &action, const QList<int> &codes)
{
    QString componentName;
    QString actionName;
    for (const QVariant &entry : std::as_const(m_actions)) {
        const QVariantMap map = entry.toMap();
        if (map.value(QStringLiteral("component")) == component && map.value(QStringLiteral("action")) == action) {
            componentName = map.value(QStringLiteral("componentName")).toString();
            actionName = map.value(QStringLiteral("actionName")).toString();
        }
    }
    QDBusMessage message = QDBusMessage::createMethodCall(service, QStringLiteral("/kglobalaccel"), accel, QStringLiteral("setForeignShortcut"));
    message.setArguments({QStringList{component, action, componentName, actionName}, QVariant::fromValue(codes)});
    QDBusConnection::sessionBus().call(message, QDBus::Block, 3000);
    refresh();
}

void Shortcuts::assign(const QString &component, const QString &action, int code)
{
    setKeys(component, action, code ? QList<int>{code} : QList<int>{});
}

void Shortcuts::restore(const QString &component, const QString &action)
{
    for (const QVariant &entry : std::as_const(m_actions)) {
        const QVariantMap map = entry.toMap();
        if (map.value(QStringLiteral("component")) == component && map.value(QStringLiteral("action")) == action) {
            QList<int> defaults;
            for (const QVariant &code : map.value(QStringLiteral("defaults")).toList()) {
                defaults.append(code.toInt());
            }
            setKeys(component, action, defaults);
            return;
        }
    }
}

QString Shortcuts::text(int code) const
{
    if (code == 0) {
        return {};
    }
    const QKeyCombination combination = QKeyCombination::fromCombined(code);
    const Qt::KeyboardModifiers modifiers = combination.keyboardModifiers();
    QString result;
    // WaveOS's order; the Super key is the one marked ⌘ here.
    if (modifiers & Qt::ControlModifier) {
        result += QStringLiteral("⌃");
    }
    if (modifiers & Qt::AltModifier) {
        result += QStringLiteral("⌥");
    }
    if (modifiers & Qt::ShiftModifier) {
        result += QStringLiteral("⇧");
    }
    if (modifiers & Qt::MetaModifier) {
        result += QStringLiteral("⌘");
    }
    const Qt::Key key = combination.key();
    switch (key) {
    case Qt::Key_Space:
        return result + QStringLiteral("Space");
    case Qt::Key_Return:
    case Qt::Key_Enter:
        return result + QStringLiteral("↩");
    case Qt::Key_Tab:
        return result + QStringLiteral("⇥");
    case Qt::Key_Backspace:
        return result + QStringLiteral("⌫");
    case Qt::Key_Delete:
        return result + QStringLiteral("⌦");
    case Qt::Key_Escape:
        return result + QStringLiteral("⎋");
    case Qt::Key_Left:
        return result + QStringLiteral("←");
    case Qt::Key_Right:
        return result + QStringLiteral("→");
    case Qt::Key_Up:
        return result + QStringLiteral("↑");
    case Qt::Key_Down:
        return result + QStringLiteral("↓");
    default:
        return result + QKeySequence(key).toString(QKeySequence::NativeText);
    }
}

int Shortcuts::code(int key, int modifiers) const
{
    switch (key) {
    case Qt::Key_Control:
    case Qt::Key_Shift:
    case Qt::Key_Alt:
    case Qt::Key_Meta:
    case Qt::Key_Super_L:
    case Qt::Key_Super_R:
    case Qt::Key_AltGr:
    case Qt::Key_unknown:
        return 0;
    default:
        break;
    }
    const auto mods = Qt::KeyboardModifiers(modifiers) & (Qt::ControlModifier | Qt::AltModifier | Qt::ShiftModifier | Qt::MetaModifier);
    return QKeyCombination(mods, Qt::Key(key)).toCombined();
}

QString Shortcuts::holder(int code) const
{
    for (const QVariant &entry : m_actions) {
        const QVariantMap map = entry.toMap();
        if (map.value(QStringLiteral("codes")).toList().contains(code)) {
            return map.value(QStringLiteral("componentName")).toString() + QStringLiteral(": ") + map.value(QStringLiteral("actionName")).toString();
        }
    }
    return {};
}
