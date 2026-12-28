#pragma once

#include <QObject>
#include <QWindow>
#include <QTimer>
#include <QVariantList>

// What the shell shows of the machine and asks of it. Each thing is read or done through
// the tool or service the system already has for it; this is the one place they are named.
class Machine : public QObject
{
    Q_OBJECT
    Q_PROPERTY(qreal volume READ volume NOTIFY statusChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY statusChanged)
    // The desktop picture is light where the menu bar lies over it.
    Q_PROPERTY(bool wallpaperBright READ wallpaperBright NOTIFY statusChanged)
    // The sound outputs there are, for Control Center's Sound: [{name, description, kind}],
    // kind being "headphones", "bluetooth", "display", "usb" or "speaker"; read when asked
    // for (readOutputs), not all the time.
    Q_PROPERTY(QVariantList outputs READ outputs NOTIFY outputsChanged)
    // The name of the output sound goes to.
    Q_PROPERTY(QString output READ currentOutput NOTIFY outputsChanged)

public:
    Q_INVOKABLE QVariantMap systemDetails() const;
    explicit Machine(QObject *parent = nullptr);

    qreal volume() const;
    bool muted() const;
    bool wallpaperBright() const;
    QVariantList outputs() const;
    QString currentOutput() const;
    // Reads the outputs again, without waiting for them.
    Q_INVOKABLE void readOutputs();
    // Sends sound to the output of that name.
    Q_INVOKABLE void setOutput(const QString &name);

    // Opens Settings, at the pane of that title if one is given.
    Q_INVOKABLE void openSettings(const QString &pane = QString());
    // Has the window manager blur what is behind window (the menu bar's background, when
    // Settings shows one), or stop.
    Q_INVOKABLE void blurBehind(QWindow *window, bool on);
    // The account's full name (its user name where it has none), for "Log Out ...".
    Q_PROPERTY(QString fullName READ fullName CONSTANT)
    QString fullName() const;
    // Ends a program at once, as Force Quit does.
    Q_INVOKABLE void forceQuit(int pid);
    Q_INVOKABLE void openStore();
    Q_INVOKABLE void setVolume(qreal volume);
    Q_INVOKABLE void setMuted(bool muted);
    Q_INVOKABLE void lock();
    Q_INVOKABLE void sleep();
    // These three ask first.
    Q_INVOKABLE void restart();
    Q_INVOKABLE void shutDown();
    Q_INVOKABLE void logOut();

Q_SIGNALS:
    void statusChanged();
    // Force Quit's key was pressed: the menu bar opens the Force Quit Applications
    // window (ForceQuit.qml), with the app in use chosen in it.
    void forceQuitWanted();
    void outputsChanged();

private:
    void readStatus();
    void raiseVolume();
    void lowerVolume();
    // The click made when the volume keys change the volume, if Settings says so.
    void volumeFeedback() const;
    void toggleMute();

    QTimer m_refresh;
    bool m_reading = false;
    quint64 m_audioRevision = 0;
    qreal m_volume = 0;
    bool m_muted = false;
    QString m_wallpaper;
    bool m_wallpaperBright = false;
    QVariantList m_outputs;
    QString m_output;
};
