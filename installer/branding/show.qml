import QtQuick

// What is shown while WaveOS is being installed: a few lines about it, one after another,
// large, in the middle of the screen.
Item {
    id: show

    // Asked for by the installer: whether it is the one showing this, and what to do when
    // the installing starts and when it ends.
    property bool activatedInCalamares: false
    function onActivate() {
        turn.running = true;
    }
    function onLeave() {
        turn.running = false;
    }

    // [title, line under it]
    readonly property var slides: [
        ["Installing WaveOS", "This takes a few minutes. You can leave it to it."],
        ["One look, light or dark", "Windows, the menu bar and the Dock change together, and the wallpaper follows."],
        ["Search", "Press Meta and Space to find and open any app."],
        ["Your wallpaper, everywhere", "On the desktop, the lock screen and the screen saver. A video wallpaper plays."],
        ["Everything in its place", "When this is done, the computer restarts into your new account."],
    ]
    property int current: 0

    Backdrop {
        anchors.fill: parent
    }

    Column {
        id: words
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 720)
        spacing: 14

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: show.slides[show.current][0]
            color: Look.text
            font.pixelSize: 44
            font.weight: Font.Bold
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: show.slides[show.current][1]
            color: Look.textDim
            font.pixelSize: 18
        }
    }

    SequentialAnimation {
        id: turn
        loops: Animation.Infinite
        PauseAnimation { duration: Look.slideStay }
        NumberAnimation { target: words; property: "opacity"; to: 0; duration: Look.slideFade; easing.type: Easing.InCubic }
        ScriptAction { script: show.current = (show.current + 1) % show.slides.length }
        NumberAnimation { target: words; property: "opacity"; to: 1; duration: Look.slideFade; easing.type: Easing.OutCubic }
    }
}
