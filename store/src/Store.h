#pragma once

#include <AppStreamQt/component.h>

#include <QDateTime>
#include <QHash>
#include <QJsonObject>
#include <QObject>
#include <QPointer>
#include <QSet>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

namespace AppStream
{
class Pool;
}
namespace PackageKit
{
class Transaction;
}
class Snapd;
class QTimer;

// What the Store shows and does, for its pages (qml/): the apps there are, whether each
// is installed or has an update, and installing, removing and updating them.
//
// Two kinds of app, each named by a key:
//   "deb:<id>"   an app of Ubuntu's catalogue, AppStream's (the system's software catalogue
//                in /var/lib/swcatalog: names, summaries, icons, screenshots, categories,
//                developers, releases), installed, removed and updated as Debian packages
//                through PackageKit, as KDE's Discover does;
//   "snap:<name>" a snap from the Snap Store, through snapd (Snapd), found by searching
//                the store, or installed already.
//
// An app is handed to QML as a map: {key, kind, name, summary, icon, developer,
// screenshot, screenshots, categories, ...}; app() gives everything the app's page shows.
// Nothing here draws anything.
class Store : public QObject
{
    Q_OBJECT
    // The catalogue has been read and the apps can be asked for.
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    // Goes up whenever what is installed, being worked on or waiting for an update changes:
    // QML that reads stateOf() or progressOf() reads this too, so that it is asked again.
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
    // The apps with an update waiting, as the Updates page lists them: {key, name, icon,
    // date, notes, version, kind}; the system's own packages, if any have updates, as one
    // more row at the end, key "system".
    Q_PROPERTY(QVariantList updates READ updates NOTIFY updatesChanged)
    Q_PROPERTY(bool checkingUpdates READ checkingUpdates NOTIFY updatesChanged)
    // Whether there is a package manager to install with at all (PackageKit) and snapd.
    Q_PROPERTY(bool canInstall READ canInstall CONSTANT)
    Q_PROPERTY(bool hasSnaps READ hasSnaps CONSTANT)

public:
    // A quiet store only counts the updates for the menu bar (waveos-store
    // --count-updates): it asks for no password and leaves the package lists as they are.
    explicit Store(QObject *parent = nullptr, bool quiet = false);
    ~Store() override;

    bool ready() const { return m_ready; }
    int revision() const { return m_revision; }
    QVariantList updates() const { return m_updateRows; }
    bool checkingUpdates() const { return m_checking > 0; }
    bool canInstall() const;
    bool hasSnaps() const;

    // Everything the app's page shows, by its key.
    Q_INVOKABLE QVariantMap app(const QString &key) const;
    // The apps named, in that order, each by a key, an AppStream id or the name of its
    // package; those the catalogue does not have are left out.
    Q_INVOKABLE QVariantList apps(const QStringList &names) const;
    // The catalogue's apps in any of those categories (the desktop standard's: "Graphics",
    // "Game"), those with screenshots first, at most `limit` of them (0: all), leaving out
    // the keys in `except`.
    Q_INVOKABLE QVariantList inCategories(const QStringList &categories, int limit = 0,
                                          const QStringList &except = {}) const;
    // The catalogue's apps that match what was typed, best first.
    Q_INVOKABLE QVariantList search(const QString &text, int limit = 60) const;
    // What to offer under the search field while it is typed in: names of apps that
    // begin with it, or have a word that does.
    Q_INVOKABLE QStringList suggestions(const QString &text, int limit = 10) const;
    // Searches the Snap Store; ends in snapsFound().
    Q_INVOKABLE void searchSnaps(const QString &text);
    // The key an appstream:// or snap:// link names, or "" if there is no such app.
    Q_INVOKABLE QString keyForLink(const QString &link) const;

    // "available", "installed", "update", "installing", "removing", "updating" or
    // "unavailable" (the store cannot install it here).
    Q_INVOKABLE QString stateOf(const QString &key) const;
    // How far the work on it has got, 0 to 1; -1 while that is not known.
    Q_INVOKABLE double progressOf(const QString &key) const;

