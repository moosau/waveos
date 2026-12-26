#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <functional>

// The computer itself, for General's Storage, Date & Time and Sharing, Login Password and
// VPN: what the disk holds, the clock and its time zone (systemd's timedated), the
// computer's name (hostnamed), Remote Login (the ssh service), the fingerprints fprintd
// keeps and NetworkManager's VPN connections. Everything is asked for and changed with
// the system's own tools, without waiting on them; what needs an administrator asks for
// the password through polkit, as WaveOS asks for it.
class Machine : public QObject
{
    Q_OBJECT
    // Storage: the disk the system is on, in bytes, and what the user's folders hold
    // (measure() reads them): each { name, bytes }.
    // The keyboard's backlight, as UPower has it: its brightness from 0 to the most it goes
    // to; the most is 0 where the keyboard has no light.
    Q_PROPERTY(int keyboardLight READ keyboardLight NOTIFY keyboardLightChanged)
    Q_PROPERTY(int keyboardLightMax READ keyboardLightMax NOTIFY keyboardLightChanged)
    Q_PROPERTY(qint64 diskTotal READ diskTotal NOTIFY storageChanged)
    Q_PROPERTY(qint64 diskFree READ diskFree NOTIFY storageChanged)
    Q_PROPERTY(QVariantList storage READ storage NOTIFY storageChanged)
    Q_PROPERTY(bool measuring READ measuring NOTIFY storageChanged)

    Q_PROPERTY(QString timeZone READ timeZone NOTIFY timeChanged)
    Q_PROPERTY(bool automaticTime READ automaticTime NOTIFY timeChanged)
    Q_PROPERTY(bool canAutomaticTime READ canAutomaticTime NOTIFY timeChanged)

    Q_PROPERTY(QString hostName READ hostName NOTIFY sharingChanged)
    Q_PROPERTY(bool remoteLoginInstalled READ remoteLoginInstalled CONSTANT)
    Q_PROPERTY(bool remoteLogin READ remoteLogin NOTIFY sharingChanged)

    Q_PROPERTY(bool fingerprintReader READ fingerprintReader NOTIFY fingerprintsChanged)
    Q_PROPERTY(QStringList fingerprints READ fingerprints NOTIFY fingerprintsChanged)

    // Each VPN connection: { name, uuid, type, active }.
    Q_PROPERTY(QVariantList vpns READ vpns NOTIFY vpnsChanged)
    // What went wrong with the last change asked for, in words; empty when it went well.
    Q_PROPERTY(QString trouble READ trouble NOTIFY troubleChanged)

public:
    explicit Machine(QObject *parent = nullptr);

    qint64 diskTotal() const;
    qint64 diskFree() const;
    QVariantList storage() const;
    bool measuring() const;
    Q_INVOKABLE void measure();

    QString timeZone() const;
    bool automaticTime() const;
    bool canAutomaticTime() const;
    Q_INVOKABLE void readTime();
    Q_INVOKABLE QStringList timeZones();
    Q_INVOKABLE void setTimeZone(const QString &zone);
    Q_INVOKABLE void setAutomaticTime(bool automatic);
    // "2026-12-01 13:05:00", the local time.
    Q_INVOKABLE void setDateTime(const QString &when);

    QString hostName() const;
    bool remoteLoginInstalled() const;
    bool remoteLogin() const;
    Q_INVOKABLE void readSharing();
    Q_INVOKABLE void setHostName(const QString &name);
    Q_INVOKABLE void setRemoteLogin(bool on);

    bool fingerprintReader() const;
    QStringList fingerprints() const;
    Q_INVOKABLE void readFingerprints();
    Q_INVOKABLE void deleteFingerprints();

    QVariantList vpns() const;
    Q_INVOKABLE void readVpns();
    Q_INVOKABLE void setVpnActive(const QString &uuid, bool active);
    // Adds the connection in an OpenVPN (.ovpn) or WireGuard (.conf) file.
    Q_INVOKABLE void importVpn(const QUrl &file);

    QString trouble() const;

    // Startup Disk: the systems GRUB can start, each { name, isDefault }, read through the
    // waveos-startup-disks helper; choosing one asks for an administrator.
    Q_PROPERTY(QVariantList startupDisks READ startupDisks NOTIFY startupDisksChanged)
    QVariantList startupDisks() const;
    Q_INVOKABLE void readStartupDisks();

    int keyboardLight() const;
    int keyboardLightMax() const;
    Q_INVOKABLE void readKeyboardLight();
    Q_INVOKABLE void setKeyboardLight(int brightness);
    Q_INVOKABLE void setStartupDisk(const QString &name);
    // Restarts into `name` this once.
    Q_INVOKABLE void restartInto(const QString &name);

    // Transfer or Reset: this account's desktop settings moved into a dated folder beside
    // them (~/.config/waveos-reset-<time>), and the account logged out, so that it comes back
    // with WaveOS's own. Returns the folder.
    Q_INVOKABLE QString resetSettings();

    // How long the screen was on and what was in front, by the hour, as the shell keeps it
    // (shell/src/Usage.cpp): { "2026-12-01T13": { screen: minutes, apps: { app: minutes } } }.
    Q_INVOKABLE QVariantMap usage() const;

Q_SIGNALS:
    void storageChanged();
    void timeChanged();
    void sharingChanged();
    void fingerprintsChanged();
    void vpnsChanged();
    void troubleChanged();
    void startupDisksChanged();
    void keyboardLightChanged();

private:
    // Runs a program and gives its output and whether it ended well, later.
    void run(const QString &program, const QStringList &arguments, std::function<void(bool, const QString &)> done);
    // Runs a change; what it printed on failure becomes `trouble`, and `after` reads again.
    void change(const QString &program, const QStringList &arguments, std::function<void()> after);
    void setTrouble(const QString &trouble);

    qint64 m_diskTotal = 0;
    qint64 m_diskFree = 0;
    QVariantList m_storage;
    bool m_measuring = false;
    QString m_timeZone;
    bool m_automaticTime = false;
    bool m_canAutomaticTime = false;
    QStringList m_timeZones;
    QString m_hostName;
    bool m_remoteLogin = false;
    bool m_fingerprintReader = false;
    QStringList m_fingerprints;
    QVariantList m_vpns;
    QString m_trouble;
    QVariantList m_startupDisks;
    int m_keyboardLight = 0;
    int m_keyboardLightMax = 0;
};
