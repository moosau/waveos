import QtQuick
import WaveOS.Design
import WaveOSTextEdit

// A panel of TextEdit's (Spelling and Grammar, Fonts, Colours): a small window of its own
// that stays over the document it was opened from, drawn as the kit's Utility Panel, with
// the smaller traffic lights and its title centred in a short title bar and a line under
// it. The window manager draws its shadow, as the document window's.
Window {
    id: panelWindow

    property string panelTitle
    default property alias content: body.data
    readonly property var look: Tokens.windowLooks.utilityPanel
    readonly property Palette colors: Tokens.colors
    readonly property real bodyHeight: height - look.titleBarHeight

    function tint(pair) {
        const c = colors[pair[0]];
        return Qt.rgba(c.r, c.g, c.b, c.a * pair[1]);
    }

    title: panelTitle
    flags: Qt.Tool | Qt.FramelessWindowHint
    color: "transparent"

    WindowShadow {
        window: panelWindow
        radius: panelWindow.look.radius
        blur: panelWindow.look.shadow[0].blur
        offset: panelWindow.look.shadow[0].y
        strength: 0.3
        edge: Tokens.dark ? 0.8 : 0.2
    }

    SquircleRect {
        anchors.fill: parent
        radius: panelWindow.look.radius
        color: panelWindow.colors[panelWindow.look.fill]
        border.width: Tokens.dark ? 1 : 0
        border.color: Tokens.colors.windowRim
    }

    Item {
        width: parent.width
        height: panelWindow.look.titleBarHeight

        WindowMover {
            anchors.fill: parent
        }
        WindowControls {
            x: panelWindow.look.controlsInset
            anchors.verticalCenter: parent.verticalCenter
            style: WindowControls.Utility
            minimizable: false
            zoomable: false
        }
        Text {
            anchors.centerIn: parent
            text: panelWindow.panelTitle
            color: panelWindow.tint(panelWindow.look.title)
            font.pixelSize: panelWindow.look.titleFont.size
            font.weight: panelWindow.look.titleFont.weight
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: panelWindow.tint(panelWindow.look.divider)
        }
    }

    Item {
        id: body

        y: panelWindow.look.titleBarHeight
        width: parent.width
        height: panelWindow.bodyHeight
    }
}
