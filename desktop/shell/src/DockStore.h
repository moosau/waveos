#pragma once

#include <QUrl>

#include <KSharedConfig>
#include <QDBusContext>
#include <QFileSystemWatcher>
#include <QHash>
#include <QObject>
#include <QRect>
#include <QStringList>
#include <QVariantMap>

class QWindow;

// What the Dock (Dock.qml) keeps and asks for outside its own window: its settings and the
// apps kept in it (waveosdockrc, which Settings > Desktop & Dock writes too), the counts and
// progress apps publish for their icons, and the Trash.
class DockStore : public QObject, protected QDBusContext
{
    Q_OBJECT
    // Counts up with every change of a setting, as ShellPrefs' does.
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    // The apps kept in the Dock, in order, as launcher addresses (applications:x.desktop).
    Q_PROPERTY(QStringList launchers READ launchers WRITE setLaunchers NOTIFY changed)
    // The apps opened last that are not kept in the Dock, the latest first.
    Q_PROPERTY(QStringList recents READ recents NOTIFY changed)
    // By launcher entry ("org.kde.konsole.desktop"): {count, countVisible, progress,
    // progressVisible, urgent}.
    Q_PROPERTY(QVariantMap badges READ badges NOTIFY badgesChanged)
    Q_PROPERTY(int trashCount READ trashCount NOTIFY trashChanged)

public:
    explicit DockStore(QObject *parent = nullptr);

    int revision() const { return m_revision; }
    QStringList launchers() const;
    void setLaunchers(const QStringList &launchers);
    QStringList recents() const;
    QVariantMap badges() const { return m_badges; }
    int trashCount() const { return m_trashCount; }

    Q_INVOKABLE QVariant read(const QString &key, const QVariant &fallback) const;
    Q_INVOKABLE void write(const QString &key, const QVariant &value);

    // Takes the pointer only in `area` of the window; an empty one is all of the window.
    Q_INVOKABLE void setInputArea(QWindow *window, const QRect &area) const;

    Q_INVOKABLE void run(const QString &program, const QStringList &arguments = {}) const;
    Q_INVOKABLE void moveToTrash(const QList<QUrl> &urls);
    // Deletes what is in the Trash for good. The Dock asks first.
    Q_INVOKABLE void emptyTrash();

    // Whether the address is an app's launcher entry, which can be kept in the Dock.
    Q_INVOKABLE bool isApplication(const QUrl &url) const;
    // The app's own actions (Firefox's New Private Window): [{name, id}], and doing one.
    Q_INVOKABLE QVariantList actions(const QUrl &launcher) const;
    Q_INVOKABLE void doAction(const QUrl &launcher, const QString &id) const;
    // Puts an app first among those opened last, or takes it out of them.
    Q_INVOKABLE void remember(const QString &launcher);
    Q_INVOKABLE void forget(const QString &launcher);
    // {name, icon} of an app; empty when it is not installed any more.
    Q_INVOKABLE QVariantMap about(const QUrl &launcher) const;
    Q_INVOKABLE void start(const QUrl &launcher) const;
    // Where the app's launcher entry is, for Show in Files; empty when it has none.
    Q_INVOKABLE QString entryPath(const QUrl &launcher) const;

public Q_SLOTS:
    void update(const QString &uri, const QMap<QString, QVariant> &properties);

Q_SIGNALS:
    void changed();
    void badgesChanged();
    void trashChanged();

private:
    void adopt();
    bool adoptFrom(const QString &widgets, const QString &panels);
    void reload();
    void rewatch();
    void countTrash();

    KSharedConfigPtr m_config;
    QFileSystemWatcher m_watch;
    int m_revision = 0;
    QVariantMap m_badges;
    // Whose badge is whose, to take it away when the app goes.
    QHash<QString, QString> m_senders;
    int m_trashCount = 0;
};
