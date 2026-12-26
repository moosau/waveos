import QtQuick
import WaveOS.Design

// A row of a settings form: the kit's form Row, its label at the start (LeadingAccessory:
// title, subtitle, icon tile) and its control at the end, a hairline under it unless it
// is the last of its FormSection. At least the kit's row height; a row whose content is
// taller (a list of radio buttons under the title) keeps the kit's room above and below.
// Beside a control taller than a line (pictures to choose from, a slider with its ends
// named) the label is at the control's top, as WaveOS's Settings sets it
// (Appearance, Sound), not in the row's middle.
//
//     FormRow {
//         title: "Show in menu bar"
//         iconSource: "..."; iconColorName: "accentsBlue"
//         Switch { checked: true }
//     }
Item {
    id: row

    property alias title: leading.title
    property alias subtitle: leading.subtitle
    property alias iconSource: leading.iconSource
    property alias iconColorName: leading.iconColorName
    property alias iconSize: leading.iconSize
    property alias appIcon: leading.appIcon
    // A checkbox before the icon, as the kit's Checkbox + Icon rows have (Menu Bar's items):
    // whether there is one, whether it is ticked, and toggled() when it is clicked.
    property alias checkable: leading.checkable
    property alias checked: leading.checked
    signal toggled(bool checked)
    // A subtitle too long for the row wraps onto more lines, or, off, ends in an ellipsis.
    property alias subtitleWraps: leading.subtitleWraps
    property bool dark: Tokens.dark
    // The control at the end.
    default property alias content: trailing.data
    // Content under the title, the row's width (a set of radio buttons): it makes the
    // row taller.
    property alias below: belowColumn.data

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.formLooks
    readonly property bool tall: belowColumn.children.length > 0
    readonly property var rowPadding: tall ? look.tallRowPadding : look.rowPadding
    // A control taller than one line of controls: past 30, as a pop-up button or a push
    // button in a settings row is up to 28 and stays in the middle, while a slider with its
    // ends named is about 38.
    readonly property bool tallControl: trailing.height > 30
    // How tall the title and subtitle are: more than a line when a long one wraps.
    readonly property real leadingHeight: leading.textHeight

    width: parent ? parent.width : implicitWidth
    implicitWidth: leading.implicitWidth + look.rowSpacing + trailing.implicitWidth
    implicitHeight: Math.max(look.rowHeight,
                             rowPadding[0] + Math.max(leftSide.implicitHeight, trailing.implicitHeight) + rowPadding[2])

    Column {
        id: leftSide

        y: row.tall ? row.rowPadding[0] : row.tallControl ? trailing.y : (row.height - implicitHeight) / 2
        width: row.width - trailing.width - row.look.rowSpacing
        spacing: row.look.titleSpacing

        LeadingAccessory {
            id: leading

            dark: row.dark
            availableWidth: leftSide.width
            onToggled: checked => row.toggled(checked)
        }
        Column {
            id: belowColumn

            spacing: row.look.titleSpacing
        }
    }

    Row {
        id: trailing

        anchors.right: parent.right
        y: row.tall ? row.rowPadding[0] : (row.height - height) / 2
        spacing: row.look.trailingSpacing
    }

    // The hairline under the row, unless it is the section's last.
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: row.look.dividerWidth
        visible: !row.Positioner.isLastItem
        color: row.colors[row.look.divider[0]]
        opacity: row.look.divider[1]
    }
}
