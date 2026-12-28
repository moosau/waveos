pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSWeather

// The hourly forecast, as WaveOS's: a sentence on what the weather will do, a hairline, and
// the next day hour by hour, "Now" first, each hour's picture (with the chance of rain
// under it, in blue, where there is one) and temperature; the sunrise and sunset in their
// places among them. It scrolls sideways.
Tile {
    id: tile

    property string summary
    property var hours: []

    ruled: true
    titleHeight: Look.hourlyTitleHeight

    Text {
        parent: tile
        x: Look.tilePadding
        width: tile.width - 2 * Look.tilePadding
        y: (tile.titleHeight - height) / 2 + 2
        text: tile.summary
        color: "white"
        font.pixelSize: Look.hourlySummarySize
        font.weight: Font.Medium
        elide: Text.ElideRight
    }

    ListView {
        id: strip
        anchors.fill: parent
        // The strip runs out at the tile's right edge, as WaveOS's does.
        anchors.leftMargin: Look.tilePadding - 14
        anchors.rightMargin: 0
        orientation: ListView.Horizontal
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: tile.hours
        T.ScrollBar.horizontal: ScrollBar { dark: true }

        delegate: Item {
            id: hour
            required property var modelData
            width: Look.hourSpacing
            height: strip.height

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.hourTextCentre - tile.contentTop - height / 2
                text: hour.modelData.label
                color: "white"
                font.pixelSize: WindowMetrics.body
                font.weight: Font.DemiBold
            }
            WeatherIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.hourIconCentre - tile.contentTop - (hour.modelData.chance >= 20 ? 6 : 0) - height / 2
                size: 26
                name: hour.modelData.icon
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.hourIconCentre - tile.contentTop + 11
                visible: hour.modelData.chance >= 20
                text: hour.modelData.chance + "%"
                color: "#7fd0ff"
                font.pixelSize: WindowMetrics.caption
                font.weight: Font.DemiBold
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.hourValueCentre - tile.contentTop - height / 2
                text: hour.modelData.value
                color: "white"
                font.pixelSize: hour.modelData.kind === "hour" ? 15 : 12
                font.weight: Font.DemiBold
            }
        }
    }
}
