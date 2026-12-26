import QtQuick
import WaveOS.Design

// A window's toolbar: the bar along the top of a window's content, as the kit's example
// windows have it, its buttons on Liquid Wave (ToolbarButton, ToolbarGroup) at its
// start, then the window's title (WindowTitle), and buttons at its end. The room between
// moves the window. Put the traffic lights in it, or in the sidebar beside it.
//
//     Toolbar {
//         width: parent.width
//         title: "Folder 2"
//         ToolbarGroup { ToolbarButton { icon.source: ... } ToolbarButton { ... } }
//         trailing: [ ToolbarButton { icon.source: ... } ]
//     }
Item {
    id: bar

    property alias title: windowTitle.text
    property alias subtitle: windowTitle.subtitle
    property alias symbolSource: windowTitle.symbolSource
    property bool dark: Tokens.dark
    // What comes before the title, and what goes at the end.
    default property alias content: leading.data
    property alias trailing: trailingRow.data

    readonly property var look: Tokens.windowLooks.toolbar

    implicitWidth: look.padding[3] + leading.implicitWidth + look.spacing + windowTitle.implicitWidth
                   + look.spacing + trailingRow.implicitWidth + look.padding[1]
    implicitHeight: look.height

    WindowMover {
        anchors.fill: parent
    }

    Row {
        x: bar.look.padding[3]
        anchors.verticalCenter: parent.verticalCenter
        spacing: bar.look.spacing

        Row {
            id: leading

            anchors.verticalCenter: parent.verticalCenter
            spacing: bar.look.spacing
        }
        WindowTitle {
            id: windowTitle

            anchors.verticalCenter: parent.verticalCenter
            dark: bar.dark
            visible: text !== ""
        }
    }

    Row {
        id: trailingRow

        anchors.right: parent.right
        anchors.rightMargin: bar.look.padding[1]
        anchors.verticalCenter: parent.verticalCenter
        spacing: bar.look.spacing
    }
}
