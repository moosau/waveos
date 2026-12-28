#pragma once

#include <QImage>
#include <QObject>
#include <QRect>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

#include <functional>

class Clipboard;
class QQmlEngine;
class ScreenRecorder;

// Screenshots and screen recordings, all of them WaveOS's own, as the design reference has them:
//
// - the toolbar (ScreenshotBar.qml, Meta+Shift+5 or Print): what it is set to take and
//   where that goes, a timer and a few switches, and for a part of the screen the part
//   last chosen, with handles to change it;
// - the whole screen at once (Meta+Shift+3), each screen into a file of its own;
// - a part of the screen dragged out with a crosshair, or with Space a window
//   (Meta+Shift+4), in ScreenshotOverlay.qml;
// - the floating thumbnail (ScreenshotThumbnail.qml), which holds the picture for a few
//   seconds before it is saved, to be opened, dragged somewhere or put elsewhere first;
// - the timer's countdown (ScreenshotCountdown.qml), and while a recording runs its stop
//   button in the menu bar.
//
// The pictures come from the window manager itself, through its ScreenShot2 interface on
// the session bus, which it answers only for programs whose launcher entry asks for it
// (waveos-shell.desktop); films come from its screencast stream (ScreenRecorder). The keys
// are heard by the window manager (desktop/screenshot-key), which tells the shell through
// the session bus, where the shell answers as org.waveos.Shell; this object is at
// /Screenshot.
//
// The settings are kept in ~/.config/waveos/screenshot.conf, so the bar opens as it was left.
class Screenshot : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Screenshot")
    Q_PROPERTY(bool open READ open WRITE setOpen NOTIFY openChanged)
    // What Capture takes: one of Mode.
    Q_PROPERTY(int mode READ mode WRITE setMode NOTIFY settingsChanged)
    // Where it goes: "desktop", "documents", "folder" (the one chosen with Other
    // Location...), "clipboard", "mail" or "preview".
    Q_PROPERTY(QString saveTo READ saveTo WRITE setSaveTo NOTIFY settingsChanged)
    // The folder chosen with Other Location..., and its name for the menu. Empty if none.
    Q_PROPERTY(QString folder READ folder NOTIFY settingsChanged)
    Q_PROPERTY(QString folderName READ folderName NOTIFY settingsChanged)
    // Seconds to wait before taking it: 0, 5 or 10.
    Q_PROPERTY(int timer READ timer WRITE setTimer NOTIFY settingsChanged)
    Q_PROPERTY(bool thumbnail READ thumbnail WRITE setThumbnail NOTIFY settingsChanged)
    Q_PROPERTY(bool rememberSelection READ rememberSelection WRITE setRememberSelection NOTIFY settingsChanged)
    Q_PROPERTY(bool pointer READ pointer WRITE setPointer NOTIFY settingsChanged)
    // The part of the screen chosen last, in the desktop's coordinates; empty if none.
    Q_PROPERTY(QRect selection READ selection WRITE setSelection NOTIFY settingsChanged)

    // The crosshair (or, in window mode, the camera) is up on the screens.
    Q_PROPERTY(bool selecting READ selecting NOTIFY selectingChanged)
    // It is choosing a window, not dragging out a part.
    Q_PROPERTY(bool windowMode READ windowMode WRITE setWindowMode NOTIFY selectingChanged)
    // The windows that can be taken, the frontmost first: {id, x, y, width, height}, in
    // the desktop's coordinates.
    Q_PROPERTY(QVariantList windows READ windows NOTIFY windowsChanged)
    // Seconds left before the timer takes the picture or starts the film; 0 if none.
    Q_PROPERTY(int countdown READ countdown NOTIFY countdownChanged)
    // The part of the screen the countdown is for, in the desktop's coordinates.
    Q_PROPERTY(QRect countdownArea READ countdownArea NOTIFY countdownChanged)
    Q_PROPERTY(bool recording READ recording NOTIFY recordingChanged)
    // The picture or film the floating thumbnail is for: {file, picture (a file: URL of a
    // still), video, width, height, serial}; empty while there is none.
    Q_PROPERTY(QVariantMap shot READ shot NOTIFY shotChanged)

