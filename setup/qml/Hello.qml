import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSSetup

// The greeting that opens Setup: over the whole screen, before any panel,
// "hello" is written out in one joined-up stroke, as if by hand, in about two seconds;
// it stays a while, fades, and is written again. Under it the welcome, by the account's
// name, and the button that starts. The word is WaveOS's own, drawn here as a single path
// of curves; the pen follows it from its start with ShapePath's trim.
Item {
    id: hello

    // Showing: it writes itself out each time it is shown.
    property bool running: true
    signal started

    // The word, in a box of 550 by 215, its baseline at 200: a lead-in stroke rising into
    // the h's loop, down its stem and over its arch; the e's small loop; the two l's tall
    // loops; the o, closed at its top, and a stroke out to the right.
    readonly property string word: "M 20 175 C 60 165 110 110 125 60 C 135 30 125 8 108 10 C 90 12 85 45 88 90 "
        + "C 90 130 88 170 86 200 C 95 150 118 110 145 112 C 170 114 168 150 166 175 C 165 195 175 203 192 198 "
        + "C 220 190 254 170 256 143 C 258 118 230 110 217 128 C 202 150 207 186 230 197 C 252 207 272 195 288 180 "
        + "C 312 150 337 80 337 45 C 337 15 317 8 307 30 C 297 55 297 140 302 175 C 306 198 322 204 338 195 "
        + "C 362 175 392 90 392 50 C 392 18 370 12 362 35 C 352 60 354 145 360 178 C 364 200 382 204 400 196 "
        + "C 414 188 420 140 438 118 C 450 104 470 106 478 122 C 490 145 482 192 455 198 C 432 203 420 185 424 160 "
        + "C 427 138 438 120 452 114 C 470 108 500 118 530 108"
    readonly property size box: Qt.size(550, 215)

    // The wallpaper a little darker, so that white is read on any of them.
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: Look.helloDim
    }

    Column {
        anchors.centerIn: parent
        spacing: 0

        Shape {
            id: pen
            anchors.horizontalCenter: parent.horizontalCenter
            width: hello.box.width * Look.helloScale
            height: hello.box.height * Look.helloScale
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                id: stroke
                strokeColor: "white"
                strokeWidth: Look.helloPen
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                scale: Qt.size(Look.helloScale, Look.helloScale)
                trim.end: 0

                PathSvg {
                    path: hello.word
                }
            }
        }
        Item {
            width: 1
            height: Look.helloGap
        }
        Text {
            id: welcome
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: 0
            // By name, unless the account is the disc's own, which is named WaveOS.
            text: setup.firstName.length > 0 && setup.firstName !== "WaveOS" ? "Welcome to WaveOS, " + setup.firstName + "." : "Welcome to WaveOS."
            color: "white"
            font: Tokens.title2Regular
        }
        Item {
            width: 1
            height: Look.helloButtonGap
        }
        PushButton {
            id: start
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: 0
            width: Math.max(Look.continueMinWidth, implicitWidth)
            style: PushButton.Preferred
            controlSize: Design.XL
            text: "Get Started"
            focusPolicy: Qt.NoFocus
            windowActive: true
            onClicked: hello.started()
        }
    }

    // Written, then the welcome and the button, then a while, then faded and written
    // again; the welcome and the button stay once they are there.
    SequentialAnimation {
        running: hello.running
        loops: Animation.Infinite

        PropertyAction { target: pen; property: "opacity"; value: 1 }
        PropertyAction { target: stroke.trim; property: "end"; value: 0 }
        NumberAnimation {
            target: stroke.trim
            property: "end"
            from: 0
            to: 1
            duration: Look.helloWrite
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Look.helloCurve
        }
        ParallelAnimation {
            NumberAnimation { target: welcome; property: "opacity"; to: 1; duration: Look.helloFade; easing.type: Easing.OutCubic }
            NumberAnimation { target: start; property: "opacity"; to: 1; duration: Look.helloFade; easing.type: Easing.OutCubic }
        }
        PauseAnimation { duration: Look.helloStay }
        NumberAnimation { target: pen; property: "opacity"; to: 0; duration: Look.helloFade; easing.type: Easing.InCubic }
    }
}
