#pragma once

#include <KSharedConfig>
#include <QFileSystemWatcher>
#include <QObject>
#include <QVariant>

// What Settings sets for the shell itself, in waveosshellrc: the menu bar's items and clock
// (Settings > Menu Bar) and what Search searches (Settings > Search). Read again as
// Settings writes it, so a change shows at once. A binding reads a value as
//     shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "Search", true)
// to be read again when it changes.
class ShellPrefs : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY changed)

public:
    explicit ShellPrefs(QObject *parent = nullptr);

    int revision() const;
    Q_INVOKABLE QVariant read(const QString &group, const QString &key, const QVariant &fallback) const;

Q_SIGNALS:
    void changed();

private:
    void rewatch();
    void reload();

    KSharedConfigPtr m_config;
    // KConfig's own watcher missed the writes here; the file system's does not.
    QFileSystemWatcher m_watch;
    int m_revision = 0;
};
