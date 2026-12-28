pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design as Kit
import WaveOSWeather
import "forecast.js" as Forecast

// The ten-day forecast, as WaveOS's: a row for each day with its name, its picture (and the
// chance of rain, in blue), its low, a bar from its low to its high on the scale of the ten
// days' coldest to warmest, coloured by temperature, and its high. Today's bar has a dot
// where the temperature is now.
Tile {
    id: tile

    property var days: ({ list: [], coldest: 0, warmest: 1 })
    property real now: 0
    property bool fahrenheit: false

    title: "10-Day Forecast"
    symbol: "symbol-calendar"
    ruled: true
    implicitHeight: contentTop + Math.max(1, days.list.length) * Look.dayRowHeight + 4

    readonly property real span: Math.max(1, days.warmest - days.coldest)

    Column {
        x: Look.tilePadding
        width: tile.width - 2 * Look.tilePadding

        Repeater {
            model: tile.days.list
            Item {
                id: row
                required property var modelData
                required property int index
                width: parent.width
                height: Look.dayRowHeight

                Rectangle {
                    visible: row.index > 0
                    width: parent.width
                    height: 1
                    color: Look.hairline
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label
                    color: "white"
                    font.pixelSize: Look.dayTextSize
                    font.weight: Font.DemiBold
                }
                WeatherIcon {
                    x: row.width * 0.277 - width / 2
                    y: (row.modelData.chance >= 20 ? 17 : 21) - height / 2
                    size: 25
                    name: row.modelData.icon
                }
                Text {
                    x: row.width * 0.277 - width / 2
                    y: 28
                    visible: row.modelData.chance >= 20
                    text: row.modelData.chance + "%"
                    color: "#7fd0ff"
                    font.pixelSize: Kit.Tokens.caption1Regular.pixelSize
                    font.weight: Font.Bold
                }
                Text {
                    anchors.right: bar.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Forecast.degrees(row.modelData.low, tile.fahrenheit)
                    color: Look.titleInk
                    font.pixelSize: Look.dayTextSize
                    font.weight: Font.DemiBold
                }
                // The bar: the ten days' scale, dark, and this day's part of it in colour.
                Rectangle {
                    id: bar
                    x: row.width * 0.527
                    width: row.width * 0.352
                    anchors.verticalCenter: parent.verticalCenter
                    height: Look.scaleHeight
                    radius: height / 2
                    color: Qt.rgba(0, 0, 0, 0.08)

                    Rectangle {
                        id: range
                        readonly property var cold: Forecast.temperatureColor(row.modelData.low)
                        readonly property var warm: Forecast.temperatureColor(row.modelData.high)
                        x: (row.modelData.low - tile.days.coldest) / tile.span * bar.width
                        width: Math.max(bar.height, (row.modelData.high - row.modelData.low) / tile.span * bar.width)
                        height: bar.height
                        radius: bar.radius
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.rgba(range.cold[0], range.cold[1], range.cold[2], 1) }
                            GradientStop { position: 1; color: Qt.rgba(range.warm[0], range.warm[1], range.warm[2], 1) }
                        }
                    }
                    // Now, on today's.
                    Rectangle {
                        visible: row.modelData.today
                        width: 7
                        height: 7
                        radius: 3.5
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(bar.width, (tile.now - tile.days.coldest) / tile.span * bar.width)) - width / 2
                        color: "white"
                        border.width: 1.5
                        border.color: Qt.rgba(0, 0, 0, 0.25)
                    }
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Forecast.degrees(row.modelData.high, tile.fahrenheit)
                    color: "white"
                    font.pixelSize: Look.dayTextSize
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
