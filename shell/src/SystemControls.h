#pragma once

#include <QObject>

// What Control Center's smaller controls do, each through the part of the system that
// already does it: Night Shift through KWin's night light, Invert Colors and Zoom through
// KWin's effects of those names, Show Desktop and Overview through KWin's own
// shortcuts, the login window through the display manager (SDDM), and the keyboard's
// backlight through UPower. A control whose part is missing says so (the *Available
// properties) and Control Center leaves it out, as WaveOS leaves out Keyboard Brightness
// on a computer with no lit keyboard.
class SystemControls : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool nightShiftAvailable READ nightShiftAvailable NOTIFY nightShiftChanged)
    // Night Shift is warming the screen now.
    Q_PROPERTY(bool nightShift READ nightShift NOTIFY nightShiftChanged)
    // As far as the shell knows: KWin tells no one whether these effects are on, so this is
    // what Control Center last asked for, false at the start of a session.
    Q_PROPERTY(bool inverted READ inverted NOTIFY effectsChanged)
    Q_PROPERTY(bool zoomed READ zoomed NOTIFY effectsChanged)
    Q_PROPERTY(bool loginWindowAvailable READ loginWindowAvailable CONSTANT)
    Q_PROPERTY(bool keyboardLightAvailable READ keyboardLightAvailable NOTIFY keyboardLightChanged)
    // The keyboard's backlight, 0 to 1.
    Q_PROPERTY(qreal keyboardLight READ keyboardLight NOTIFY keyboardLightChanged)

public:
    explicit SystemControls(QObject *parent = nullptr);

    bool nightShiftAvailable() const;
    bool nightShift() const;
    bool inverted() const;
    bool zoomed() const;
    bool loginWindowAvailable() const;
    bool keyboardLightAvailable() const;
    qreal keyboardLight() const;

    Q_INVOKABLE void setNightShift(bool on);
    Q_INVOKABLE void setInverted(bool on);
    Q_INVOKABLE void setZoomed(bool on);
    Q_INVOKABLE void showDesktop();
    Q_INVOKABLE void overview();
    // Locks the session and shows the login window, where another account can log in, as
    // WaveOS's Fast User Switching does.
    Q_INVOKABLE void loginWindow();
    Q_INVOKABLE void setKeyboardLight(qreal level);
    // Reads again what may have changed while Control Center was closed.
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void nightShiftChanged();
    void effectsChanged();
    void keyboardLightChanged();

private Q_SLOTS:
    void nightLightChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated);

private:
    void readNightLight();
    void readKeyboardLight();
    // Night Shift on by hand until the morning (kwinrc's WaveOSUntil): ended when that
    // comes, or at once.
    void checkManual();
    void endManual();
    // Holds KWin's night light off while the shell lives.
    void holdOff();

    bool m_nightAvailable = false;
    bool m_nightRunning = false;
    bool m_nightInhibited = false;
    bool m_nightDaylight = false;
    // The cookie of KWin's night light held off by Control Center, or 0.
    uint m_inhibitCookie = 0;
    bool m_inverted = false;
    bool m_zoomed = false;
    bool m_loginWindow = false;
    int m_keyboardMax = 0;
    int m_keyboardLevel = 0;
};
