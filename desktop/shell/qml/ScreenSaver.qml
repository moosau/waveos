import QtQuick
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The screen saver: after the minutes set in Settings without input, the wallpaper over
// everything, with the time. A video wallpaper plays, in a loop; a picture drifts slowly.
// The first touch of the keyboard or pointer takes it away.
Window {
    id: saver

    readonly property var wallpaper: wallpapers.current
    readonly property string video: wallpapers.video(wallpaper)
    readonly property string picture: wallpapers.picture(wallpaper, Look.dark)

    // Not under the lock screen, which plays the same video: two at once, one of them unseen,
    // was more than a computer had to spare.
    visible: idle.away && !idle.locked
    color: "black"
    title: "Screen Saver"

    LayerShell.Window.scope: "waveos-screen-saver"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    // Over the menu bar and the dock too, not beside them.
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    Idle {
        id: idle
        minutes: wallpapers.screenSaverMinutes
    }
    Connections {
        target: ShellState
        function onScreenSaverWanted() {
            idle.start();
        }
    }

    Image {
        id: still
        anchors.fill: parent
        source: saver.visible && saver.picture.length > 0 ? encodeURI("file://" + saver.picture) : ""
        // At the screen's own pixels, with room for how far it grows.
        sourceSize: Qt.size(saver.width * Screen.devicePixelRatio * Look.saverDrift, saver.height * Screen.devicePixelRatio * Look.saverDrift)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true

        // A slow, quiet drift out and back while the saver is up; it stays still under
        // Reduce Motion.
        SequentialAnimation on scale {
            running: saver.visible && saver.video.length === 0 && !D.Motion.reduced
            onStopped: still.scale = 1
            loops: Animation.Infinite
            NumberAnimation { from: 1; to: Look.saverDrift; duration: Look.saverDriftTime; easing.type: D.Motion.inOutSine }
            NumberAnimation { from: Look.saverDrift; to: 1; duration: Look.saverDriftTime; easing.type: D.Motion.inOutSine }
        }
    }

    // Over the still, which is its first frame.
    Film {
        anchors.fill: parent
        path: saver.visible ? saver.video : ""
        onStruggled: wallpaperKeeper.struggled()
    }

    Text {
        id: clock
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: parent.height * Look.saverClockTop
        }
        color: Look.saverClock
        font.pixelSize: Look.saverClockSize
        font.weight: Font.Bold
        style: Text.Raised
        styleColor: Look.saverClockShadow

        function tell() {
            text = Look.clockTime(new Date());
        }
        Component.onCompleted: tell()
    }
    Timer {
        interval: 1000
        running: saver.visible
        repeat: true
        onTriggered: clock.tell()
    }
}
