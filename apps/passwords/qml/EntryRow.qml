import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPasswords

// One entry of the list: its letter tile, its name in bold and its user name under it
// (a network's security), on the accent when it is the one chosen.
T.ItemDelegate {
    id: row

    property var entry
    property bool wifi: false
    property bool chosen: false

    readonly property string title: wifi ? entry.ssid : entry.title
    readonly property string detail: wifi ? entry.security : entry.user !== "" ? entry.user : entry.website

    implicitHeight: Look.rowHeight
    focusPolicy: Qt.NoFocus

    background: Item {
        SquircleRect {
            x: Look.rowInset
            width: parent.width - 2 * Look.rowInset
            height: parent.height
            radius: Look.rowRadius
            visible: row.chosen
            color: Look.rowChosen
            opacity: row.Window.active ? 1 : 0.6
        }
    }

    contentItem: Item {
        Monogram {
            x: Look.rowInset + Look.rowIconInset
            anchors.verticalCenter: parent.verticalCenter
            size: Look.rowIcon
            radius: 7
            title: row.title
            wifi: row.wifi
        }
        Column {
            x: Look.rowInset + Look.rowTextX
            width: parent.width - x - Look.rowInset - 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: row.title
                color: row.chosen ? "white" : Tokens.colors.labelsPrimary
                font.pixelSize: WindowMetrics.body
                font.weight: Font.Bold
            }
            Text {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                text: row.detail
                color: row.chosen ? Qt.rgba(1, 1, 1, 0.85) : Tokens.colors.labelsSecondary
                font.pixelSize: Tokens.calloutRegular.pixelSize
            }
        }
    }
}
