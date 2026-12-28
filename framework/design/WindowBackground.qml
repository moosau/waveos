import QtQuick
import QtQuick.Effects
import WaveOS.Design

// The sidebar reveals the desktop through a matching cutout.
Item {
    id: background

    property color color: Tokens.colors.windowBackground
    // The SidebarPanel whose glass the hole is for, in the same parent as this; none for a
    // window without one.
    property SidebarPanel sidebar: null

    readonly property bool holed: sidebar !== null && sidebar.seeThrough

    Rectangle {
        anchors.fill: parent
        visible: !background.holed
        color: background.color
    }

    Rectangle {
        anchors.fill: parent
        visible: background.holed
        color: background.color

        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: hole
            // A hard cut with a smooth edge, as the window's own corners have.
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }

    Item {
        id: hole

        anchors.fill: parent
        visible: false
        layer.enabled: background.holed

        Rectangle {
            x: background.holed ? background.sidebar.glassRect.x - background.x : 0
            y: background.holed ? background.sidebar.glassRect.y - background.y : 0
            width: background.holed ? background.sidebar.glassRect.width : 0
            height: background.holed ? background.sidebar.glassRect.height : 0
            topLeftRadius: background.holed ? background.sidebar.glassRadius : 0
            bottomLeftRadius: topLeftRadius
            color: "white"
        }
    }
}
