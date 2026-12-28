#pragma once

#include <KConfigWatcher>
#include <KSharedConfig>

#include <QDBusServiceWatcher>
#include <QDateTime>
#include <QHash>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class QWindow;

// WaveOS's notification server: the freedesktop one (org.freedesktop.Notifications,
// version 1.2 of the specification) on the session's message bus, which every app sends
// its notifications to. KDE gives the server only through the notifications widget of its
// panel's system tray, which WaveOS has none of, so without this no app could notify the
// user at all.
//
// It keeps what has been delivered, the latest first, for Notification Center's list, and
// says when a banner should show for one (NotificationBanners.qml). Its settings are the
// ones Settings > Notifications writes, in KDE's own file for them (plasmanotifyrc): Do
// Not Disturb, where banners show and for how long, and for each app whether it shows
// banners and is kept in the list. The alert sound is the one chosen in Settings > Sound.
//
// The main desktop keeps the list from one start of the shell to the next; the second
// desktop (screens/), which has a message bus of its own, serves its own apps and keeps
// its list only while it is up.
class Notifications : public QObject
{
    Q_OBJECT
    // What has been delivered, the latest first: [{id, app, appName, icon, image, title,
    // body, time, actions, urgency, live}]. `app` is the app's launcher entry (or its name
    // where it has none), `icon` and `image` URLs, `time` milliseconds since 1970, and
    // `actions` [{key, label}] without the default one (`hasDefault`).
    Q_PROPERTY(QVariantList delivered READ delivered NOTIFY deliveredChanged)
    // Do Not Disturb: no banners and no sounds, the list still filled. Control Center's
    // Focus and Settings both turn this one on and off.
    Q_PROPERTY(bool doNotDisturb READ doNotDisturb WRITE setDoNotDisturb NOTIFY doNotDisturbChanged)
    // How long a banner stays, in milliseconds, 0 until it is dismissed.
    Q_PROPERTY(int bannerTime READ bannerTime NOTIFY settingsChanged)
    // Where banners show, as Settings writes it: 1 top left, 2 top centre, 3 top right,
    // 4 bottom left, 5 bottom centre, 6 bottom right.
    Q_PROPERTY(int bannerPosition READ bannerPosition NOTIFY settingsChanged)
    // An app is full screen in front (the menu bar says so).
    Q_PROPERTY(bool fullScreen MEMBER m_fullScreen)

public:
    explicit Notifications(bool keepList, QObject *parent = nullptr);

    // Takes the server's name on the session bus. `queue`: wait for it if another has it.
    bool serve(bool queue);

    QVariantList delivered() const;
    bool doNotDisturb() const;
    void setDoNotDisturb(bool on);
    int bannerTime() const;
    int bannerPosition() const;

    // A notification clicked (`action` "default") or one of its actions chosen, from a
    // banner shown in `window` or the list. The app is told, and given a token to bring
    // its window forward with.
    Q_INVOKABLE void activate(uint id, const QString &action, QObject *window = nullptr);
    // Taken away by the user (its ×, or Clear).
    Q_INVOKABLE void dismiss(uint id);
    // Every notification of one app (a stack's Clear), or all.
    Q_INVOKABLE void dismissApp(const QString &app);
    Q_INVOKABLE void clearAll();
    // A banner has gone by itself; a notification that is not to be kept goes with it.
    Q_INVOKABLE void bannerGone(uint id);

    // The freedesktop interface, called through its adaptor.
    QStringList capabilities() const;
    uint notify(const QString &appName, uint replacesId, const QString &appIcon, const QString &summary,
                const QString &body, const QStringList &actions, const QVariantMap &hints, int expireTimeout);
    void closeNotification(uint id);
    // KDE's addition: something (a presentation, a video full screen) asks for quiet.
    // `caller` is the bus name it came from: its quiet ends when that leaves the bus.
    uint inhibit(const QString &caller, const QString &desktopEntry, const QString &reason, const QVariantMap &hints);
    void unInhibit(uint cookie, const QString &caller);
    bool inhibited() const;

Q_SIGNALS:
    void deliveredChanged();
    void doNotDisturbChanged();
    void settingsChanged();
    // A banner to show for this notification, or to show again with what is new in it
    // (the same id).
    void banner(const QVariantMap &notification);
    // A banner to take away at once (the notification closed, by the app or the list).
    void withdrawn(uint id);

    // The freedesktop interface's signals, sent on by its adaptor.
    void NotificationClosed(uint id, uint reason);
    void ActionInvoked(uint id, const QString &actionKey);
    void ActivationToken(uint id, const QString &activationToken);
    void inhibitedChanged();

private:
    struct App {
        QString entry;
        QString name;
        QString icon;
        QString path;
    };
    App appFor(const QString &appName, const QVariantMap &hints) const;
    int indexOf(uint id) const;
    void remove(uint id, uint reason);
    void readSettings();
    void playSound(const QVariantMap &hints) const;
    void save();
    void load();
    QString keepImage(uint id, const QVariantMap &hints) const;
    void tell(uint id, const QString &action, const QString &token);

    bool m_keepList;
    uint m_next = 1;
    QVariantList m_delivered;
    KSharedConfig::Ptr m_config;
    KConfigWatcher::Ptr m_watcher;
    bool m_focusActive = false;
    bool m_fullScreen = false;
    // Banners are held back for the screen: an app full screen, or the screens mirrored,
    // as Settings > Notifications' "Show Notifications" rows say (plasmanotifyrc's
    // DoNotDisturb WhenFullscreen and WhenScreensMirrored, on unless turned off).
    bool quietForScreen() const;
    QTimer m_quietEnd;
    int m_bannerTime = 5000;
    int m_bannerPosition = 3;
    QTimer m_saving;
    // Who asked for quiet, by cookie, and the bus names they asked from.
    QHash<uint, QString> m_inhibitions;
    uint m_nextCookie = 1;
    QDBusServiceWatcher m_inhibitors;
};
