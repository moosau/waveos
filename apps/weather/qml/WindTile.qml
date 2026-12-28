import QtQuick
import WaveOS.Design as Kit
import WaveOSWeather
import "forecast.js" as Forecast

// Wind, as WaveOS's: the speed, the gusts and the direction as rows on the left, and a
// compass on the right with an arrow pointing where the wind blows from.
Tile {
    id: tile

    property real speed: 0
    property real gusts: 0
    property real direction: 0
    property bool imperial: false

    title: "Wind"
    symbol: "symbol-wind"

    Column {
        x: Look.tilePadding
        y: 2
        width: tile.width - compass.width - 3 * Look.tilePadding
        Repeater {
            model: [
                ["Wind", Forecast.speed(tile.speed, tile.imperial) + " " + Forecast.speedUnit(tile.imperial)],
                ["Gusts", Forecast.speed(tile.gusts, tile.imperial) + " " + Forecast.speedUnit(tile.imperial)],
                ["Direction", Math.round(tile.direction) + "° " + Forecast.compass(tile.direction)]
            ]
            Item {
                required property var modelData
                required property int index
                width: parent.width
                height: 30
                Rectangle {
                    visible: parent.index > 0
                    width: parent.width
                    height: 1
                    color: Look.hairline
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                    color: "white"
                    font.pixelSize: Kit.WindowMetrics.body
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    color: Look.secondary
                    font.pixelSize: Kit.WindowMetrics.body
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Item {
        id: compass
        width: Math.min(96, parent.height - 8)
        height: width
        x: tile.width - width - Look.tilePadding - 2
        y: (parent.height - height) / 2 - 2

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const r = width / 2;
                for (let i = 0; i < 72; i++) {
                    const a = i / 72 * Math.PI * 2;
                    const major = i % 18 === 0;
                    ctx.beginPath();
                    ctx.moveTo(r + Math.sin(a) * (r - 1), r - Math.cos(a) * (r - 1));
                    ctx.lineTo(r + Math.sin(a) * (r - (major ? 7 : 4)), r - Math.cos(a) * (r - (major ? 7 : 4)));
                    ctx.lineWidth = major ? 1.6 : 1;
                    ctx.strokeStyle = major ? "rgba(255,255,255,0.8)" : "rgba(255,255,255,0.35)";
                    ctx.stroke();
                }
            }
        }
        Repeater {
            model: [["N", 0], ["E", 90], ["S", 180], ["W", 270]]
            Text {
                required property var modelData
                readonly property real a: modelData[1] * Math.PI / 180
                x: compass.width / 2 + Math.sin(a) * (compass.width / 2 - 15) - width / 2
                y: compass.height / 2 - Math.cos(a) * (compass.height / 2 - 15) - height / 2
                text: modelData[0]
                color: Look.secondary
                font.pixelSize: Kit.Tokens.caption1Regular.pixelSize
                font.weight: Font.Bold
            }
        }
        // The arrow, pointing the way the wind blows (from its direction).
        Item {
            anchors.fill: parent
            rotation: tile.direction + 180
            // The shaft, broken round the speed in the middle.
            Rectangle {
                x: parent.width / 2 - 1.25
                y: 10
                width: 2.5
                height: parent.height / 2 - 26
                radius: 1.25
                color: "white"
            }
            Rectangle {
                x: parent.width / 2 - 1.25
                y: parent.height / 2 + 16
                width: 2.5
                height: parent.height / 2 - 26
                radius: 1.25
                color: "white"
            }
            Canvas {
                x: parent.width / 2 - 6
                y: 6
                width: 12
                height: 10
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.beginPath();
                    ctx.moveTo(6, 0);
                    ctx.lineTo(12, 10);
                    ctx.lineTo(0, 10);
                    ctx.closePath();
                    ctx.fillStyle = "white";
                    ctx.fill();
                }
            }
            Rectangle {
                x: parent.width / 2 - 4
                y: parent.height - 14
                width: 8
                height: 8
                radius: 4
                color: "white"
            }
        }
        Text {
            anchors.centerIn: parent
            text: Forecast.speed(tile.speed, tile.imperial) + "\n" + Forecast.speedUnit(tile.imperial)
            horizontalAlignment: Text.AlignHCenter
            color: "white"
            font.pixelSize: Kit.WindowMetrics.caption
            font.weight: Font.Bold
            lineHeight: 0.9
        }
    }
}
