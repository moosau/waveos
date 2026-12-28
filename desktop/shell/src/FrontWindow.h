#pragma once

#include <QObject>
#include <QString>
#include <QVariantMap>

// Which app is in front, as the window manager says (desktop/front-window, a KWin script
// that reports every change of focus). The menu bar takes its app name and menus from it:
// Plasma's list of tasks leaves out dialogs, so it cannot tell on its own which app a
// Save sheet or a password prompt belongs to. Answers on the session bus as
// org.waveos.Shell /FrontWindow.
class FrontWindow : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.FrontWindow")
    // Whether the window manager has said anything yet; until it has, the menu bar goes by
    // Plasma's list alone.
    Q_PROPERTY(bool known READ known NOTIFY changed)
    // The desktop is in front (or nothing is).
    Q_PROPERTY(bool desktop READ desktop NOTIFY changed)
    // The app in front: its launcher entry's name (org.waveos.Files) where it has one,
    // and its window class.
    Q_PROPERTY(QString desktopFile READ desktopFile NOTIFY changed)
    Q_PROPERTY(QString appClass READ appClass NOTIFY changed)

public:
    explicit FrontWindow(QObject *parent = nullptr);

    bool known() const;
    bool desktop() const;
    QString desktopFile() const;
    QString appClass() const;

    // What an app's About box says, for an app that has none of its own: its name, its
    // icon's name and its version, from its launcher entry (`entry`, as the list of tasks
    // gives it: org.kde.konsole.desktop) and the package it came in. WaveOS's own apps,
    // which come with the system and not in a package, have the system's version.
    Q_INVOKABLE void requestAbout(const QString &entry);

public Q_SLOTS:
    Q_SCRIPTABLE void report(const QString &desktopFile, const QString &appClass, bool desktop);

Q_SIGNALS:
    void changed();
    void aboutReady(const QVariantMap &details);

private:
    void askAgain();

    quint64 m_aboutRequest = 0;
    bool m_known = false;
    bool m_desktop = false;
    QString m_desktopFile;
    QString m_appClass;
};
