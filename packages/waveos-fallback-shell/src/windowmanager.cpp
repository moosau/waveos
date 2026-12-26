#include "windowmanager.h"

#include <KWayland/Client/connection_thread.h>
#include <KWayland/Client/registry.h>

#include <QDebug>
#include <QRect>

#include <limits>

using namespace KWayland::Client;

WindowManager::WindowManager(QObject *parent)
    : QObject(parent)
{
    auto *conn = ConnectionThread::fromApplication(this);
    if (!conn) {
        qWarning() << "waveos-fallback-shell: no Wayland connection for WindowManager";
        return;
    }
    m_registry = new Registry(this);
    m_registry->create(conn);
    connect(m_registry, &Registry::interfacesAnnounced, this, &WindowManager::initInterfaces);
    m_registry->setup();
}

void WindowManager::initInterfaces()
{
    const auto pwmIface = m_registry->interface(Registry::Interface::PlasmaWindowManagement);
    if (pwmIface.name != 0) {
        m_pwm = m_registry->createPlasmaWindowManagement(pwmIface.name, pwmIface.version, this);
        if (m_pwm) {
            connect(m_pwm, &PlasmaWindowManagement::windowCreated, this, &WindowManager::trackWindow);
            connect(m_pwm, &PlasmaWindowManagement::activeWindowChanged, this, [this]() {
                emit activeWindowChanged();
                emit windowsChanged();
            });
            connect(m_pwm, &PlasmaWindowManagement::showingDesktopChanged, this,
                    [this](bool) { emit showingDesktopChanged(); });
            for (PlasmaWindow *w : m_pwm->windows())
                trackWindow(w);
            qInfo() << "waveos-fallback-shell: PlasmaWindowManagement v" << pwmIface.version
                    << "windows:" << m_pwm->windows().size();
            emit availableChanged();
        }
    } else {
        qWarning() << "waveos-fallback-shell: PlasmaWindowManagement global was not announced by the compositor";
    }

    const auto vdmIface = m_registry->interface(Registry::Interface::PlasmaVirtualDesktopManagement);
    if (vdmIface.name != 0) {
        m_vdm = m_registry->createPlasmaVirtualDesktopManagement(vdmIface.name, vdmIface.version, this);
        if (m_vdm) {
            connect(m_vdm, &PlasmaVirtualDesktopManagement::desktopCreated, this,
                    [this](const QString &id, quint32) {
                        if (auto *d = m_vdm->getVirtualDesktop(id))
                            trackDesktop(d);
                        emit desktopsChanged();
                    });
            connect(m_vdm, &PlasmaVirtualDesktopManagement::desktopRemoved, this,
                    [this](const QString &id) {
                        for (int i = 0; i < m_desktops.size(); ++i) {
                            if (m_desktops.at(i)->id() == id)
                                m_desktops.removeAt(i);
                        }
                        emit desktopsChanged();
                    });
            connect(m_vdm, &PlasmaVirtualDesktopManagement::done, this, [this]() {
                for (PlasmaVirtualDesktop *d : m_vdm->desktops()) {
                    if (!m_desktops.contains(d))
                        trackDesktop(d);
                }
                emit desktopsChanged();
            });
            for (PlasmaVirtualDesktop *d : m_vdm->desktops())
                trackDesktop(d);
            qInfo() << "waveos-fallback-shell: PlasmaVirtualDesktopManagement desktops:" << m_vdm->desktops().size();
        }
    }
}

void WindowManager::trackWindow(PlasmaWindow *w)
{
    if (!w || m_windows.contains(w))
        return;
    m_windows.append(w);
    qInfo() << "waveos-fallback-shell: window added" << w->appId() << w->title();
    connect(w, &PlasmaWindow::unmapped, this, [this, w]() {
        qInfo() << "waveos-fallback-shell: window unmapped" << w->appId() << w->title();
        untrackWindow(w);
    });
    auto changed = [this]() { emit windowsChanged(); };
    connect(w, &PlasmaWindow::titleChanged, this, changed);
    connect(w, &PlasmaWindow::appIdChanged, this, changed);
    connect(w, &PlasmaWindow::minimizedChanged, this, changed);
    connect(w, &PlasmaWindow::maximizedChanged, this, changed);
    connect(w, &PlasmaWindow::fullscreenChanged, this, changed);
    connect(w, &PlasmaWindow::geometryChanged, this, changed);
    connect(w, &PlasmaWindow::clientGeometryChanged, this, changed);
    connect(w, &PlasmaWindow::activeChanged, this, [this]() {
        emit activeWindowChanged();
        emit windowsChanged();
    });
    connect(w, &PlasmaWindow::plasmaVirtualDesktopEntered, this, [this](const QString &) {
        emit windowsChanged();
        emit desktopsChanged();
    });
    connect(w, &PlasmaWindow::plasmaVirtualDesktopLeft, this, [this](const QString &) {
        emit windowsChanged();
        emit desktopsChanged();
    });
    emit windowsChanged();
    emit activeWindowChanged();
}

