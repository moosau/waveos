#pragma once

#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantList>

// The sound devices, as PipeWire has them: the outputs (sinks) and inputs (sources), which
// of each is the one in use, and each one's volume and mute. They are read from PipeWire's
// PulseAudio service (pactl, whose listing is JSON), which also sets the default; volume
// and mute are set with WirePlumber's wpctl, the tool the shell's own volume uses, so a
// change here is the same change the menu bar's volume makes. pactl's event stream says
// when anything changes, from here or elsewhere (a headset plugged in, the volume keys),
// and the lists are read again.
//
// And the event sounds: the sound theme KDE's notifications play from, and the sound an
// alert makes in it; and how loud alerts are and the device they play through, which
// PipeWire keeps for every stream of the Notification role (the event sounds KDE's apps and
// GTK's make, and the shell's), in its route-settings, where WirePlumber reads it.
class Sound : public QObject
{
    Q_OBJECT
    // [{id, name, description, type, volume, muted}], in PipeWire's order. `id` is the
    // node's PipeWire number, `name` its node name, `type` what kind of device it is
    // ("Built-in", "HDMI", "USB", "Bluetooth", "Virtual"), `volume` 0 to 1 on the same
    // scale as the menu bar's.
    Q_PROPERTY(QVariantList outputs READ outputs NOTIFY changed)
    Q_PROPERTY(QVariantList inputs READ inputs NOTIFY changed)
    // The node name of the output and input in use.
    Q_PROPERTY(QString defaultOutput READ defaultOutput NOTIFY changed)
    Q_PROPERTY(QString defaultInput READ defaultInput NOTIFY changed)
    // The sound themes installed: [{name, value}], value the theme's folder name.
    Q_PROPERTY(QVariantList themes READ themes CONSTANT)
    // Alerts' volume, 0 to 1 on the same scale as the outputs', and the node name of the
    // output they play through (empty: the output in use).
    Q_PROPERTY(qreal alertVolume READ alertVolume NOTIFY changed)
    Q_PROPERTY(QString alertOutput READ alertOutput NOTIFY changed)

public:
    explicit Sound(QObject *parent = nullptr);
    ~Sound() override;

    QVariantList outputs() const;
    QVariantList inputs() const;
    QString defaultOutput() const;
    QString defaultInput() const;
    QVariantList themes() const;
    qreal alertVolume() const;
    QString alertOutput() const;

    // The device with that PipeWire number becomes the one in use, and stays so.
    Q_INVOKABLE void setDefault(int id);
    Q_INVOKABLE void setVolume(int id, qreal volume);
    Q_INVOKABLE void setMuted(int id, bool muted);
    // Leans an output left (-1) or right (1), its louder channel kept as it is.
    Q_INVOKABLE void setBalance(int id, qreal balance);
    // Plays the alert sound of that theme (its "dialog-warning", or "bell"), as KDE's
    // notifications would.
    Q_INVOKABLE void playAlert(const QString &theme) const;
    Q_INVOKABLE void setAlertVolume(qreal volume);
    Q_INVOKABLE void setAlertOutput(const QString &name);

Q_SIGNALS:
    void changed();

private:
    void read();
    // Changes the device of that number in the lists at once, before PipeWire says so.
    void note(int id, const QString &key, const QVariant &value);
    void readAlerts();
    void writeAlerts();

    QVariantList m_outputs;
    QVariantList m_inputs;
    QString m_defaultOutput;
    QString m_defaultInput;
    QVariantList m_themes;
    qreal m_alertVolume = 1;
    QString m_alertOutput;
    QProcess m_events;
    QTimer m_settle;
};
