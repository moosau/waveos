import QtQuick
import WaveOS.Design
import WaveOSSettings

// The table of sound devices in Sound's Output & Input box, as WaveOS draws it: across the
// whole box under the Output/Input switch, a band of column headings (Name, Type) between
// hairlines, then a row for each device, every other row a shade darker, the one in use
// grey. Pressing a row makes that device the one in use. It reaches the box's own edges,
// past the inset the box gives its rows, and its last row is rounded with the box.
Item {
    id: table

    // [{id, description, type}], and the name of the one in use.
    required property var devices
    required property string current
    // Said in place of the rows when there are none.
    property string empty: ""
    signal chosen(int id)

    readonly property var form: Tokens.formLooks
    readonly property var rowFont: form.titleFont

    x: -form.groupPadding[3]
    width: parent ? parent.width + form.groupPadding[1] + form.groupPadding[3] : 0
    height: heading.height + Math.max(1, devices.length) * Look.deviceRowHeight

    // The headings, on a band between two hairlines.
    Rectangle {
        id: heading
        width: parent.width
        height: Look.deviceHeaderHeight
        color: Tokens.colors[table.form.groupFill[0]]

        Rectangle {
            width: parent.width
            height: table.form.dividerWidth
            color: Tokens.colors[table.form.divider[0]]
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: table.form.dividerWidth
            color: Tokens.colors[table.form.divider[0]]
        }
        Text {
            x: Look.deviceHeaderInset
            anchors.verticalCenter: parent.verticalCenter
            text: "Name"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: table.form.subtitleFont.size
            font.weight: Tokens.bodyRegular.weight
        }
        Text {
            x: Look.deviceTypeColumn
            anchors.verticalCenter: parent.verticalCenter
            text: "Type"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: table.form.subtitleFont.size
            font.weight: Tokens.bodyRegular.weight
        }
    }

    Text {
        visible: table.devices.length === 0
        x: Look.deviceRowInset
        y: heading.height
        height: Look.deviceRowHeight
        verticalAlignment: Text.AlignVCenter
        text: table.empty
        color: Tokens.colors.labelsSecondary
        font.pixelSize: table.rowFont.size
        font.weight: Tokens.bodyRegular.weight
    }

    Column {
        y: heading.height
        width: parent.width

        Repeater {
            model: table.devices

            Item {
                id: row
                required property var modelData
                required property int index

                readonly property bool chosen: modelData.name === table.current
                readonly property bool last: index === table.devices.length - 1
                // The one in use in the kit's grey for a selection, every other row in the
                // box's own shade laid over again, as WaveOS's table alternates.
                readonly property color fill: chosen
                    ? Qt.rgba(Tokens.colors[Tokens.listLooks.selectedInactive.fill[0]].r,
                              Tokens.colors[Tokens.listLooks.selectedInactive.fill[0]].g,
                              Tokens.colors[Tokens.listLooks.selectedInactive.fill[0]].b,
                              Tokens.listLooks.selectedInactive.fill[1])
                    : index % 2 === 1 ? Tokens.colors[table.form.groupFill[0]] : "transparent"

                width: parent.width
                height: Look.deviceRowHeight

                // The last row's lower corners are the box's: a rounded fill reaching up
                // past the row, cut at its top.
                Item {
                    anchors.fill: parent
                    clip: true

                    Rectangle {
                        y: row.last ? -radius : 0
                        width: parent.width
                        height: parent.height - y
                        color: row.fill
                        radius: row.last ? table.form.groupRadius : 0
                    }
                }

                Text {
                    x: Look.deviceRowInset
                    width: Look.deviceTypeColumn - x
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.description
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: table.rowFont.size
                    font.weight: Tokens.bodyRegular.weight
                }
                Text {
                    x: Look.deviceTypeColumn + Look.deviceRowInset - Look.deviceHeaderInset
                    width: parent.width - x - Look.deviceRowInset
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.type
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: table.rowFont.size
                    font.weight: Tokens.bodyRegular.weight
                }

                TapHandler {
                    onTapped: table.chosen(row.modelData.id)
                }
            }
        }
    }
}
