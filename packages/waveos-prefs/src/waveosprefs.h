#pragma once

#include <QFileSystemWatcher>
#include <QJsonObject>
#include <QObject>
#include <QString>
#include <QTimer>

// Shared, file-backed WaveOS preferences (JSON at ~/.config/waveos/prefs.json).
// waveos-fallback-shell, waveos-settings-compact and future first-party apps link this library so
// settings apply live across processes without a central daemon.
class WaveOSPrefs : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString themeMode READ themeMode WRITE setThemeMode NOTIFY themeModeChanged) // light | dark | auto
    Q_PROPERTY(QString accentName READ accentName WRITE setAccentName NOTIFY accentNameChanged)
    Q_PROPERTY(QString wallpaper READ wallpaper WRITE setWallpaper NOTIFY wallpaperChanged)
    Q_PROPERTY(bool reducedTransparency READ reducedTransparency WRITE setReducedTransparency NOTIFY reducedTransparencyChanged)
    Q_PROPERTY(bool reducedMotion READ reducedMotion WRITE setReducedMotion NOTIFY reducedMotionChanged)
    Q_PROPERTY(double brightness READ brightness WRITE setBrightness NOTIFY brightnessChanged)

    Q_PROPERTY(bool dnd READ dnd WRITE setDnd NOTIFY dndChanged)
    Q_PROPERTY(int bannerTimeoutMs READ bannerTimeoutMs WRITE setBannerTimeoutMs NOTIFY bannerTimeoutMsChanged)

    Q_PROPERTY(int dockSize READ dockSize WRITE setDockSize NOTIFY dockSizeChanged)
    Q_PROPERTY(bool dockMagnification READ dockMagnification WRITE setDockMagnification NOTIFY dockMagnificationChanged)
    Q_PROPERTY(double dockMagnifyAmount READ dockMagnifyAmount WRITE setDockMagnifyAmount NOTIFY dockMagnifyAmountChanged)
    Q_PROPERTY(QString dockPosition READ dockPosition WRITE setDockPosition NOTIFY dockPositionChanged) // bottom | left | right
    Q_PROPERTY(bool dockShowIndicators READ dockShowIndicators WRITE setDockShowIndicators NOTIFY dockShowIndicatorsChanged)
    Q_PROPERTY(bool dockAnimateLaunch READ dockAnimateLaunch WRITE setDockAnimateLaunch NOTIFY dockAnimateLaunchChanged)
    Q_PROPERTY(bool dockShowFolders READ dockShowFolders WRITE setDockShowFolders NOTIFY dockShowFoldersChanged)

    Q_PROPERTY(bool menuClock24h READ menuClock24h WRITE setMenuClock24h NOTIFY menuClock24hChanged)
    Q_PROPERTY(bool menuShowDate READ menuShowDate WRITE setMenuShowDate NOTIFY menuShowDateChanged)
    Q_PROPERTY(bool menuShowWeekday READ menuShowWeekday WRITE setMenuShowWeekday NOTIFY menuShowWeekdayChanged)
    Q_PROPERTY(bool menuShowSearch READ menuShowSearch WRITE setMenuShowSearch NOTIFY menuShowSearchChanged)
    Q_PROPERTY(bool menuShowVolume READ menuShowVolume WRITE setMenuShowVolume NOTIFY menuShowVolumeChanged)
    Q_PROPERTY(bool menuShowNetwork READ menuShowNetwork WRITE setMenuShowNetwork NOTIFY menuShowNetworkChanged)

