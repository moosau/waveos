pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSClock

// A clock's face, as World Clock draws a city's: a disc, white by day and black by night,
// with the hours' numbers round its edge, the hour and minute hands in black (white by
// night) and an orange second hand over a disc of their colour with an orange middle.
Item {
    id: face

    property real hour: 0
    property real minute: 0
    property real second: 0
    property bool daytime: true

    readonly property color ink: daytime ? "black" : "white"
    readonly property real r: width / 2

    implicitWidth: Look.faceSize
    implicitHeight: Look.faceSize

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: face.daytime ? "white" : "black"
    }

    Repeater {
        model: 12

        Text {
            required property int index
            readonly property real angle: (index + 1) * Math.PI / 6
            x: face.r + Math.sin(angle) * face.r * Look.numbersAcross - width / 2
            y: face.r - Math.cos(angle) * face.r * Look.numbersDown - height / 2
            text: index + 1
            color: face.ink
            font.pixelSize: Math.round(face.width * 0.115)
            font.weight: Font.Medium
        }
    }

    // A hand: a bar from the middle (or `tail` behind it) out to `length`, turned to `angle`.
    component Hand: Rectangle {
        id: hand
        property real angle: 0
        property real length: 0.5
        property real tail: 0
        x: face.r - width / 2
        y: face.r - length * face.r
        height: (length + tail) * face.r
        radius: width / 2
        antialiasing: true
        transform: Rotation {
            origin.x: hand.width / 2
            origin.y: hand.length * face.r
            angle: hand.angle
        }
    }

    Hand {
        width: Math.max(2, face.width * 0.02)
        length: Look.hourHand
        color: face.ink
        angle: (face.hour % 12 + face.minute / 60) * 30
    }
    Hand {
        width: Math.max(2, face.width * 0.02)
        length: Look.minuteHand
        color: face.ink
        angle: (face.minute + face.second / 60) * 6
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.max(4, face.width * 0.05)
        height: width
        radius: width / 2
        color: face.ink
    }
    Hand {
        width: Math.max(1, face.width * 0.008)
        length: Look.secondHandLength
        tail: Look.secondHandTail
        color: Look.secondHand
        angle: face.second * 6
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.max(2, face.width * 0.024)
        height: width
        radius: width / 2
        color: Look.secondHand
    }
}
