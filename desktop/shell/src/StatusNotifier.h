#pragma once

#include <QColor>
#include <QDBusMessage>
#include <QHash>
#include <QImage>
#include <QMutex>
#include <QObject>
#include <QQuickImageProvider>
#include <QVariantList>

// The status icons of other apps (Discord, Steam, Nextcloud, KDE Connect...), for the menu
// bar to show to the left of WaveOS's own, as WaveOS shows the menu bar extras of
// third-party apps. Apps publish them as StatusNotifierItems; the session's watcher (KDE's,
// in its service daemon) keeps the list, and this is a host that reads it: each item's
// icon, its menu (a dbusmenu, which the bar opens as one of its own menus) and what a
// press on it is to do. WaveOS has no other host: it has no Plasma panel with a system tray.
class StatusNotifier : public QObject
{
    Q_OBJECT
    // The items to show, in the order they came:
    // [{key, service, path, menuPath, itemIsMenu, title, revision}].
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)

public:
    explicit StatusNotifier(QObject *parent = nullptr);

    QVariantList items() const;

    // What a press on an item is to do, at `x`, `y` on the screen: the specification's
    // Activate (the primary button), SecondaryActivate (the middle one), ContextMenu (the
    // other, for an item with no menu of its own), and Scroll.
    Q_INVOKABLE void activate(int key, int x, int y);
    Q_INVOKABLE void secondaryActivate(int key, int x, int y);
    Q_INVOKABLE void contextMenu(int key, int x, int y);
    Q_INVOKABLE void scroll(int key, int delta, bool horizontal);

    // An item's icon as the bar draws it, about `size` pixels: an icon in one colour (a
    // symbolic icon, or one with no colour of its own) in `ink`, as WaveOS draws a
    // template image; one in colour as it is.
    QImage icon(int key, int size, const QColor &ink);

Q_SIGNALS:
    void itemsChanged();

private Q_SLOTS:
    void registered(const QString &item);
    void unregistered(const QString &item);
    void itemChanged(const QDBusMessage &message);
    void watcherChanged(const QString &name, const QString &oldOwner, const QString &newOwner);

private:
    struct Item {
        int key = 0;
        QString name;     // as the watcher has it: "service/path"
        QString service;
        QString owner;    // the service's unique name, which signals come from
        QString path;
        QString interface;
        QString menuPath;
        QString title;
        QString status;
        bool itemIsMenu = false;
        int revision = 0;
    };
    struct Picture {
        QImage image;
        bool oneColour = false;
        // In one colour but for a small sign in another (a dot, say), which is kept.
        bool signedOne = false;
    };

    void host();
    void read(int key);
    void readWith(int key, const QString &interface);
    void take(int key, const QVariantMap &properties);
    void call(int key, const QString &method, const QVariantList &arguments);
    Item *find(int key);

    QList<Item> m_items;
    int m_nextKey = 1;
    QString m_hostName;
    // The pictures are read by the interface's image provider, perhaps from another thread.
    QHash<int, Picture> m_pictures;
    QMutex m_picturesLock;
};

// "image://tray/<key>/<ink>/<revision>": an item's icon (StatusNotifier::icon).
class StatusNotifierIcons : public QQuickImageProvider
{
public:
    explicit StatusNotifierIcons(StatusNotifier *notifier);
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

private:
    StatusNotifier *m_notifier;
};
