#pragma once

#include <QObject>
#include <QString>

// Whether Search is showing, and which of its two faces: the search field, or every
// app in a grid. It is opened from outside the shell: by the dock's app button and by a
// key (desktop/search-key), both through the session bus, where the shell answers as
// org.waveos.Shell.
//
// And by typing on the bare desktop, which Plasma hands to its own launcher (KRunner) by its
// name on the bus. The shell has that name, so what is typed comes here. Whoever turned that
// off (krunnerrc's ActivateWhenTypingOnDesktop) has it stay off: Plasma then hands nothing over.
class Search : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Shell")
    Q_PROPERTY(bool open READ open WRITE setOpen NOTIFY openChanged)
    // Showing every app, not the search field alone.
    Q_PROPERTY(bool apps READ apps WRITE setApps NOTIFY appsChanged)

public:
    explicit Search(QObject *parent = nullptr);

    bool open() const;
    void setOpen(bool open);
    bool apps() const;
    void setApps(bool apps);
    // Shown with this typed in it: all that was typed on the desktop up to now.
    void type(const QString &text);

public Q_SLOTS:
    // The search field: shown, or put away if Search is up.
    Q_SCRIPTABLE void toggleSearch();
    // Every app: shown, or put away if that is what is up.
    Q_SCRIPTABLE void toggleApps();

Q_SIGNALS:
    void openChanged();
    void appsChanged();
    void typed(const QString &text);

private:
    bool m_open = false;
    bool m_apps = false;
};