public:
    explicit WaveOSPrefs(QObject *parent = nullptr);

    static QString filePath();

    QString themeMode() const { return m_themeMode; }
    void setThemeMode(const QString &v);
    QString accentName() const { return m_accentName; }
    void setAccentName(QString v);
    QString wallpaper() const { return m_wallpaper; }
    void setWallpaper(QString v);
    bool reducedTransparency() const { return m_reducedTransparency; }
    void setReducedTransparency(bool v);
    bool reducedMotion() const { return m_reducedMotion; }
    void setReducedMotion(bool v);
    double brightness() const { return m_brightness; }
    void setBrightness(double v);

    bool dnd() const { return m_dnd; }
    void setDnd(bool v);
    int bannerTimeoutMs() const { return m_bannerTimeoutMs; }
    void setBannerTimeoutMs(int v);

    int dockSize() const { return m_dockSize; }
    void setDockSize(int v);
    bool dockMagnification() const { return m_dockMagnification; }
    void setDockMagnification(bool v);
    double dockMagnifyAmount() const { return m_dockMagnifyAmount; }
    void setDockMagnifyAmount(double v);
    QString dockPosition() const { return m_dockPosition; }
    void setDockPosition(QString v);
    bool dockShowIndicators() const { return m_dockShowIndicators; }
    void setDockShowIndicators(bool v);
    bool dockAnimateLaunch() const { return m_dockAnimateLaunch; }
    void setDockAnimateLaunch(bool v);
    bool dockShowFolders() const { return m_dockShowFolders; }
    void setDockShowFolders(bool v);

    bool menuClock24h() const { return m_menuClock24h; }
    void setMenuClock24h(bool v);
    bool menuShowDate() const { return m_menuShowDate; }
    void setMenuShowDate(bool v);
    bool menuShowWeekday() const { return m_menuShowWeekday; }
    void setMenuShowWeekday(bool v);
    bool menuShowSearch() const { return m_menuShowSearch; }
    void setMenuShowSearch(bool v);
    bool menuShowVolume() const { return m_menuShowVolume; }
    void setMenuShowVolume(bool v);
    bool menuShowNetwork() const { return m_menuShowNetwork; }
    void setMenuShowNetwork(bool v);

    Q_INVOKABLE void reset();
    Q_INVOKABLE void reload();

signals:
    void themeModeChanged();
    void accentNameChanged();
    void wallpaperChanged();
    void reducedTransparencyChanged();
    void reducedMotionChanged();
    void brightnessChanged();
    void dndChanged();
    void bannerTimeoutMsChanged();
    void dockSizeChanged();
    void dockMagnificationChanged();
    void dockMagnifyAmountChanged();
    void dockPositionChanged();
    void dockShowIndicatorsChanged();
    void dockAnimateLaunchChanged();
    void dockShowFoldersChanged();
    void menuClock24hChanged();
    void menuShowDateChanged();
    void menuShowWeekdayChanged();
    void menuShowSearchChanged();
    void menuShowVolumeChanged();
    void menuShowNetworkChanged();

private:
    void load();
    void save();
    void applySystemTheme();
    void scheduleReload();
    QJsonObject toJson() const;
    void applyJson(const QJsonObject &o);

    QFileSystemWatcher m_watcher;
    QTimer m_reloadTimer;
    bool m_loading = false;
    QByteArray m_lastWritten;

    QString m_themeMode = QStringLiteral("light");
    QString m_accentName = QStringLiteral("blue");
    QString m_wallpaper = QStringLiteral("golden-gate");
    bool m_reducedTransparency = false;
    bool m_reducedMotion = false;
    double m_brightness = 1.0;

    bool m_dnd = false;
    int m_bannerTimeoutMs = 5000;

    int m_dockSize = 52;
    bool m_dockMagnification = true;
    double m_dockMagnifyAmount = 0.34;
    QString m_dockPosition = QStringLiteral("bottom");
    bool m_dockShowIndicators = true;
    bool m_dockAnimateLaunch = true;
    bool m_dockShowFolders = true;

    bool m_menuClock24h = false;
    bool m_menuShowDate = false;
    bool m_menuShowWeekday = true;
    bool m_menuShowSearch = true;
    bool m_menuShowVolume = true;
    bool m_menuShowNetwork = true;
};
