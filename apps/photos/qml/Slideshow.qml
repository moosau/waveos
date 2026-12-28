pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import WaveOS.Design
import WaveOSPhotos

// Play Slideshow: the photos chosen (or the collection's), full screen on black, each for
// three seconds, dissolving into the next and drifting slowly larger, as Photos' Ken Burns
// theme. The arrow keys go back and on, Space pauses, Escape or a click ends it.
Window {
    id: show

    // [{source, aspect}]
    property var slides: []
    property int index: 0
    property bool paused: false

    signal ended()

    flags: Qt.Window | Qt.FramelessWindowHint
    color: "black"
    title: "Slideshow"

    function start(list, from) {
        slides = list;
        index = Math.max(0, Math.min(from || 0, list.length - 1));
        paused = false;
        a.load(index);
        a.opacity = 1;
        b.opacity = 0;
        front = a;
        showFullScreen();
        requestActivate();
        keys.forceActiveFocus();
    }
    function stop() {
        close();
        slides = [];
        ended();
    }
    function go(delta) {
        if (slides.length === 0)
            return;
        index = (index + delta + slides.length) % slides.length;
        const back = front === a ? b : a;
        back.load(index);
        back.opacity = 1;
        front.opacity = 0;
        front = back;
        timer.restart();
    }

    property Item front: a

    component Slide: Image {
        id: slide
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        autoTransform: true
        sourceSize: Qt.size(show.width * Screen.devicePixelRatio, show.height * Screen.devicePixelRatio)
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: Motion.crossfade; easing.type: Motion.inOutQuad } }
        function load(i) {
            source = show.slides[i] ? show.slides[i].source : "";
            if (!Motion.reduced) drift.restart();
            else scale = 1;
        }
        NumberAnimation on scale {
            id: drift
            from: 1
            to: 1.06
            duration: Motion.slideDrift
            running: false
        }
    }
    Slide { id: a }
    Slide { id: b }

    Timer {
        id: timer
        interval: 3000
        repeat: true
        running: show.visible && !show.paused && show.slides.length > 1
        onTriggered: show.go(1)
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape)
                show.stop();
            else if (event.key === Qt.Key_Right)
                show.go(1);
            else if (event.key === Qt.Key_Left)
                show.go(-1);
            else if (event.key === Qt.Key_Space)
                show.paused = !show.paused;
            else
                return;
            event.accepted = true;
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: hide.running ? Qt.ArrowCursor : Qt.BlankCursor
        onPositionChanged: hide.restart()
        onClicked: show.stop()
        Timer {
            id: hide
            interval: 1500
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 30
        visible: show.paused
        text: "Paused"
        color: Qt.rgba(1, 1, 1, 0.7)
        font.pixelSize: Tokens.title3Regular.pixelSize
    }
}
