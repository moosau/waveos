#pragma once

#include <QList>
#include <QObject>
#include <QSet>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class WaveOSPrefs;

// Core shell services: application registry & launch, system status
// (audio, network, bluetooth), appearance, power actions, Spotlight helpers
// and the D-Bus entry points used by KWin shortcuts and automation.
class ShellBackend : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.FallbackShell")

    Q_PROPERTY(QVariantList pinnedApps READ pinnedApps CONSTANT)
    Q_PROPERTY(QVariantList apps READ apps NOTIFY appsChanged)

    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY darkChanged)
    Q_PROPERTY(double brightness READ brightness WRITE setBrightness NOTIFY brightnessChanged)

    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY volumeChanged)

    Q_PROPERTY(bool wifiEnabled READ wifiEnabled NOTIFY systemChanged)
    Q_PROPERTY(QString networkName READ networkName NOTIFY systemChanged)
    Q_PROPERTY(QString networkType READ networkType NOTIFY systemChanged)

    Q_PROPERTY(bool bluetoothEnabled READ bluetoothEnabled NOTIFY systemChanged)
    Q_PROPERTY(bool bluetoothAvailable READ bluetoothAvailable NOTIFY systemChanged)

    Q_PROPERTY(bool hasMedia READ hasMedia NOTIFY mediaChanged)
    Q_PROPERTY(bool mediaPlaying READ mediaPlaying NOTIFY mediaChanged)
    Q_PROPERTY(QString mediaTitle READ mediaTitle NOTIFY mediaChanged)
    Q_PROPERTY(QString mediaArtist READ mediaArtist NOTIFY mediaChanged)

    Q_PROPERTY(QString userName READ userName CONSTANT)

public:
    struct AppEntry {
        QString id;
        QString desktopId;
        QString name;
        QString comment;
        QString icon;
        QString exec;
        QStringList matches;
        QStringList categories;
        bool terminal = false;
        bool pinned = false;
    };

    explicit ShellBackend(WaveOSPrefs *prefs, QObject *parent = nullptr);

    QVariantList pinnedApps() const;
    QVariantList apps() const { return m_appsCache; }

    bool dark() const;
    void setDark(bool dark);
    Q_INVOKABLE void toggleDark();

    double brightness() const;
    void setBrightness(double value);

    double volume() const { return m_volume; }
    void setVolume(double value);
    bool muted() const { return m_muted; }
    Q_INVOKABLE void toggleMute();

    bool wifiEnabled() const { return m_wifiEnabled; }
    QString networkName() const { return m_networkName; }
    QString networkType() const { return m_networkType; }
    Q_INVOKABLE void setWifiEnabled(bool enabled);

    bool bluetoothEnabled() const { return m_bluetoothEnabled; }
    bool bluetoothAvailable() const { return m_bluetoothAvailable; }
    Q_INVOKABLE void setBluetoothEnabled(bool enabled);

    bool hasMedia() const { return m_hasMedia; }
    bool mediaPlaying() const { return m_mediaPlaying; }
    QString mediaTitle() const { return m_mediaTitle; }
    QString mediaArtist() const { return m_mediaArtist; }
    Q_INVOKABLE void mediaPlayPause();
    Q_INVOKABLE void mediaNext();
    Q_INVOKABLE void mediaPrevious();

    QString userName() const;

    // Application registry / launcher
    void launchExec(const QString &execLine);
    Q_INVOKABLE QVariantMap appForWindow(const QString &appId, const QString &resourceName) const;
    Q_INVOKABLE void openFolder(const QString &kind);
    Q_INVOKABLE void openPath(const QString &path);

    // Spotlight helpers
    Q_INVOKABLE QVariantList searchFiles(const QString &query) const;
    Q_INVOKABLE QVariantMap evaluate(const QString &expression) const;
    Q_INVOKABLE void copyText(const QString &text);

    // Session / power
    Q_INVOKABLE void lockScreen();
    Q_INVOKABLE void logOut();
    Q_INVOKABLE void suspendSystem();
    Q_INVOKABLE void restartSystem();
    Q_INVOKABLE void powerOffSystem();

    Q_INVOKABLE void refreshSystem();
    Q_INVOKABLE void refreshMedia();

public slots:
    // Exported over D-Bus as org.waveos.FallbackShell (used by KWin shortcut script)
    void launchApp(const QString &id);
    void toggleSpotlight();
    void openSpotlight();
    void toggleControlCenter();
    void toggleNotificationCenter();
    void openMissionControl();
    void toggleDarkMode();
    // System controls used by waveos-settings-compact over D-Bus
    void applyVolume(double value);
    void applyBrightness(double value);
    void applyWifi(bool enabled);
    void applyBluetooth(bool enabled);
    void muteToggle();
    void clearAllNotifications();
    QVariantMap systemInfo() const;
    QVariantMap systemState() const;

signals:
    void appsChanged();
    void darkChanged();
    void brightnessChanged();
    void volumeChanged();
    void systemChanged();
    void mediaChanged();

    void spotlightToggleRequested();
    void controlCenterToggleRequested();
    void notificationCenterToggleRequested();
    void missionControlRequested();
    void launcherRequested();
    void clearNotificationsRequested();

private:
    void loadApps();
    void scanDesktopDir(const QString &path, QSet<QString> &seenDesktopIds);
    QVariantMap entryToMap(const AppEntry &e) const;
    QVariantMap findApp(const QString &id) const;
    const AppEntry *findEntry(const QString &id) const;
    static QString runCommand(const QString &program, const QStringList &args, int timeoutMs = 1500);

    WaveOSPrefs *m_prefs = nullptr;
    bool m_lastDark = false;
    QTimer m_autoThemeTimer;
    QList<AppEntry> m_allEntries;
    QVariantList m_pinnedCache;
    QVariantList m_appsCache;

    double m_volume = 0.5;
    bool m_muted = false;
    bool m_wifiEnabled = true;
    QString m_networkName;
    QString m_networkType = "none";
    bool m_bluetoothEnabled = false;
    bool m_bluetoothAvailable = false;

    QString m_mediaService;
    bool m_hasMedia = false;
    bool m_mediaPlaying = false;
    QString m_mediaTitle;
    QString m_mediaArtist;

    QTimer m_systemTimer;
    QTimer m_mediaTimer;
};
