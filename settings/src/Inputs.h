#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>

// The keyboards, mice, trackpads and pen tablets KWin reads, and their settings, through
// KWin's own input device interface. KWin keeps what is set here for each device.
class Inputs : public QObject
{
    Q_OBJECT
    // [{sysName, name, pointer, touchpad, tabletTool, tabletPad, ...every property KWin
    // gives for the device}]
    Q_PROPERTY(QVariantList devices READ devices NOTIFY changed)
    // The screens a pen tablet can be given to: [{name, label}].
    Q_PROPERTY(QVariantList screens READ screens NOTIFY changed)

public:
    explicit Inputs(QObject *parent = nullptr);

    QVariantList devices() const;
    QVariantList screens() const;

    // Sets one property of one device; the value is turned into the type KWin uses for it.
    Q_INVOKABLE void set(const QString &sysName, const QString &property, const QVariant &value);
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();

private Q_SLOTS:
    void deviceListChanged();

private:
    QVariantList m_devices;
};
