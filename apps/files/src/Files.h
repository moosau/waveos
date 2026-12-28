#pragma once

#include <QDBusContext>
#include <QObject>
#include <QPointer>
#include <QStringList>
#include <QVariant>

class QQmlApplicationEngine;
class QQuickWindow;

// Files itself: its windows (one FilesWindow.qml each), the one Files that runs (a
// second start hands what it was asked to it, over the session bus), the system's
// file manager interface other programs ask to show files with
// (org.freedesktop.FileManager1), and what is remembered of each folder.
class Files : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Files")

public:
    explicit Files(QQmlApplicationEngine *engine, QObject *parent = nullptr);

    // Becomes the one Files that runs (true: open the windows asked for), or hands what
    // was asked to the one that does (false: there is nothing more to do). A Files that
    // is quitting, or was killed and is not yet gone, is waited for and then taken over
    // from; as a service (`service`), with nothing to hand over, it only takes over.
    bool claimOrHandOver(const QStringList &urls, bool newWindow, const QStringList &select, bool service);
    // Whether the last window has closed and Files is on its way out: it then takes no
    // more requests, so that the start that sent one opens the window itself.
    bool isQuitting() const { return m_quitting; }

    // A window at `url` (the default place if empty), with `select` selected in it.
    Q_INVOKABLE void newWindow(const QString &url = QString(), const QStringList &select = {});
    // A window with these tabs (each as FilesWindow.tabState() gives it), showing the one
    // at `current`: a tab moved to a window of its own.
    Q_INVOKABLE void newWindowWithTabs(const QVariantList &tabs, int current);
    // Files's windows, for Window > Merge All Windows.
    Q_INVOKABLE QVariantList windows() const;
    // The view a folder was last shown in (0 icons, 1 list, 2 columns, 3 gallery), or -1.
    Q_INVOKABLE int viewModeFor(const QString &url) const;
    Q_INVOKABLE void setViewModeFor(const QString &url, int mode);
    // Where a new window opens.
    Q_INVOKABLE QString defaultUrl() const;
    // Turns what was typed on the command line (a path, a URL) into a URL.
    static QString urlFromArgument(const QString &argument);

    int windowCount() const;

public Q_SLOTS:
    // From a second start of Files: open these (each in a window of its own).
    Q_SCRIPTABLE void Open(const QStringList &urls, bool newWindow, const QStringList &select, const QString &activationToken);

private:
    // Takes the bus name (from a Files that cannot answer, with `replace`), and offers
    // what Files does on the bus; false if another Files has the name.
    bool claim(bool replace);
    void activate(QQuickWindow *window, const QString &token);
    void quitWhenDone();
    // Makes a FilesWindow with these properties and keeps it among Files's windows.
    QQuickWindow *makeWindow(const QVariantMap &properties);

    QQmlApplicationEngine *m_engine;
    QList<QPointer<QQuickWindow>> m_windows;
    bool m_quitting = false;
};

// org.freedesktop.FileManager1, at /org/freedesktop/FileManager1: what browsers, editors
// and the like call to show a downloaded file "in its folder".
class FileManager1 : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.FileManager1")

public:
    explicit FileManager1(Files *files);

public Q_SLOTS:
    Q_SCRIPTABLE void ShowFolders(const QStringList &uris, const QString &startupId);
    Q_SCRIPTABLE void ShowItems(const QStringList &uris, const QString &startupId);
    Q_SCRIPTABLE void ShowItemProperties(const QStringList &uris, const QString &startupId);

private:
    // True, with an error sent back, when Files is quitting and cannot show anything.
    bool refused();

    Files *m_files;
};
