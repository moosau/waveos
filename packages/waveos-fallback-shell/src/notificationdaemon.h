#pragma once

#include <QDateTime>
#include <QDBusVirtualObject>
#include <QList>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

// org.freedesktop.Notifications implementation for the shell, plus the
// in-memory toast/history model consumed by QML.
class WaveOSPrefs;

class NotificationServer : public QDBusVirtualObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList toasts READ toasts NOTIFY toastsChanged)
    Q_PROPERTY(QVariantList notifications READ notifications NOTIFY notificationsChanged)
    Q_PROPERTY(int unreadCount READ unreadCount NOTIFY notificationsChanged)
    Q_PROPERTY(bool dnd READ dnd WRITE setDnd NOTIFY dndChanged)

public:
    explicit NotificationServer(WaveOSPrefs *prefs, QObject *parent = nullptr);

    QString introspect(const QString &path) const override;
    bool handleMessage(const QDBusMessage &message, const QDBusConnection &connection) override;

    QVariantList toasts() const;
    QVariantList notifications() const;
    int unreadCount() const { return m_history.size(); }
    bool dnd() const { return m_dnd; }
    void setDnd(bool dnd);

    Q_INVOKABLE void dismissToast(uint id);
    Q_INVOKABLE void dismissNotification(uint id);
    Q_INVOKABLE void clearAll();

signals:
    void toastsChanged();
    void notificationsChanged();
    void dndChanged();

private:
    struct Note {
        uint id = 0;
        QString appName;
        QString appIcon;
        QString summary;
        QString body;
        QStringList actions;
        QDateTime time;
        qint64 expiresAt = 0;
    };

    uint addNote(const QString &appName, uint replacesId, const QString &appIcon, const QString &summary,
                 const QString &body, const QStringList &actions, int expireTimeout);
    void expireToasts();
    void sendClosed(uint id, uint reason);
    QVariantMap noteToMap(const Note &n) const;
    int indexOf(uint id) const;

    QList<Note> m_history;
    QList<uint> m_toastIds;
    QTimer m_expireTimer;
    bool m_dnd = false;
    WaveOSPrefs *m_prefs = nullptr;
    uint m_nextId = 1;
};
