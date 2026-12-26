#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

// The battery and power profile: what Settings → Battery and the Control Center show.
// Read from UPower and power-profiles-daemon.
class Battery : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool present READ present NOTIFY changed)
    Q_PROPERTY(int percent READ percent NOTIFY changed)
    Q_PROPERTY(bool charging READ charging NOTIFY changed)
    Q_PROPERTY(bool onBattery READ onBattery NOTIFY changed)
    Q_PROPERTY(QString stateText READ stateText NOTIFY changed)
    Q_PROPERTY(QString timeText READ timeText NOTIFY changed)
    Q_PROPERTY(QString profile READ profile WRITE setProfile NOTIFY changed)
    Q_PROPERTY(QStringList profiles READ profiles NOTIFY changed)
    Q_PROPERTY(bool showPercent READ showPercent WRITE setShowPercent NOTIFY changed)
    Q_PROPERTY(QString icon READ icon NOTIFY changed)
    // How much the battery holds now, as a share of what it held new (UPower's Capacity),
    // 0 when not known: Settings' Battery Health.
    Q_PROPERTY(int capacity READ capacity NOTIFY changed)
    // WaveOS's Low Power Mode: never, always, only on battery or only on the power adapter
    // ("never", "always", "battery", "adapter"). Low Power is power-profiles-daemon's
    // power-saver; whichever Battery is running when the power source changes switches it.
    Q_PROPERTY(QString lowPowerMode READ lowPowerMode WRITE setLowPowerMode NOTIFY changed)

public:
    explicit Battery(QObject *parent = nullptr);

    bool present() const;
    int percent() const;
    bool charging() const;
    bool onBattery() const;
    QString stateText() const;
    QString timeText() const;
    QString profile() const;
    void setProfile(const QString &profile);
    QStringList profiles() const;
    bool showPercent() const;
    void setShowPercent(bool show);
    QString icon() const;
    int capacity() const;
    QString lowPowerMode() const;
    void setLowPowerMode(const QString &mode);
    // The battery's charge over the given number of hours, oldest first, as UPower keeps it: each
    // { time (seconds since 1970), percent, charging }.
    Q_INVOKABLE QVariantList history(int hours) const;

Q_SIGNALS:
    void changed();

private:
    void read();

    QTimer m_refresh;
    bool m_present = false;
    int m_percent = 0;
    bool m_charging = false;
    bool m_onBattery = false;
    qlonglong m_seconds = 0;
    QString m_profile;
    QStringList m_profiles;
    bool m_showPercent = true;
    int m_capacity = 0;
    QString m_lowPowerMode;
    // Whether the computer was on battery when Low Power Mode was last applied; -1 not yet.
    int m_appliedOnBattery = -1;
    void applyLowPower(bool chosen = false);
    // The settings file changed: another of WaveOS's programs (Settings) chose there.
    void readChoices();
    QFileSystemWatcher m_choices;
    // The battery itself (UPower's history is kept for it, not the display device).
    QString m_batteryPath;
};
