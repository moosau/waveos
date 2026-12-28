import QtQuick
import WaveOS.Kit

// Compact Menu Bar icon button with hover/active pill highlight.
Item {
    id: root

    property string icon: ""
    property real iconSize: 15
    property bool active: false
    property bool showDot: false
    property color ink: KitTokens.textPrimary
    property color hoverColor: KitTokens.bgControlHover
    property color activeColor: KitTokens.accentSoft
    property color activeInk: KitTokens.accentPrimary

    signal clicked()

    implicitWidth: 26
    implicitHeight: 22

    Rectangle {
        anchors.fill: parent
        radius: 6
        color: root.active
            ? root.activeColor
            : (hover.hovered ? root.hoverColor : "transparent")
        Behavior on color { ColorAnimation { duration: KitTokens.motionInstant } }
    }

    Icon {
        anchors.centerIn: parent
        name: root.icon
        size: root.iconSize
        color: root.active ? root.activeInk : root.ink
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        onTapped: root.clicked()
    }
}
