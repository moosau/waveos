#pragma once
#include <QVariantList>

#include "Appearance.h"

#include <QByteArray>
#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

// What the design system takes from the system: whether the look is dark, the accent
// colour chosen in Settings → Appearance, when scroll bars show and how large sidebars
// are, all followed as they change. And the names a
// control's size is given by. Tokens binds to this; a control never needs it except for
// the sizes: `controlSize: Design.Small`.
//
// WaveOS keeps the user's appearance in ~/.config/WaveOS/prefs.json (written by
// WaveOSPrefs): themeMode (light | dark | auto, where auto is dark 19:00–07:00),
// accentName (blue, purple, pink, red, orange, yellow, green, graphite) and
// reducedMotion / reducedTransparency. That file is followed live when present. Where it
// is absent, the KDE settings Appearance already reads (kdeglobals) remain the source, as
// before.
class Design : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QColor highlightColor READ highlightColor NOTIFY customColorsChanged)
    Q_PROPERTY(QColor folderColor READ folderColor NOTIFY customColorsChanged)
    Q_PROPERTY(bool dark READ dark NOTIFY darkChanged)
    // Transparent until a colour has been chosen, which means the kit's own accent.
    Q_PROPERTY(QColor accent READ accent NOTIFY accentChanged)
    // The chosen accent's name from WaveOS's preferences ("blue" by default).
    Q_PROPERTY(QString accentName READ accentName NOTIFY accentNameChanged)
    // WaveOS's accessibility preferences, from prefs.json. False when the file is absent.
    Q_PROPERTY(bool reducedMotion READ reducedMotion NOTIFY reducedMotionChanged)
    Q_PROPERTY(bool increaseContrast READ increaseContrast NOTIFY increaseContrastChanged)
    Q_PROPERTY(bool reducedTransparency READ reducedTransparency NOTIFY reducedTransparencyChanged)
    // Settings > Appearance's "Show scroll bars: Always": scroll bars stay, not only while
    // scrolling.
    Q_PROPERTY(bool scrollBarsAlways READ scrollBarsAlways NOTIFY scrollBarsChanged)
    // Settings > Appearance's "Sidebar icon size", as a control size: a sidebar's rows
    // are this size unless it says otherwise.
    Q_PROPERTY(int sidebarSize READ sidebarSize NOTIFY sidebarSizeChanged)

public:
    // The kit's five control sizes (its Sizes collection), smallest first. The order is
    // the order of every per-size list in Tokens and tokens.h.
    enum ControlSize {
        Mini,
        Small,
        Medium,
        Large,
        XL,
    };
    Q_ENUM(ControlSize)

    explicit Design(QObject *parent = nullptr);

    QColor highlightColor() const { return m_highlight; }
    QColor folderColor() const { return m_folder; }
    bool dark() const;
    QColor accent() const;
    QString accentName() const;
    Q_INVOKABLE QVariantList accentChoices() const;
    Q_INVOKABLE QString accentSwatch(const QColor &color) const;
    bool reducedMotion() const;
    bool increaseContrast() const { return m_increaseContrast; }
    bool reducedTransparency() const;
    bool scrollBarsAlways() const;
    int sidebarSize() const;

Q_SIGNALS:
    void customColorsChanged();
    void darkChanged();
    void accentChanged();
    void accentNameChanged();
    void reducedMotionChanged();
    void increaseContrastChanged();
    void reducedTransparencyChanged();
    void scrollBarsChanged();
    void sidebarSizeChanged();

private:
    // Reads prefs.json (or falls back to Appearance when it is absent) and brings every
    // cached value in line, signalling what changed.
    void reloadPrefs();
    void scheduleReload();
    void sync(bool forceEmit);
    void ensureWatched();
    static QString prefsPath();
    static bool autoIsDark();
    static QColor presetAccent(const QString &name, bool dark);

    // Only read here: the design system never changes the look.
    Appearance m_appearance;
    QColor m_highlight = Qt::transparent;
    QColor m_folder = Qt::transparent;
    KConfigWatcher::Ptr m_globalsWatcher;
    bool m_motionConfigured = false;
    bool m_systemReducedMotion = false;
    QFileSystemWatcher m_watcher;
    QTimer m_reloadTimer;
    QTimer m_pollTimer;
    QTimer m_autoTimer;
    QByteArray m_lastPrefsBytes;
    bool m_usePrefs = false;
    QString m_themeMode = QStringLiteral("light");
    QString m_accentNameValue = QStringLiteral("blue");
    bool m_reducedMotionValue = false;
    bool m_increaseContrast = false;
    bool m_reducedTransparencyValue = false;
    bool m_dark = false;
    QColor m_accent;
    QString m_emittedAccentName = QStringLiteral("blue");
    bool m_emittedReducedMotion = false;
    bool m_emittedReducedTransparency = false;
    bool m_prefsFilePresent = false;
};
