import QtQuick

// Liquid Glass capsule slider (Control Center & Settings style).
Item {
    id: root

    property real from: 0.0
    property real to: 1.0
    property real value: 0.5
    property string label: ""
    property string valueSuffix: ""

    readonly property real ratio: Math.max(0, Math.min(1, (value - from) / Math.max(0.0001, to - from)))

    implicitWidth: 220
    implicitHeight: label.length > 0 ? 44 : 24

    Column {
        anchors.fill: parent
        spacing: KitTokens.space1

        Row {
            visible: root.label.length > 0
            width: parent.width

            Text {
                text: root.label
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeSubheadline
                font.weight: Font.Medium
                color: KitTokens.textSecondary
                width: parent.width - valText.implicitWidth
            }

            Text {
                id: valText
                text: root.value.toFixed(2) + root.valueSuffix
                font.family: KitTokens.fontMono
                font.pixelSize: KitTokens.typeCaption
                color: KitTokens.textTertiary
            }
        }

        Item {
            id: track
            width: parent.width
            height: 22

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 8
                radius: KitTokens.radiusPill
                color: KitTokens.bgControl
                border.width: 1
                border.color: KitTokens.borderHairline

                Rectangle {
                    width: Math.max(height, parent.width * root.ratio)
                    height: parent.height
                    radius: KitTokens.radiusPill
                    color: KitTokens.accentPrimary
                }
            }

            Rectangle {
                id: handle
                width: 18; height: 18; radius: 9
                anchors.verticalCenter: parent.verticalCenter
                x: Math.max(0, Math.min(track.width - width, track.width * root.ratio - width * 0.5))
                color: "#FFFFFF"
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, 0.14)
                scale: dragArea.pressed ? 1.12 : 1.0

                Behavior on scale { NumberAnimation { duration: KitTokens.motionInstant } }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function updateFromX(mx) {
                    const r = Math.max(0, Math.min(1, mx / Math.max(1, track.width)));
                    root.value = root.from + r * (root.to - root.from);
                }
                onPressed: (mouse) => updateFromX(mouse.x)
                onPositionChanged: (mouse) => { if (pressed) updateFromX(mouse.x); }
            }
        }
    }
}
