#pragma once

#include <KConfigWatcher>

#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>

// The choice of look the system has: light, dark, or automatic (light by
// day, dark at night), one accent colour for controls and selections, when scroll bars
// show and how large sidebars are. Reads what is
// in use, follows a change made anywhere else, and makes the change when asked. Shared by
// the programs that offer the choice or draw with it.
class Appearance : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY darkChanged)
    // Plasma switches between the two looks itself, at sunset and sunrise.
    Q_PROPERTY(bool automatic READ automatic WRITE setAutomatic NOTIFY automaticChanged)
    // The accent colour chosen; transparent until one has been, which means the system's
    // blue.
    Q_PROPERTY(QColor accent READ accent WRITE setAccent NOTIFY accentChanged)
    // When scroll bars show, as Settings' Show scroll bars: "automatic" or "scrolling" (while
    // scrolling or under the pointer) or "always".
    Q_PROPERTY(QString scrollBars READ scrollBars WRITE setScrollBars NOTIFY scrollBarsChanged)
    // The size of sidebars' icons and rows, as Settings' Sidebar icon size: "small",
    // "medium" or "large".
    Q_PROPERTY(QString sidebarIconSize READ sidebarIconSize WRITE setSidebarIconSize NOTIFY sidebarIconSizeChanged)

public:
    explicit Appearance(QObject *parent = nullptr);

    bool dark() const;
    // Choosing light or dark ends the automatic switching, as in Settings.
    void setDark(bool dark);
    bool automatic() const;
    void setAutomatic(bool automatic);
    QColor accent() const;
    void setAccent(const QColor &accent);
    QString scrollBars() const;
    void setScrollBars(const QString &when);
    QString sidebarIconSize() const;
    void setSidebarIconSize(const QString &size);

Q_SIGNALS:
    void darkChanged();
    void automaticChanged();
    void accentChanged();
    void scrollBarsChanged();
    void sidebarIconSizeChanged();

private:
    void readSettings();

    bool m_dark = false;
    bool m_automatic = false;
    QColor m_accent;
    QString m_scrollBars = QStringLiteral("automatic");
    QString m_sidebarIconSize = QStringLiteral("medium");
    // Writes one of WaveOS's own settings, in kdeglobals' [WaveOS], where every app sees it.
    void writeOwn(const char *key, const QString &value);
    // Whether one has been chosen: transparent stands for none.
    bool hasAccent() const { return m_accent.isValid() && m_accent.alpha() > 0; }
    KConfigWatcher::Ptr m_watcher;
    // WaveOS bridge: follows ~/.config/WaveOS/prefs.json (owned by WaveOS Shell).
    QFileSystemWatcher m_waveosWatcher;
};
