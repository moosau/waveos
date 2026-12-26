#pragma once

#include <QObject>
#include <QVariantList>

// Privacy & Security: what apps have been allowed, kind by kind, as the desktop portal
// keeps it (its permission store, org.freedesktop.impl.portal.PermissionStore): the camera,
// recording the screen, running in the background, the location. An app is listed once it
// has asked; its answer can be changed or taken back here. Location Services as a whole is
// geoclue's, switched off by the waveos-location helper (as an administrator, through
// polkit). Whether the disk the system is on is encrypted is read from the block devices.
class Privacy : public QObject
{
    Q_OBJECT
    // Each kind: { key, title, apps: [{ app, name, icon, allowed }] }.
    Q_PROPERTY(QVariantList kinds READ kinds NOTIFY changed)
    Q_PROPERTY(bool locationOn READ locationOn NOTIFY changed)
    Q_PROPERTY(bool diskEncrypted READ diskEncrypted CONSTANT)

public:
    explicit Privacy(QObject *parent = nullptr);

    QVariantList kinds() const;
    bool locationOn() const;
    bool diskEncrypted() const;

    Q_INVOKABLE void refresh();
    // Allows or refuses one app one kind; `allowed` false keeps it listed as refused.
    Q_INVOKABLE void setAllowed(const QString &kind, const QString &app, bool allowed);
    Q_INVOKABLE void setLocationOn(bool on);

Q_SIGNALS:
    void changed();

private:
    QVariantList m_kinds;
    bool m_locationOn = true;
};
