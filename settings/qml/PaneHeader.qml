import QtQuick
import WaveOS.Design
import WaveOSSettings

// What a pane is for, as the first row of the box at its top, as WaveOS opens Wi-Fi,
// Bluetooth, Accessibility and Notifications: the pane's icon tile, its name in 13-point
// regular, a
// line or two about it under the name, and at the end what turns the whole thing on or off
// (a switch, the kit's Small one; its children). Put it in a Group; rows after it in the
// same box are parted from it by the form's hairline.
Item {
    id: header

    property string title
    property string description
    property url iconSource
    property string iconColorName: "accentsBlue"
    default property alias content: trailing.data

    readonly property var form: Tokens.formLooks
    // The box's own inset, which the column of rows already has.
    readonly property real boxInset: form.groupPadding[3]

    width: parent ? parent.width : 0
    height: Math.max(Look.headerHeight, words.y + words.implicitHeight + Look.headerTextBottom)

    AccessoryIcon {
        id: tile
        x: Look.headerIconInset - header.boxInset
        y: Look.headerIconTop
        size: AccessoryIcon.Large
        source: header.iconSource
        colorName: header.iconColorName
    }

    Column {
        id: words
        x: tile.x + tile.width + Look.headerTextGap
        y: Look.headerTextTop
        width: trailing.x - x - header.form.rowSpacing
        spacing: header.form.titleSpacing

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: header.title
            color: Tokens.colors.labelsPrimary
            font: Tokens.bodyRegular
        }
        Text {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: header.description
            color: Tokens.colors[header.form.subtitle[0]]
            font.pixelSize: header.form.subtitleFont.size
            font.weight: Tokens.bodyRegular.weight
            lineHeight: header.form.subtitleFont.lineHeight
            lineHeightMode: Text.FixedHeight
        }
    }

    Row {
        id: trailing
        anchors.right: parent.right
        y: Look.headerSwitchTop
        spacing: header.form.trailingSpacing
    }

    // The hairline under it, when rows follow in the box.
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: header.form.dividerWidth
        visible: !header.Positioner.isLastItem
        color: Tokens.colors[header.form.divider[0]]
        opacity: header.form.divider[1]
    }
}
