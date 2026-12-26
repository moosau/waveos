#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class WaveOSPrefs;
class QDBusInterface;
class QProcess;

// Backend for WaveOS Settings: aggregates live system state from the running
// waveos-fallback-shell over D-Bus, resolves theme/wallpaper assets, and provides
// single-instance, deep-linkable pane navigation (org.waveos.SettingsCompact).
class SettingsBackend : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.SettingsCompact")

    Q_PROPERTY(bool dark READ dark NOTIFY darkChanged)

    Q_PROPERTY(double volume READ volume NOTIFY systemChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY systemChanged)
    Q_PROPERTY(bool wifiEnabled READ wifiEnabled NOTIFY systemChanged)
    Q_PROPERTY(QString networkName READ networkName NOTIFY systemChanged)
    Q_PROPERTY(QString networkType READ networkType NOTIFY systemChanged)
    Q_PROPERTY(bool bluetoothEnabled READ bluetoothEnabled NOTIFY systemChanged)
    Q_PROPERTY(bool bluetoothAvailable READ bluetoothAvailable NOTIFY systemChanged)

    Q_PROPERTY(QString userName READ userName CONSTANT)
    Q_PROPERTY(QString hostName READ hostName CONSTANT)
    Q_PROPERTY(QVariantMap systemInfo READ systemInfo NOTIFY systemInfoChanged)
    Q_PROPERTY(QVariantMap screenInfo READ screenInfo NOTIFY screenInfoChanged)

    Q_PROPERTY(bool updatesChecking READ updatesChecking NOTIFY updatesChanged)
    Q_PROPERTY(QString updatesText READ updatesText NOTIFY updatesChanged)
    Q_PROPERTY(QVariantList updatesList READ updatesList NOTIFY updatesChanged)
    Q_PROPERTY(int updatesCount READ updatesCount NOTIFY updatesChanged)

    Q_PROPERTY(QString initialPane READ initialPane WRITE setInitialPane)

public:
    explicit SettingsBackend(WaveOSPrefs *prefs, QObject *parent = nullptr);

    bool dark() const;
    double volume() const { return m_volume; }
    bool muted() const { return m_muted; }
    bool wifiEnabled() const { return m_wifiEnabled; }
    QString networkName() const { return m_networkName; }
    QString networkType() const { return m_networkType; }
    bool bluetoothEnabled() const { return m_bluetoothEnabled; }
    bool bluetoothAvailable() const { return m_bluetoothAvailable; }

    QString userName() const;
    QString hostName() const;
    QVariantMap systemInfo() const { return m_systemInfo; }
    QVariantMap screenInfo() const { return m_screenInfo; }

    bool updatesChecking() const { return m_updatesChecking; }
    QString updatesText() const { return m_updatesText; }
    QVariantList updatesList() const { return m_updatesList; }
    int updatesCount() const { return m_updatesList.size(); }

    QString initialPane() const { return m_initialPane; }
    void setInitialPane(const QString &id) { m_initialPane = id; }

    Q_INVOKABLE void refreshSystemState();
    Q_INVOKABLE void refreshSystemInfo();

    Q_INVOKABLE void setVolume(double v);
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void setWifiEnabled(bool on);
    Q_INVOKABLE void setBluetoothEnabled(bool on);
    Q_INVOKABLE void checkUpdates();
    Q_INVOKABLE void sendTestNotification();
    Q_INVOKABLE void clearNotifications();

    Q_INVOKABLE QString wallpaperUrl(const QString &id) const;
    Q_INVOKABLE QString currentWallpaperUrl() const;

public slots:
    // Exported on D-Bus (org.waveos.SettingsCompact) for single-instance deep links
    void showPane(const QString &id);

signals:
    void darkChanged();
    void systemChanged();
    void systemInfoChanged();
    void screenInfoChanged();
    void updatesChanged();
    void paneRequested(const QString &id);
    void raiseRequested();

private:
    QVariantMap shellState() const;
    void callShell(const QString &method, const QVariantList &args = {}) const;

    WaveOSPrefs *m_prefs = nullptr;
    QDBusInterface *m_shell = nullptr;
    QProcess *m_updatesProc = nullptr;

    double m_volume = 0.5;
    bool m_muted = false;
    bool m_wifiEnabled = false;
    QString m_networkName;
    QString m_networkType = QStringLiteral("none");
    bool m_bluetoothEnabled = false;
    bool m_bluetoothAvailable = false;

    QVariantMap m_systemInfo;
    QVariantMap m_screenInfo;
    QString m_initialPane;

    bool m_updatesChecking = false;
    QString m_updatesText;
    QVariantList m_updatesList;

    QTimer m_stateTimer;
    QTimer m_autoThemeTimer;
    bool m_lastDark = false;
};