    Q_INVOKABLE void install(const QString &key);
    Q_INVOKABLE void remove(const QString &key);
    Q_INVOKABLE void update(const QString &key);
    Q_INVOKABLE void updateAll();
    Q_INVOKABLE void cancel(const QString &key);
    // Starts the installed app.
    Q_INVOKABLE void open(const QString &key);
    // Opens a web address in the browser.
    Q_INVOKABLE void openUrl(const QString &url);
    // Puts text on the clipboard (Share's Copy Link).
    Q_INVOKABLE void copyText(const QString &text);
    // Asks the package manager how big the app is; ends in detailsFetched().
    Q_INVOKABLE void fetchDetails(const QString &key);
    // Looks again for updates (the package lists are refreshed first).
    Q_INVOKABLE void checkUpdates();

Q_SIGNALS:
    void readyChanged();
    void revisionChanged();
    void updatesChanged();
    void snapsFound(const QString &text, const QVariantList &apps);
    void detailsFetched(const QString &key, const QVariantMap &details);
    // Installing, removing or updating it did not work: why, in words.
    void failed(const QString &key, const QString &action, const QString &message);
    // It was installed, removed or updated.
    void finished(const QString &key, const QString &action);
    // How many updates the Updates page lists was written down for the menu bar.
    void updateCountNoted(int count);

private:
    struct Job {
        QString action; // "install", "remove", "update"
        double progress = -1;
        QPointer<PackageKit::Transaction> transaction;
        QString change; // snapd's change id
    };

    void loadCatalogue();
    void readInstalled();
    void readSnaps();
    void readUpdates();
    // Refreshes the package lists (if they are old, or `force`), then reads the updates.
    void checkUpdatesNow(bool force);
    // Asks snapd which snaps have a newer revision waiting.
    void checkSnapUpdates();
    void rebuildUpdateRows();
    // Leaves how many rows the Updates page has for the shell's system menu, once both
    // kinds of update are known (updateCountFile).
    void noteUpdateCount();
    // The app of the catalogue a package with an update is listed as, or "" if it is the
    // system's.
    QString appForUpdate(const QString &package) const;
    void touch();

    QVariantMap brief(const AppStream::Component &component) const;
    QVariantMap snapBrief(const QJsonObject &snap) const;
    QString iconOf(const AppStream::Component &component) const;
    bool isInstalled(const AppStream::Component &component) const;
    QString componentFor(const QString &name) const;

    void runDeb(const QString &key, const QString &action);
    void watchTransaction(const QString &key, PackageKit::Transaction *transaction, const QString &action);
    void runSnap(const QString &key, const QString &action);
    void followChange(const QString &key, const QString &change);
    void endJob(const QString &key, const QString &action, const QString &error);

    AppStream::Pool *m_pool = nullptr;
    Snapd *m_snapd = nullptr;
    bool m_ready = false;
    int m_revision = 0;
    int m_checking = 0;
    bool m_quiet = false;
    // The Debian packages' and the snaps' updates have been asked for at least once.
    bool m_debKnown = false;
    bool m_snapKnown = false;

    // The catalogue's apps by id, and in the order categories list them.
    QHash<QString, AppStream::Component> m_apps;
    QStringList m_ordered;
    QHash<QString, QString> m_idByPackage;
    // Debian packages installed: name to version.
    QHash<QString, QString> m_installed;
    // Updates waiting: package name to the id of the version it would update to, and what
    // the update says of itself.
    QHash<QString, QString> m_debUpdates;
    QHash<QString, QVariantMap> m_updateNotes;
    // Snaps: what the store said of each (by name), those installed (name to version), and
    // those with a newer revision waiting.
    mutable QHash<QString, QVariantMap> m_snapInfo;
    QHash<QString, QString> m_snapsInstalled;
    QHash<QString, QVariantMap> m_snapUpdates;
    QStringList m_snapSystemUpdates;
    // Installed snaps with no commands of their own: runtimes (gnome-46-2404, kf6-core24)
    // that apps use, which snapd calls apps; they update with the system.
    QSet<QString> m_snapRuntimes;
    bool isSnapRuntime(const QString &name) const;

    QHash<QString, Job> m_jobs;
    QVariantList m_updateRows;
};
