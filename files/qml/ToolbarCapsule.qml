import QtQuick
import WaveOS.Design
import WaveOSFiles

// Toolbar buttons of Files's that belong together on one capsule (Back and Forward; Share,
// Tags and the action menu): the design system's ToolbarGroup, its padding and spacing, on
// Files's capsule, which goes flat in a window not in use.
Item {
    id: group

    default property alias content: row.data

    readonly property var look: Tokens.windowLooks.buttonGroups[Look.toolbarSize >= Design.Large ? "xl" : "medium"]

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    CapsuleGlass {
        anchors.fill: parent
    }

    Row {
        id: row

        // Tells the buttons in it that they are a group's.
        readonly property bool groupsToolbarButtons: true

        topPadding: group.look.padding[0]
        rightPadding: group.look.padding[1]
        bottomPadding: group.look.padding[2]
        leftPadding: group.look.padding[3]
        spacing: group.look.spacing
    }
}
