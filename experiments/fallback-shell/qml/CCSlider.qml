import QtQuick
import WaveOS.Kit

// Control Center capsule slider with inline leading glyph, accent fill and a
// draggable knob. Reports values through moved() so the backend can apply them.
Item {
    id: root

    property string icon: "sun"
    property real value: 0.5
    property real from: 0.0
    property real to: 1.0

    signal moved(real v)

    implicitWidth: 296
    implicitHeight: 46

    readonly property real ratio: Math.max(0, Math.min(1, (value - from) / Math.max(0.0001, to - from)))

    Rectangle {
        anchors.fill: parent
        radius: 15
        color: KitTokens.bgControl
        border.width: 1
        border.color: KitTokens.borderHairline
    }

    Icon {
        id: glyph
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        name: root.icon
        size: 16
        color: KitTokens.textPrimary
    }

    Item {
        id: track
        anchors.left: glyph.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        Rectangle {
            id: base
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 28
            radius: 14
            color: KitTokens.dark ? Qt.rgba(0, 0, 0, 0.24) : Qt.rgba(0, 0, 0, 0.08)
            border.width: 1
            border.color: KitTokens.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
            clip: true

            Rectangle {
                width: Math.max(28, base.width * root.ratio)
                height: parent.height
                radius: 14
                color: KitTokens.accentPrimary
                opacity: root.dragging ? 1.0 : 0.94
            }
        }

        Rectangle {
            id: knob
            width: 22
            height: 22
            radius: 11
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(3, Math.min(track.width - width - 3,
                                   3 + (track.width - 6 - width) * root.ratio))
            color: "#FFFFFF"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.16)
            scale: dragArea.pressed ? 1.1 : 1.0
            Behavior on scale { NumberAnimation { duration: KitTokens.motionInstant } }
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            cursorShape: Qt.PointingHandCursor

            function updateFromX(mx) {
                const rr = Math.max(0, Math.min(1, (mx - 3) / Math.max(1, track.width - 6)));
                root.moved(root.from + rr * (root.to - root.from));
            }
            onPressed: (mouse) => updateFromX(mouse.x)
            onPositionChanged: (mouse) => { if (pressed) updateFromX(mouse.x); }
            onWheel: (wheel) => {
                const delta = (wheel.angleDelta.y > 0 ? 1 : -1) * 0.05 * (root.to - root.from);
                root.moved(Math.max(root.from, Math.min(root.to, root.value + delta)));
            }
        }
    }

    property bool dragging: dragArea.pressed
}
