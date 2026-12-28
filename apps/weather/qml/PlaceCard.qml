import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design as Kit
import WaveOSWeather
import "forecast.js" as Forecast

// A place in the sidebar's list, as WaveOS's Weather has them: a card of the place's own
// sky, its name (and "My Location", or the time there, under it) at the top left, the
// temperature large at the top right, and what the weather is and the day's high and low
// along its foot. The one shown is ringed in white.
T.ItemDelegate {
    id: card

    property var entry: null
    property string name
    property bool here: false
    property bool fahrenheit: false
    property bool halves: true
    // Location Services is off or GeoClue has no answer: "My Location" says so.
    property string problem: ""

    readonly property var forecast: entry ? entry.data : null
    readonly property bool ready: forecast !== null && forecast !== undefined && forecast.current !== undefined
    readonly property var now: ready ? Forecast.current(forecast) : ({})

    implicitHeight: Look.cardHeight
    hoverEnabled: true

    background: Item {
        Rectangle {
            id: mask
            anchors.fill: parent
            radius: Look.cardRadius
            visible: false
            layer.enabled: true
        }
        // The place's sky, cut to the card's corners.
        Sky {
            anchors.fill: parent
            animated: false
            kind: card.ready ? Forecast.sky(card.now.code) : "cloudy"
            night: card.ready ? !card.now.day : false
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: Look.cardRadius
            color: card.down ? Qt.rgba(0, 0, 0, 0.12) : "transparent"
            border.width: card.highlighted ? 2 : 1
            border.color: card.highlighted ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.14)
        }
    }

    contentItem: Item {
        Text {
            id: title
            x: 12
            y: 9
            width: parent.width - 24 - temperature.width
            text: card.here ? "My Location" : card.name
            color: "white"
            font.pixelSize: Kit.Tokens.title2Regular.pixelSize
            font.weight: Font.Bold
            elide: Text.ElideRight
        }
        Text {
            x: 12
            y: title.y + title.height
            width: title.width
            text: card.here ? (card.problem !== "" ? card.problem : card.name !== "My Location" ? card.name : "") : card.ready ? Forecast.placeTime(card.forecast, card.halves) : ""
            color: "white"
            font.pixelSize: Kit.Tokens.calloutRegular.pixelSize
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            id: temperature
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 3
            text: card.ready ? Forecast.degrees(card.now.temperature, card.fahrenheit) : "--"
            color: "white"
            font.pixelSize: 34
            font.weight: Font.Light
        }
        Text {
            x: 12
            y: parent.height - height - 9
            width: parent.width * 0.55
            text: card.ready ? card.now.condition : ""
            color: "white"
            font.pixelSize: Kit.Tokens.calloutRegular.pixelSize
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: parent.height - height - 9
            text: card.ready ? "H:" + Forecast.degrees(card.now.high, card.fahrenheit) + " L:" + Forecast.degrees(card.now.low, card.fahrenheit) : ""
            color: "white"
            font.pixelSize: Kit.Tokens.calloutRegular.pixelSize
            font.weight: Font.DemiBold
        }
    }
}
