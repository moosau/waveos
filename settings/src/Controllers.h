#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>

// The game controllers connected: every input device the kernel gives a joystick
// handle, looked at again while a page shows them.
class Controllers : public QObject
{
    Q_OBJECT
    // [{name, handle}]
    Q_PROPERTY(QVariantList connected READ connected NOTIFY changed)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)

public:
    explicit Controllers(QObject *parent = nullptr);

    QVariantList connected() const;
    bool active() const;
    void setActive(bool active);

Q_SIGNALS:
    void changed();
    void activeChanged();

private:
    void refresh();

    QVariantList m_connected;
    QTimer m_poll;
};
