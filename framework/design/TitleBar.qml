import QtQuick
import WaveOS.Design

// A window's title bar for a QML window without the window manager's own: the kit's
// Standard Window / Title Bar, the traffic lights and then the window's title, and after
// it whatever else is put in it (toolbar buttons). Dragging it moves the window; a double
// click zooms it, as WaveOS's do.
//
//     Window {
//         flags: Qt.Window | Qt.FramelessWindowHint
//         TitleBar { width: parent.width; title: "Notes" }
//     }
Item {
    id: bar

    property alias title: windowTitle.text
    property alias subtitle: windowTitle.subtitle
    property alias symbolSource: windowTitle.symbolSource
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool showsControls: true
    // What follows the title: toolbar buttons and their groups.
    default property alias content: tools.data

    readonly property var look: Tokens.windowLooks.titleBar

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    WindowMover {
        anchors.fill: parent
    }

    Row {
        id: row

        topPadding: bar.look.padding[0]
        rightPadding: bar.look.padding[1]
        bottomPadding: bar.look.padding[2]
        leftPadding: bar.look.padding[3]
        spacing: bar.look.spacing

        WindowControls {
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.showsControls
            dark: bar.dark
            windowActive: bar.windowActive
        }
        WindowTitle {
            id: windowTitle

            anchors.verticalCenter: parent.verticalCenter
            dark: bar.dark
        }
        Row {
            id: tools

            anchors.verticalCenter: parent.verticalCenter
            spacing: Tokens.windowLooks.toolbar.spacing
        }
    }
}