void WindowManager::untrackWindow(PlasmaWindow *w)
{
    if (!m_windows.removeAll(w))
        return;
    emit windowsChanged();
    emit activeWindowChanged();
}

void WindowManager::trackDesktop(PlasmaVirtualDesktop *d)
{
    if (!d || m_desktops.contains(d))
        return;
    m_desktops.append(d);
    connect(d, &PlasmaVirtualDesktop::activated, this, [this]() {
        emit desktopsChanged();
    });
    connect(d, &PlasmaVirtualDesktop::deactivated, this, [this]() {
        emit desktopsChanged();
    });
    connect(d, &PlasmaVirtualDesktop::removed, this, [this, d]() {
        m_desktops.removeAll(d);
        emit desktopsChanged();
    });
}

QVariantMap WindowManager::windowToMap(PlasmaWindow *w) const
{
    QVariantMap m;
    m[QStringLiteral("uuid")] = QString::fromUtf8(w->uuid());
    m[QStringLiteral("title")] = w->title();
    m[QStringLiteral("appId")] = w->appId();
    m[QStringLiteral("resourceName")] = w->resourceName();
    m[QStringLiteral("active")] = w->isActive();
    m[QStringLiteral("minimized")] = w->isMinimized();
    m[QStringLiteral("maximized")] = w->isMaximized();
    m[QStringLiteral("fullscreen")] = w->isFullscreen();
    m[QStringLiteral("onAllDesktops")] = w->isOnAllDesktops();
    m[QStringLiteral("skipTaskbar")] = w->skipTaskbar();
    m[QStringLiteral("desktops")] = w->plasmaVirtualDesktops();
    const QRect g = w->geometry();
    m[QStringLiteral("x")] = g.x();
    m[QStringLiteral("y")] = g.y();
    m[QStringLiteral("width")] = g.width();
    m[QStringLiteral("height")] = g.height();
    return m;
}

QVariantList WindowManager::windows() const
{
    QVariantList list;
    for (PlasmaWindow *w : m_windows) {
        if (!w || w->skipTaskbar())
            continue;
        list.append(windowToMap(w));
    }
    return list;
}

QVariantMap WindowManager::activeWindow() const
{
    if (m_pwm && m_pwm->activeWindow())
        return windowToMap(m_pwm->activeWindow());
    return {};
}

QVariantList WindowManager::desktops() const
{
    QVariantList list;
    if (m_vdm) {
        for (PlasmaVirtualDesktop *d : m_vdm->desktops()) {
            QVariantMap m;
            m[QStringLiteral("id")] = d->id();
            m[QStringLiteral("name")] = d->name();
            m[QStringLiteral("active")] = d->isActive();
            list.append(m);
        }
    }
    if (list.isEmpty()) {
        QVariantMap m;
        m[QStringLiteral("id")] = QStringLiteral("1");
        m[QStringLiteral("name")] = QStringLiteral("Desktop 1");
        m[QStringLiteral("active")] = true;
        list.append(m);
    }
    return list;
}

QString WindowManager::activeDesktopId() const
{
    if (m_vdm) {
        for (PlasmaVirtualDesktop *d : m_vdm->desktops()) {
            if (d->isActive())
                return d->id();
        }
    }
    const QVariantList ds = desktops();
    return ds.isEmpty() ? QStringLiteral("1") : ds.first().toMap().value(QStringLiteral("id")).toString();
}

bool WindowManager::showingDesktop() const
{
    return m_pwm && m_pwm->isShowingDesktop();
}

PlasmaWindow *WindowManager::findWindow(const QString &uuid) const
{
    for (PlasmaWindow *w : m_windows) {
        if (w && QString::fromUtf8(w->uuid()) == uuid)
            return w;
    }
    return nullptr;
}

void WindowManager::activateWindow(const QString &uuid)
{
    if (auto *w = findWindow(uuid))
        w->requestActivate();
}

void WindowManager::closeWindow(const QString &uuid)
{
    if (auto *w = findWindow(uuid))
        w->requestClose();
}

void WindowManager::minimizeWindow(const QString &uuid)
{
    if (auto *w = findWindow(uuid))
        w->requestToggleMinimized();
}

void WindowManager::toggleMaximizeWindow(const QString &uuid)
{
    if (auto *w = findWindow(uuid))
        w->requestToggleMaximized();
}

void WindowManager::toggleFullscreenWindow(const QString &uuid)
{
    if (auto *w = findWindow(uuid))
        w->requestToggleFullscreen();
}

void WindowManager::toggleShowDesktop()
{
    if (m_pwm)
        m_pwm->setShowingDesktop(!m_pwm->isShowingDesktop());
}

void WindowManager::activateDesktop(const QString &id)
{
    if (!m_vdm)
        return;
    if (auto *d = m_vdm->getVirtualDesktop(id))
        d->requestActivate();
}

void WindowManager::addDesktop()
{
    if (m_vdm)
        m_vdm->requestCreateVirtualDesktop(QString(), std::numeric_limits<quint32>::max());
}

void WindowManager::removeDesktop(const QString &id)
{
    if (m_vdm)
        m_vdm->requestRemoveVirtualDesktop(id);
}
