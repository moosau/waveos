#pragma once

#include <QList>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

#include <KWayland/Client/plasmavirtualdesktop.h>
#include <KWayland/Client/plasmawindowmanagement.h>

namespace KWayland
{
namespace Client
{
class Registry;
}
}

// Tracks open windows and virtual desktops through KWin's Plasma window
// management Wayland protocol (org_kde_plasma_window_management).
class WindowManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList windows READ windows NOTIFY windowsChanged)
    Q_PROPERTY(QVariantMap activeWindow READ activeWindow NOTIFY activeWindowChanged)
    Q_PROPERTY(QVariantList desktops READ desktops NOTIFY desktopsChanged)
    Q_PROPERTY(QString activeDesktopId READ activeDesktopId NOTIFY desktopsChanged)
    Q_PROPERTY(bool showingDesktop READ showingDesktop NOTIFY showingDesktopChanged)
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)

public:
    explicit WindowManager(QObject *parent = nullptr);

    QVariantList windows() const;
    QVariantMap activeWindow() const;
    QVariantList desktops() const;
    QString activeDesktopId() const;
    bool showingDesktop() const;
    bool available() const { return m_pwm != nullptr; }

    Q_INVOKABLE void activateWindow(const QString &uuid);
    Q_INVOKABLE void closeWindow(const QString &uuid);
    Q_INVOKABLE void minimizeWindow(const QString &uuid);
    Q_INVOKABLE void toggleMaximizeWindow(const QString &uuid);
    Q_INVOKABLE void toggleFullscreenWindow(const QString &uuid);
    Q_INVOKABLE void toggleShowDesktop();

    Q_INVOKABLE void activateDesktop(const QString &id);
    Q_INVOKABLE void addDesktop();
    Q_INVOKABLE void removeDesktop(const QString &id);

signals:
    void windowsChanged();
    void activeWindowChanged();
    void desktopsChanged();
    void showingDesktopChanged();
    void availableChanged();

private:
    void initInterfaces();
    void trackWindow(KWayland::Client::PlasmaWindow *w);
    void untrackWindow(KWayland::Client::PlasmaWindow *w);
    void trackDesktop(KWayland::Client::PlasmaVirtualDesktop *d);
    QVariantMap windowToMap(KWayland::Client::PlasmaWindow *w) const;
    KWayland::Client::PlasmaWindow *findWindow(const QString &uuid) const;

    KWayland::Client::Registry *m_registry = nullptr;
    KWayland::Client::PlasmaWindowManagement *m_pwm = nullptr;
    KWayland::Client::PlasmaVirtualDesktopManagement *m_vdm = nullptr;
    QList<KWayland::Client::PlasmaWindow *> m_windows;
    QList<KWayland::Client::PlasmaVirtualDesktop *> m_desktops;
};
