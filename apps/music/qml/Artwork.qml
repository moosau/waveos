import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSMusic

// An album's artwork, its corners rounded; with none, a grey square with a note, as Music
// draws an album without artwork.
Item {
    id: art

    property string source
    property real radius: 6
    // Several pictures in a two-by-two mosaic (a playlist's), when given.
    property var mosaic: []

    readonly property bool hasPicture: (source !== "" && picture.status === Image.Ready) || mosaic.length > 0

    Rectangle {
        id: shape
        anchors.fill: parent
        radius: art.radius
        visible: false
        layer.enabled: true
    }

    Item {
        id: content
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Tokens.dark ? "#4A4A4E" : "#E4E4E8" }
                GradientStop { position: 1; color: Tokens.dark ? "#36363A" : "#CFCFD4" }
            }
        }
        SymbolIcon {
            anchors.centerIn: parent
            visible: !art.hasPicture
            size: Math.max(16, art.width * 0.36)
            source: Look.sym("music-note")
            color: Tokens.dark ? "#8E8E93" : "#A1A1A6"
        }
        Image {
            id: picture
            anchors.fill: parent
            visible: art.mosaic.length === 0
            source: art.source
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.ceil(art.width * Screen.devicePixelRatio), Math.ceil(art.height * Screen.devicePixelRatio))
        }
        Grid {
            anchors.fill: parent
            visible: art.mosaic.length > 0
            columns: art.mosaic.length >= 4 ? 2 : 1
            Repeater {
                model: art.mosaic.length >= 4 ? art.mosaic.slice(0, 4) : art.mosaic.slice(0, 1)
                Image {
                    required property string modelData
                    width: art.mosaic.length >= 4 ? art.width / 2 : art.width
                    height: width
                    source: modelData
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                }
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: content
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    // A hairline round it, as Music draws round artwork.
    Rectangle {
        anchors.fill: parent
        radius: art.radius
        color: "transparent"
        border.width: 1
        border.color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
    }
}
