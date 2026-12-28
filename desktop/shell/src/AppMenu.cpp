#include "AppMenu.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QJSEngine>
#include <QPointer>
#include <QDBusVariant>
#include <QDateTime>
#include <QHash>
#include <QVariantMap>

namespace
{
const QString menuInterface = QStringLiteral("com.canonical.dbusmenu");
// The name a menu bar takes on the session bus to say that it is there. The session's
// "appmenu" service (loaded in main.cpp) takes apps' menus in only while something holds
// this name, and KDE and Qt apps move their menus out of their windows only while it does.
const QString menuViewName = QStringLiteral("org.kde.kappmenuview");
// The root of an app's menus.
const int root = 0;
// How long an app is given to answer before its menus are shown empty, in milliseconds.
const int answerTimeout = 700;

// How a key of a shortcut is written in a menu.
const QHash<QString, QString> keySigns{
    {QStringLiteral("Control"), QStringLiteral("⌃")},
    {QStringLiteral("Shift"), QStringLiteral("⇧")},
    {QStringLiteral("Alt"), QStringLiteral("⌥")},
    {QStringLiteral("Super"), QStringLiteral("⌘")},
    // Keys that have a sign of their own, by the names apps give them.
    {QStringLiteral("Return"), QStringLiteral("↩")},
    {QStringLiteral("Enter"), QStringLiteral("↩")},
    {QStringLiteral("Left"), QStringLiteral("←")},
    {QStringLiteral("Right"), QStringLiteral("→")},
    {QStringLiteral("Up"), QStringLiteral("↑")},
    {QStringLiteral("Down"), QStringLiteral("↓")},
    {QStringLiteral("plus"), QStringLiteral("+")},
    {QStringLiteral("minus"), QStringLiteral("-")},
};

// A key with no sign: a letter is written as a capital, a named key ("F5", "Space") as it
// is named.
QString keyName(const QString &key)
{
    return key.size() == 1 ? key.toUpper() : key;
}

struct Node {
    int id = 0;
    QVariantMap properties;
    QList<Node> children;
};

// One entry as the bus carries it: (id, properties, children).
Node read(const QDBusArgument &argument)
{
    Node node;
    argument.beginStructure();
    argument >> node.id >> node.properties;
    argument.beginArray();
    while (!argument.atEnd()) {
        QDBusVariant child;
        argument >> child;
        node.children.append(read(child.variant().value<QDBusArgument>()));
    }
    argument.endArray();
    argument.endStructure();
    return node;
}

// "_File" marks F as the key that opens the menu from the keyboard; the mark is not shown.
QString withoutKeyMarks(const QString &label)
{
    QString plain;
    for (int i = 0; i < label.size(); ++i) {
        if (label.at(i) == QLatin1Char('_')) {
            if (i + 1 < label.size() && label.at(i + 1) == QLatin1Char('_')) {
                plain.append(QLatin1Char('_'));
                ++i;
            }
            continue;
        }
        plain.append(label.at(i));
    }
    return plain;
}

// [["Control", "S"]] is written "⌃S".
QString shortcutText(const QVariant &shortcut)
{
    if (!shortcut.canConvert<QDBusArgument>()) {
        return {};
    }
    QList<QStringList> alternatives;
    shortcut.value<QDBusArgument>() >> alternatives;
    if (alternatives.isEmpty()) {
        return {};
    }
    QString text;
    for (const QString &key : alternatives.constFirst()) {
        text.append(keySigns.value(key, keyName(key)));
    }
    return text;
}

QDBusMessage call(const QString &service, const QString &path, const QString &method, const QVariantList &arguments)
{
    QDBusMessage message = QDBusMessage::createMethodCall(service, path, menuInterface, method);
    message.setArguments(arguments);
    return message;
}
}

AppMenu::AppMenu(QObject *parent)
    : QObject(parent)
{
    connect(this, &AppMenu::placeChanged, this, &AppMenu::follow);
    // Queued behind another holder of the name, should there be one; held until the
    // shell goes.
    if (QDBusConnectionInterface *bus = QDBusConnection::sessionBus().interface()) {
        bus->registerService(menuViewName, QDBusConnectionInterface::QueueService, QDBusConnectionInterface::DontAllowReplacement);
    }
}

QString AppMenu::service() const
{
    return m_service;
}

void AppMenu::setService(const QString &service)
{
    if (service != m_service) {
        m_service = service;
        Q_EMIT placeChanged();
    }
}

QString AppMenu::path() const
{
    return m_path;
}

void AppMenu::setPath(const QString &path)
{
    if (path != m_path) {
        m_path = path;
        Q_EMIT placeChanged();
    }
}

QVariantList AppMenu::titles() const
{
    return m_titles;
}

// Listens to the app whose menus are now shown, for changes to them.
void AppMenu::follow()
{
    ++m_generation;
    if (!m_titles.isEmpty()) {
        m_titles.clear();
        Q_EMIT titlesChanged();
    }
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!m_followedService.isEmpty()) {
        bus.disconnect(m_followedService, m_followedPath, menuInterface, QStringLiteral("LayoutUpdated"), this, SLOT(layoutUpdated(uint, int)));
    }
    m_followedService = m_service;
    m_followedPath = m_path;
    if (!m_service.isEmpty() && !m_path.isEmpty()) {
        bus.connect(m_service, m_path, menuInterface, QStringLiteral("LayoutUpdated"), this, SLOT(layoutUpdated(uint, int)));
    }
    readTitles();
}

