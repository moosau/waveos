import QtQuick
import WaveOS.Design

// A utility panel: the kit's Utility Panel, a small floating window (an inspector, a
// palette) with the smaller traffic lights and its title centred in a short title bar, a
// line under it, and its content below. Dragging the title bar moves the window.
Item {
    id: panel

    property alias title: titleText.text
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    default property alias content: body.data

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.windowLooks.utilityPanel

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    implicitWidth: 2 * look.radius
    implicitHeight: look.titleBarHeight + body.childrenRect.height

    KitShadow {
        anchors.fill: parent
        shadows: panel.look.shadow
        radius: panel.look.radius
    }
    SquircleRect {
        anchors.fill: parent
        radius: panel.look.radius
        color: panel.colors[panel.look.fill]
        border.width: 1
        border.color: panel.colors.borderHairline
    }

    Item {
        id: titleBar

        width: parent.width
        height: panel.look.titleBarHeight

        WindowMover {
            anchors.fill: parent
        }
        WindowControls {
            x: panel.look.controlsInset
            anchors.verticalCenter: parent.verticalCenter
            style: WindowControls.Utility
            dark: panel.dark
            windowActive: panel.windowActive
        }
        Text {
            id: titleText

            anchors.centerIn: parent
            color: panel.tint(panel.look.title)
            font.pixelSize: panel.look.titleFont.size
            font.weight: panel.look.titleFont.weight
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: panel.tint(panel.look.divider)
        }
    }

    Item {
        id: body

        y: panel.look.titleBarHeight
        width: parent.width
        height: parent.height - y
    }
}
