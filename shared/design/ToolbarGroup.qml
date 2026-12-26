import QtQuick
import WaveOS.Design

// Toolbar buttons that belong together on one capsule of Small Liquid Wave: the kit's
// Window / Button Group. Put ToolbarButtons in it; they leave the glass to the group and
// show the chosen one (checked) with a grey pill. A `divided` group has a hairline between
// each two of its buttons, as WaveOS draws Back and Forward.
Item {
    id: group

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool divided: false
    default property alias content: row.data

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors

    readonly property var look: Tokens.windowLooks.buttonGroups[controlSize >= Design.Large ? "xl" : "medium"]

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    LiquidWave {
        anchors.fill: parent
        size: LiquidWave.Small
        dark: group.dark
    }

    // The hairlines, half way between each two buttons and centred on the capsule.
    Repeater {
        model: group.divided ? Math.max(0, row.children.length - 1) : 0

        Rectangle {
            required property int index
            readonly property Item before: row.children[index]
            readonly property Item after: row.children[index + 1]

            x: Math.round((before.x + before.width + after.x) / 2 - width / 2)
            y: Math.round((group.height - height) / 2)
            width: group.look.dividerWidth
            height: group.look.dividerHeight
            color: {
                const c = group.colors[group.look.divider[0]];
                return Qt.rgba(c.r, c.g, c.b, c.a * group.look.divider[1]);
            }
        }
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
