import QtQuick
import QtQuick.Shapes
import WaveOS.Design
import WaveOSClock

// A running (or paused) timer: a ring that empties as the time runs out, orange, the time
// left in the middle in large digits, its label above it and the time it will end at
// under it (a bell and "8:45 PM"); Cancel and Pause (Resume) under the ring.
Item {
    id: card

    property var timer: ({})
    property real now: Date.now()

    readonly property bool running: timer.running === true
    readonly property real remaining: running ? Math.max(0, timer.endsAt - now) : (timer.remaining || 0)
    readonly property real total: Math.max(1, (timer.duration || 1) * 1000)

    width: 240
    height: 300

    function format(ms) {
        const s = Math.ceil(ms / 1000);
        const h = Math.floor(s / 3600);
        const m = Math.floor(s / 60) % 60;
        const two = n => String(n).padStart(2, "0");
        return (h > 0 ? h + ":" + two(m) : String(m)) + ":" + two(s % 60);
    }
    function endText() {
        const end = new Date(running ? timer.endsAt : now + remaining);
        return end.toLocaleTimeString(Qt.locale(), Locale.ShortFormat).replace(" ", " ");
    }

    Rectangle {
        anchors.fill: parent
        radius: Look.cardRadius
        color: Tokens.dark ? Look.cardDark : Look.cardLight
    }

    Item {
        id: ring
        x: (parent.width - width) / 2
        y: 16
        width: 200
        height: 200

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 8
                strokeColor: Qt.rgba(0.5, 0.5, 0.5, 0.25)
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: 100; centerY: 100; radiusX: 94; radiusY: 94; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                strokeWidth: 8
                strokeColor: Look.pauseOrange
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 100; centerY: 100; radiusX: 94; radiusY: 94
                    startAngle: -90
                    sweepAngle: 360 * card.remaining / card.total
                }
            }
        }
        Column {
            anchors.centerIn: parent
            spacing: 2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 150
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: card.timer.label || ""
                visible: text !== ""
                color: Tokens.colors.labelsSecondary
                font.pixelSize: WindowMetrics.body
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: card.format(card.remaining)
                color: Tokens.colors.labelsPrimary
                font.pixelSize: card.remaining >= 3600000 ? 34 : 42
                font.weight: Font.Light
                font.features: { "tnum": 1 }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                opacity: card.running ? 1 : 0.5
                Text {
                    text: "\u{1F514}"
                    font.pixelSize: WindowMetrics.caption
                    color: Tokens.colors.labelsSecondary
                }
                Text {
                    text: card.endText()
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: WindowMetrics.body
                }
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: ring.y + ring.height + 14
        spacing: 24
        RoundButton {
            width: 56
            height: 56
            text: "Cancel"
            font.pixelSize: Tokens.calloutRegular.pixelSize
            onClicked: timers.cancel(card.timer.id)
        }
        RoundButton {
            width: 56
            height: 56
            text: card.running ? "Pause" : "Resume"
            tint: card.running ? Look.pauseOrange : Look.startGreen
            onClicked: card.running ? timers.pause(card.timer.id) : timers.resume(card.timer.id)
        }
    }
}
