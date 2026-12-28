import QtQuick
import WaveOS.Design
import WaveOSStore

// An app's icon as the Store shows it: the app's own picture (from the catalogue, the
// Snap Store, or the system's icons) on WaveOS's white tile with round corners, the way
// WaveOS draws the icon of every app that is not the system's own (Look's tile shares). An
// icon of the system's icon theme is its tile already, and is drawn as it is.
Item {
    id: icon

    property string source
    property real size: Look.iconSize

    readonly property bool themed: source.startsWith("image://icon/")

    implicitWidth: size
    implicitHeight: size

    SquircleRect {
        anchors.fill: parent
        visible: !icon.themed || picture.status !== Image.Ready
        radius: icon.size * Look.tileCorner
        color: "white"
        border.width: 1
        border.color: Look.tileEdge
    }
    // No picture to be had: a plain symbol of an app on the tile.
    SymbolIcon {
        anchors.centerIn: parent
        visible: picture.status !== Image.Ready
        size: Math.round(icon.size * 0.5)
        source: Look.sym("store-categories")
        color: Qt.rgba(0, 0, 0, 0.25)
    }
    Image {
        id: picture
        anchors.centerIn: parent
        width: icon.themed ? icon.size : Math.round(icon.size * Look.tileIcon)
        height: width
        source: icon.source
        sourceSize: Qt.size(width * 2, height * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
    }
}
