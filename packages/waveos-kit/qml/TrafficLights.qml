import QtQuick

// Window control traffic lights with hover-reveal glyphs.
Item {
    id: root

    property bool windowActive: true
    property bool hoveredGroup: groupHover.hovered

    signal closeClicked()
    signal minimizeClicked()
    signal zoomClicked()

    implicitWidth: 52
    implicitHeight: 12

    HoverHandler {
        id: groupHover
    }

    Row {
        spacing: KitTokens.space2
        anchors.verticalCenter: parent.verticalCenter

        // Close
        Rectangle {
            width: 12; height: 12; radius: 6
            color: (root.windowActive || root.hoveredGroup) ? KitTokens.trafficClose : KitTokens.trafficUnfocused
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.16)

            Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }

            Text {
                anchors.centerIn: parent
                text: "×"
                font.pixelSize: 10
                font.weight: Font.Bold
                color: Qt.rgba(0.30, 0.02, 0.02, 0.85)
                opacity: root.hoveredGroup ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeClicked()
            }
        }

        // Minimize
        Rectangle {
            width: 12; height: 12; radius: 6
            color: (root.windowActive || root.hoveredGroup) ? KitTokens.trafficMinimize : KitTokens.trafficUnfocused
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.16)

            Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }

            Text {
                anchors.centerIn: parent
                text: "−"
                font.pixelSize: 10
                font.weight: Font.Bold
                color: Qt.rgba(0.38, 0.22, 0.0, 0.85)
                opacity: root.hoveredGroup ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.minimizeClicked()
            }
        }

        // Zoom
        Rectangle {
            width: 12; height: 12; radius: 6
            color: (root.windowActive || root.hoveredGroup) ? KitTokens.trafficZoom : KitTokens.trafficUnfocused
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.16)

            Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }

            Text {
                anchors.centerIn: parent
                text: "+"
                font.pixelSize: 10
                font.weight: Font.Bold
                color: Qt.rgba(0.02, 0.28, 0.05, 0.85)
                opacity: root.hoveredGroup ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.zoomClicked()
            }
        }
    }
}
