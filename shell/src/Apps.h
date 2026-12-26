#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// The apps that are installed, for Search to list, search and start. They are read
// from the launcher entries the desktop standard puts in "applications" directories;
// an entry found earlier hides one of the same name found later, as everywhere else.
class Apps : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // Every app, by name: [{id, name, icon, about, entry, words, kind}].
    Q_PROPERTY(QVariantList all READ all NOTIFY changed)
    // The kinds of app there are among them ("Utilities", "Social"), in a set order.
    Q_PROPERTY(QStringList kinds READ kinds NOTIFY changed)
    // The row over the Applications view: the apps started last, the latest first,
    // made up to a full row with others.
    Q_PROPERTY(QVariantList suggested READ suggested NOTIFY suggestedChanged)
    // The Applications view shows the apps as a grid of icons, as the design reference does, not as
    // a list; the list is chosen in its "..." menu. It is kept from one time to the next.
    Q_PROPERTY(bool grid READ grid WRITE setGrid NOTIFY gridChanged)

public:
    explicit Apps(QObject *parent = nullptr);

    QVariantList all() const;
    QStringList kinds() const;
    QVariantList suggested() const;
    bool grid() const;
    void setGrid(bool grid);
    // The apps `text` could mean, the likeliest first.
    Q_INVOKABLE QVariantList matching(const QString &text) const;
    Q_INVOKABLE void start(const QVariantMap &app);
    // Forgets the apps opened from Search, which it suggests first (Settings > Search's
    // Delete Search History).
    Q_INVOKABLE void forgetRecent();
    // Runs one of an app's own commands (Files's --new-window), for Search's Actions.
    Q_INVOKABLE void run(const QString &program, const QStringList &arguments = {}) const;

Q_SIGNALS:
    void changed();
    void suggestedChanged();
    void gridChanged();

private:
    void read();

    QFileSystemWatcher m_watcher;
    QVariantList m_apps;
    // The ids of the apps started last, the latest first.
    QStringList m_recent;
    bool m_grid = true;
};