void AppMenu::layoutUpdated(uint, int parent)
{
    if (parent == root) {
        readTitles();
    }
}

static QVariantList decodeEntries(const QDBusMessage &answer)
{
    if (answer.type() != QDBusMessage::ReplyMessage || answer.arguments().size() < 2) {
        return {};
    }

    QVariantList entries;
    const Node menu = read(answer.arguments().at(1).value<QDBusArgument>());
    for (const Node &child : menu.children) {
        const QVariantMap &is = child.properties;
        if (!is.value(QStringLiteral("visible"), true).toBool()) {
            continue;
        }
        // An app leaves the lines between its groups in when a whole group is hidden.
        // No line comes first, and none straight after another.
        const bool separator = is.value(QStringLiteral("type")).toString() == QStringLiteral("separator");
        if (separator && (entries.isEmpty() || entries.constLast().toMap().value(QStringLiteral("separator")).toBool())) {
            continue;
        }
        entries.append(QVariantMap{
            {QStringLiteral("id"), child.id},
            {QStringLiteral("label"), withoutKeyMarks(is.value(QStringLiteral("label")).toString())},
            {QStringLiteral("enabled"), is.value(QStringLiteral("enabled"), true).toBool()},
            {QStringLiteral("separator"), is.value(QStringLiteral("type")).toString() == QStringLiteral("separator")},
            {QStringLiteral("checkable"), !is.value(QStringLiteral("toggle-type")).toString().isEmpty()},
            {QStringLiteral("checked"), is.value(QStringLiteral("toggle-state")).toInt() == 1},
            {QStringLiteral("submenu"), is.value(QStringLiteral("children-display")).toString() == QStringLiteral("submenu")},
            {QStringLiteral("shortcut"), shortcutText(is.value(QStringLiteral("shortcut")))},
            // The icon the app gives the entry, by its name in the icon theme, if any.
            {QStringLiteral("icon"), is.value(QStringLiteral("icon-name")).toString()},
        });
    }
    // Nor does a line come last.
    if (!entries.isEmpty() && entries.constLast().toMap().value(QStringLiteral("separator")).toBool()) {
        entries.removeLast();
    }
    return entries;
}

void AppMenu::choose(int id)
{
    if (m_service.isEmpty() || m_path.isEmpty()) {
        return;
    }
    const QVariantList arguments{id, QStringLiteral("clicked"), QVariant::fromValue(QDBusVariant(QString())), uint(QDateTime::currentSecsSinceEpoch())};
    QDBusConnection::sessionBus().asyncCall(call(m_service, m_path, QStringLiteral("Event"), arguments));
}

// Menus are supplied by other processes. A hung client must not block the shell.
void AppMenu::fetch(int parent, std::function<void(QVariantList)> done)
{
    if (m_service.isEmpty() || m_path.isEmpty()) {
        done({});
        return;
    }
    const auto generation = m_generation;
    auto bus = QDBusConnection::sessionBus();
    auto *show = new QDBusPendingCallWatcher(bus.asyncCall(
        call(m_service, m_path, QStringLiteral("AboutToShow"), {parent}), answerTimeout), this);
    connect(show, &QDBusPendingCallWatcher::finished, this,
            [this, generation, parent, done](QDBusPendingCallWatcher *shown) {
        shown->deleteLater();
        if (generation != m_generation) return;
        auto *layout = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(
            call(m_service, m_path, QStringLiteral("GetLayout"), {parent, 1, QStringList()}), answerTimeout), this);
        connect(layout, &QDBusPendingCallWatcher::finished, this,
                [this, generation, done](QDBusPendingCallWatcher *reply) {
            reply->deleteLater();
            if (generation == m_generation) done(decodeEntries(reply->reply()));
        });
    });
}

void AppMenu::requestEntries(int parent, QJSValue callback)
{
    QPointer<QJSEngine> engine(qjsEngine(this));
    fetch(parent, [engine, callback](const QVariantList &entries) {
        if (engine && callback.isCallable()) {
            auto result = callback.call({engine->toScriptValue(entries)});
            if (result.isError()) qWarning() << result.toString();
        }
    });
}

void AppMenu::readTitles()
{
    const auto request = ++m_titlesRequest;
    fetch(root, [this, request](const QVariantList &result) {
        if (request != m_titlesRequest) return;
        QVariantList titles;
        for (const QVariant &entry : result) {
            const QVariantMap menu = entry.toMap();
            if (!menu.value(QStringLiteral("separator")).toBool()) {
                titles.append(QVariantMap{{QStringLiteral("id"), menu.value(QStringLiteral("id"))}, {QStringLiteral("label"), menu.value(QStringLiteral("label"))}});
            }
        }
        if (titles != m_titles) {
            m_titles = titles;
            Q_EMIT titlesChanged();
        }
    });
}
