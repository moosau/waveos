#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// Which controls Control Center shows, and in what order, kept from one session to the
// next in ~/.config/waveos/controlcenter.json: {"controls": ["network", "playing", ...],
// "sizes": {"network": "1x1"}}, sizes kept only for the controls made another size than
// their own.
// The order is the order they are laid into Control Center's grid of four columns, each in
// the first place it fits (ControlCenter.qml). Before the account has ever changed them,
// `placed` is false and Control Center shows the ones it always has.
class ControlLayout : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QStringList controls READ controls NOTIFY changed)
    Q_PROPERTY(bool placed READ placed NOTIFY changed)
    // A control's size, "<columns>x<rows>", where it was resized.
    Q_PROPERTY(QVariantMap sizes READ sizes NOTIFY changed)

public:
    explicit ControlLayout(QObject *parent = nullptr);

    QStringList controls() const;
    bool placed() const;
    QVariantMap sizes() const;
    // Keeps `controls`, at `sizes`, as the layout, and writes it out.
    Q_INVOKABLE void save(const QStringList &controls, const QVariantMap &sizes = QVariantMap());

Q_SIGNALS:
    void changed();

private:
    static QString path();

    QStringList m_controls;
    QVariantMap m_sizes;
    bool m_placed = false;
};
