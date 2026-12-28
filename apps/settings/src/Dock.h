#pragma once

#include <KSharedConfig>
#include <QObject>
#include <QVariant>

// The Dock, as Settings > Desktop & Dock sets it: its size, how much an icon grows under the
// pointer, the dots under running apps and the bounce of a starting app. They are kept in
// waveosdockrc, which the shell's Dock (shell/src/DockStore) reads again as it is written.
class Dock : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool present READ present NOTIFY changed)
    Q_PROPERTY(int iconSize READ iconSize WRITE setIconSize NOTIFY changed)
    // Percent an icon grows by under the pointer; 0 is off.
    Q_PROPERTY(int magnification READ magnification WRITE setMagnification NOTIFY changed)
    Q_PROPERTY(bool showIndicators READ showIndicators WRITE setShowIndicators NOTIFY changed)
    Q_PROPERTY(bool animateLaunch READ animateLaunch WRITE setAnimateLaunch NOTIFY changed)
    // The edge of the screen it is on, "left", "bottom" or "right", and whether it hides
    // until the pointer is at that edge.
    Q_PROPERTY(QString position READ position WRITE setPosition NOTIFY changed)
    Q_PROPERTY(bool autoHide READ autoHide WRITE setAutoHide NOTIFY changed)
    // A minimized window goes into its app's icon, and not into a place of its own; and the
    // apps opened last are shown after the ones kept.
    Q_PROPERTY(bool intoIcon READ intoIcon WRITE setIntoIcon NOTIFY changed)
    Q_PROPERTY(bool showRecents READ showRecents WRITE setShowRecents NOTIFY changed)

public:
    explicit Dock(QObject *parent = nullptr);

    bool present() const;
    int iconSize() const;
    void setIconSize(int size);
    int magnification() const;
    void setMagnification(int percent);
    bool showIndicators() const;
    void setShowIndicators(bool show);
    bool animateLaunch() const;
    void setAnimateLaunch(bool animate);
    QString position() const;
    void setPosition(const QString &edge);
    bool autoHide() const;
    void setAutoHide(bool hide);
    bool intoIcon() const;
    void setIntoIcon(bool into);
    bool showRecents() const;
    void setShowRecents(bool show);

Q_SIGNALS:
    void changed();

private:
    void read();
    void write(const char *key, const QVariant &value);

    KSharedConfigPtr m_config;
    int m_iconSize = 50;
    int m_magnification = 31;
    bool m_showIndicators = true;
    bool m_animateLaunch = true;
    QString m_position = QStringLiteral("bottom");
    bool m_autoHide = false;
    bool m_intoIcon = false;
    bool m_showRecents = true;
};
