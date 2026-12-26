import QtQuick
import WaveOS.Design
import WaveOSReminders

// A smart list in Reminders' sidebar: a softly tinted gradient tile of its colour, its
// bare white symbol at the top left, its count at the top right (omitted for Completed),
// and its name at the foot, in white.
Item {
    id: tile

    property string symbol
    property string label
    property int count: 0
    property bool showCount: true
    // The tile's colour at its top, and at its foot.
    property color color
    property color foot
    property bool current: false
    // What is written in the symbol: Today's calendar has the day of the month in it.
    property string mark

    signal chosen()

    width: Look.tileWidth
    height: Look.tileHeight

    Rectangle {
        anchors.fill: parent
        radius: Look.tileRadius
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: tile.current ? Qt.darker(tile.color, 1.12) : tile.color
            }
            GradientStop {
                position: 1.0
                color: tile.current ? Qt.darker(tile.foot, 1.12) : tile.foot
            }
        }
        border.width: tile.current ? 1.5 : 0
        border.color: Qt.rgba(1, 1, 1, 0.58)
    }
    SymbolIcon {
        x: Look.tileSymbolCentre - width / 2
        y: Look.tileSymbolCentre - height / 2
        size: Look.tileSymbol
        source: Look.sym(tile.symbol)
        color: "white"
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 2
            text: tile.mark
            color: "white"
            font.pixelSize: 8
            font.weight: Font.Bold
        }
    }
    Text {
        visible: tile.showCount
        anchors.right: parent.right
        anchors.rightMargin: Look.tileCountEnd
        y: Look.tileSymbolCentre - height / 2
        text: tile.count
        color: "white"
        font.pixelSize: Look.tileCountSize
        font.weight: Font.Bold
    }
    Text {
        x: Look.tileInset
        y: Look.tileNameCentre - height / 2
        text: tile.label
        color: "white"
        font.pixelSize: Look.tileNameSize
        font.weight: Font.DemiBold
    }
    MouseArea {
        anchors.fill: parent
        onClicked: tile.chosen()
    }
}
