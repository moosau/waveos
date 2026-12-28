import QtQuick
import WaveOS.Design as Kit
import WaveOSWeather

// A small square tile, as WaveOS's Feels Like, Humidity, Visibility, UV Index and the rest:
// its value large, a word or two under it, and a sentence at its foot. What else it draws
// (a scale, a gauge) is its content.
Tile {
    id: tile

    property string value
    property string unit
    property string detail
    property string note
    // A scale under the words (the UV index's), its colours, and where the value is on it
    // (0 to 1); none while it is empty.
    property var scaleColours: []
    property real position: 0

    Rectangle {
        id: bar
        visible: tile.scaleColours.length > 0
        x: Look.tilePadding
        y: 70
        width: tile.width - 2 * Look.tilePadding
        height: 5
        radius: 2.5
        gradient: Gradient {
            id: stops
            orientation: Gradient.Horizontal
        }
        Rectangle {
            width: 8
            height: 8
            radius: 4
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(1, tile.position)) * (bar.width - width)
            color: "white"
            border.width: 1.5
            border.color: Qt.rgba(0, 0, 0, 0.3)
        }
    }
    Component {
        id: stopComponent
        GradientStop {}
    }
    onScaleColoursChanged: {
        const made = [];
        for (let i = 0; i < scaleColours.length; i++)
            made.push(stopComponent.createObject(stops, { position: i / Math.max(1, scaleColours.length - 1), color: scaleColours[i] }));
        stops.stops = made;
    }

    Text {
        id: number
        x: Look.tilePadding
        y: 2
        text: tile.value
        color: "white"
        font.pixelSize: 32
        font.weight: Font.Medium
    }
    Text {
        anchors.left: number.right
        anchors.leftMargin: 4
        anchors.baseline: number.baseline
        visible: tile.unit !== ""
        text: tile.unit
        color: "white"
        font.pixelSize: Kit.Tokens.title3Regular.pixelSize
        font.weight: Font.DemiBold
    }
    Text {
        x: Look.tilePadding
        y: number.y + number.height - 2
        visible: tile.detail !== ""
        text: tile.detail
        color: "white"
        font.pixelSize: 16
        font.weight: Font.DemiBold
        width: tile.width - 2 * Look.tilePadding
        elide: Text.ElideRight
    }
    Text {
        x: Look.tilePadding
        width: tile.width - 2 * Look.tilePadding
        y: parent.height - height - Look.tilePadding
        text: tile.note
        color: "white"
        font.pixelSize: Kit.Tokens.calloutRegular.pixelSize
        font.weight: Font.Medium
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
    }
}
