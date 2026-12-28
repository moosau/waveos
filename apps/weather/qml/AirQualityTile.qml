import QtQuick
import WaveOS.Design as Kit
import WaveOSWeather
import "forecast.js" as Forecast

// Air quality, as WaveOS's: the index (the US one, from Open-Meteo's air quality model), its
// words, a scale from good to hazardous with a dot where it is, and how it compares with
// yesterday at this time.
Tile {
    id: tile

    property var air: null

    title: "Air Quality"
    symbol: "symbol-aqi"
    readonly property real index: air && air.current ? air.current.us_aqi : 0

    Text {
        x: Look.tilePadding
        y: Look.airIndexCentre - tile.contentTop - height / 2
        text: Math.round(tile.index)
        color: "white"
        font.pixelSize: Look.airIndexSize
        font.weight: Font.Bold
    }
    Text {
        x: Look.tilePadding
        y: Look.airLevelCentre - tile.contentTop - height / 2
        width: tile.width - 2 * Look.tilePadding
        text: Forecast.aqiLevel(tile.index)
        color: "white"
        font.pixelSize: Kit.WindowMetrics.body
        elide: Text.ElideRight
    }
    Rectangle {
        id: bar
        x: Look.tilePadding
        y: Look.airBarTop - tile.contentTop
        width: tile.width - 2 * Look.tilePadding
        height: Look.scaleHeight
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#13da77" }
            GradientStop { position: 0.1; color: "#82e247" }
            GradientStop { position: 0.2; color: "#ffbd0d" }
            GradientStop { position: 0.3; color: "#fd5328" }
            GradientStop { position: 0.4; color: "#df0d89" }
            GradientStop { position: 0.5; color: "#aa00fe" }
            GradientStop { position: 0.6; color: "#950a94" }
            GradientStop { position: 0.7; color: "#80172b" }
            GradientStop { position: 1; color: "#80172b" }
        }
        Rectangle {
            width: 8
            height: 8
            radius: 4
            anchors.verticalCenter: parent.verticalCenter
            x: Math.min(1, tile.index / Look.airScale) * (bar.width - width)
            color: "white"
            border.width: 1.5
            border.color: Qt.rgba(0, 0, 0, 0.3)
        }
    }
    Text {
        x: Look.tilePadding
        width: tile.width - 2 * Look.tilePadding
        y: Look.airNoteTop - tile.contentTop
        text: tile.air ? Forecast.aqiAdvice(tile.air) : ""
        color: "white"
        font.pixelSize: Kit.WindowMetrics.caption
        font.weight: Font.Medium
        lineHeightMode: Text.FixedHeight
        lineHeight: Look.airNoteLine
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }
}
