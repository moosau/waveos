import QtQuick
import WaveOS.Design
import WaveOSWeather

// One of the forecast's tiles, as WaveOS's Weather draws them over the sky: a pane a
// little darker than the sky, its title in small pale capitals after a
// symbol, and what it shows under it. `ruled` draws a hairline under the title, as the
// hourly and ten-day tiles have.
Item {
    id: tile

    property string title
    property string symbol
    property bool ruled: false
    // Where what it shows starts, under the title.
    property real titleHeight: Look.tileTitleHeight
    readonly property real contentTop: titleHeight + (ruled ? 1 : 0)
    default property alias content: body.data

    Rectangle {
        anchors.fill: parent
        radius: Look.tileRadius
        color: Look.tileTint
    }

    Row {
        id: heading
        visible: tile.title !== ""
        x: Look.tilePadding + 2
        y: (tile.titleHeight - height) / 2
        spacing: 5

        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: 12
            visible: tile.symbol !== ""
            source: tile.symbol !== "" ? Look.icon(tile.symbol) : ""
            color: Look.titleInk
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: tile.title.toUpperCase()
            color: Look.titleInk
            font.pixelSize: Look.tileTitleSize
            font.weight: Font.DemiBold
        }
    }

    Rectangle {
        visible: tile.ruled
        x: Look.tilePadding
        y: tile.titleHeight
        width: parent.width - 2 * Look.tilePadding
        height: 1
        color: Look.hairline
    }

    Item {
        id: body
        x: 0
        y: tile.contentTop
        width: parent.width
        height: parent.height - y
    }
}