public:
    enum Mode {
        Screen,
        Window,
        Selection,
        RecordScreen,
        RecordSelection,
    };
    Q_ENUM(Mode)

    explicit Screenshot(QObject *parent = nullptr);
    ~Screenshot() override;

    void setClipboard(Clipboard *clipboard);
    void setEngine(QQmlEngine *engine);
    // A picture of one window as it is, without its shadow, for the Dock (WindowPictures).
    void pictureOf(const QString &window, const std::function<void(QImage)> &done);

    bool open() const;
    void setOpen(bool open);
    int mode() const;
    void setMode(int mode);
    QString saveTo() const;
    void setSaveTo(const QString &saveTo);
    QString folder() const;
    QString folderName() const;
    int timer() const;
    void setTimer(int timer);
    bool thumbnail() const;
    void setThumbnail(bool on);
    bool rememberSelection() const;
    void setRememberSelection(bool on);
    bool pointer() const;
    void setPointer(bool on);
    QRect selection() const;
    void setSelection(const QRect &selection);
    bool selecting() const;
    bool windowMode() const;
    void setWindowMode(bool on);
    QVariantList windows() const;
    int countdown() const;
    QRect countdownArea() const;
    bool recording() const;
    QVariantMap shot() const;

    // The bar's Capture (or Record): puts the bar away and takes what the mode says, once
    // the bar is off the screen. A part of the screen is the one in `selection`.
    Q_INVOKABLE void capture();
    // Puts the bar away and asks for a folder to save into (Other Location...); the bar
    // comes back when one is chosen or the asking is cancelled.
    Q_INVOKABLE void chooseFolder();

    // From the crosshair: the part dragged out (in the desktop's coordinates), the window
    // clicked (with its shadow or without), or nothing.
    Q_INVOKABLE void takeArea(const QRect &area);
    Q_INVOKABLE void takeWindow(const QString &id, bool shadow);
    Q_INVOKABLE void cancelSelecting();

    // From the floating thumbnail. Kept: saved where the bar says (when it goes by itself,
    // is swiped away or closed). Opened: saved, and opened in Preview (or, for a film, the
    // film player). Moved to "desktop", "documents" or "clipboard" instead. Shown in its
    // folder, Deleted, or dropped somewhere else by a drag, which takes the place of saving.
    Q_INVOKABLE void keepShot();
    Q_INVOKABLE void openShot();
    Q_INVOKABLE void moveShot(const QString &where);
    Q_INVOKABLE void revealShot();
    Q_INVOKABLE void deleteShot();
    Q_INVOKABLE void shotDropped();

public Q_SLOTS:
    // The bar: shown, or put away if it is up.
    Q_SCRIPTABLE void toggleScreenshot();
    // The bar with its Options menu open, as for a screenshot of the menu.
    Q_SCRIPTABLE void showScreenshotOptions();
    // Meta+Shift+3: every screen, at once.
    Q_SCRIPTABLE void captureEntireScreen();
    // Meta+Shift+4: the crosshair.
    Q_SCRIPTABLE void captureSelection();
    // The stop button: ends the recording.
    Q_SCRIPTABLE void stopRecording();
    // The window manager's answer to the question of what windows there are (asked by a
    // script it is given, kwinWindows below): a JSON list, the frontmost last.
    Q_SCRIPTABLE void windowsFound(const QString &json);

private Q_SLOTS:
    void folderChosen(uint response, const QVariantMap &results);

Q_SIGNALS:
    void openChanged();
    void settingsChanged();
    void optionsRequested();
    void selectingChanged();
    void windowsChanged();
    void countdownChanged();
    void recordingChanged();
    void shotChanged();

private:
    // What is done with the pictures once taken (or the film once written).
    struct Taken {
        QList<QImage> pictures;
        QString video;
        QImage still;
    };

    void save();
    void setSelecting(bool on, bool windows);
    void askForWindows();
    // Waits out the timer (with its countdown over `area`) when the bar asked for one,
    // then does `then`.
    void afterTimer(bool timed, const QRect &area, const std::function<void()> &then);
    void tick();
    // Asks the window manager for a picture: `method` of ScreenShot2 with `arguments`
    // before its options and the pipe. `done` gets it, or a null picture.
    void grab(const QString &method, const QVariantList &arguments, bool pointer, bool shadow, const std::function<void(QImage)> &done);
    void takeScreens(bool timed);
    void startRecording(const QRect &area);
    void deliver(const Taken &taken);
    void shutter() const;

    // Where a file goes, named as WaveOS names it ("Screenshot 2026-11-16 at 3.04.05 PM",
    // "Screen Recording 2026-11-16 at 3.04.05 PM"), in the folder `where` says.
    QString target(const QString &where, const QString &kind, const QString &suffix, const QDateTime &when, int number = 0) const;
    QString folderFor(const QString &where) const;
    // The floating thumbnail's file, put where it is to go; the path it ends at.
    QString settleShot(const QString &where);
    void handOver(const QString &file, const QString &where, bool video) const;
    void endShot();

    bool m_open = false;
    int m_mode = Selection;
    QString m_saveTo = QStringLiteral("desktop");
    QString m_folder;
    int m_timer = 0;
    bool m_thumbnail = true;
    bool m_rememberSelection = true;
    bool m_pointer = false;
    QRect m_selection;
    QString m_request;

    bool m_selecting = false;
    bool m_windowMode = false;
    // The window clicked is taken after the bar's timer (the bar's Window mode).
    bool m_timedPick = false;
    QVariantList m_windows;

    int m_countdown = 0;
    QRect m_countdownArea;
    QTimer m_countdownTimer;
    std::function<void()> m_afterCountdown;

    bool m_recording = false;
    QRect m_recordingArea;
    QImage m_recordingStill;
    ScreenRecorder *m_recorder = nullptr;

    // The thumbnail's file: where it waits (in the cache) and where it is to go.
    QVariantMap m_shot;
    QString m_shotWhere;
    int m_shotSerial = 0;

    Clipboard *m_clipboard = nullptr;
};
