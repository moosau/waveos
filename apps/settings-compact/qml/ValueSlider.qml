import QtQuick
import WaveOS.Kit

// Compact settings slider with value readout. Emits moved(); the caller owns
// the value so external changes (e.g. reset) keep the control in sync.
Item {
    id: root

    property real from: 0.0
    property real to: 1.0
    property real step: 0.01
    property real value: 0.5
    property string suffix: ""
    property int decimals: 0
    property real displayScale: 1.0

    signal moved(real v)

    width: 210
    implicitWidth: width
    implicitHeight: 26

    readonly property real ratio: Math.max(0, Math.min(1, (value - from) / Math.max(0.0001, to - from)))

    Item {
        id: track
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 52
        height: 26

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 8
            radius: 4
            color: KitTokens.bgControl
            border.width: 1
            border.color: KitTokens.borderHairline

            Rectangle {
                width: Math.max(height, parent.width * root.ratio)
                height: parent.height
                radius: 4
                color: KitTokens.accentPrimary
            }
        }

        Rectangle {
            width: 18
            height: 18
            radius: 9
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(track.width - width, track.width * root.ratio - width * 0.5))
            color: "#FFFFFF"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.16)
            scale: mouse.pressed ? 1.1 : 1.0
            Behavior on scale { NumberAnimation { duration: KitTokens.motionInstant } }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor

            function paint(mx) {
                const r = Math.max(0, Math.min(1, mx / Math.max(1, track.width)));
                let v = root.from + r * (root.to - root.from);
                if (root.step > 0)
                    v = Math.round(v / root.step) * root.step;
                v = Math.max(root.from, Math.min(root.to, v));
                root.moved(v);
            }
            onPressed: (m) => paint(m.x)
            onPositionChanged: (m) => { if (pressed) paint(m.x); }
            onWheel: (wheel) => {
                const delta = (wheel.angleDelta.y > 0 ? 1 : -1) * root.step;
                root.moved(Math.max(root.from, Math.min(root.to, root.value + delta)));
            }
        }
    }

    Text {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 46
        horizontalAlignment: Text.AlignRight
        text: Number(root.value * root.displayScale).toFixed(root.decimals) + root.suffix
        font.family: KitTokens.fontSans
        font.pixelSize: KitTokens.typeSubheadline
        font.weight: Font.Medium
        color: KitTokens.textSecondary
    }
}
