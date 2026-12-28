import QtQuick
import WaveOS.Design as D
import WaveOSShell

// An app as an icon with its name under it: in the grid and the suggested row.
Item {
    id: cell
    required property var host
    required property int index
    required property var modelData
    // Return would start it; nothing is marked in the suggested row.
    property bool marked: false
    readonly property bool bright: marked && cell.host.picked
    signal pointedAt(point where)

    width: Look.searchCellWidth
    height: Look.searchCellHeight

    D.SquircleRect {
        anchors.fill: parent
        anchors.margins: 2
        radius: Look.searchCellRadius
        visible: cell.marked || cellPointer.hovered
        color: cell.bright ? D.Tokens.colors.accent : Look.searchQuiet
    }
    AppIcon {
        id: picture
        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.searchCellIconTop
        width: Look.searchCellIcon
        height: width
        name: cell.modelData.icon
    }
    Text {
        anchors {
            baseline: picture.bottom
            baselineOffset: Look.searchCellBaseline
            left: parent.left
            right: parent.right
            leftMargin: 4
            rightMargin: 4
        }
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: cell.modelData.name
        textFormat: Text.PlainText
        color: cell.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
        font.pixelSize: Look.searchCellTextSize
        font.letterSpacing: D.Tokens.textSpacing(Look.searchCellTextSize)
    }
    HoverHandler {
        id: cellPointer
        onPointChanged: if (hovered) cell.pointedAt(point.scenePosition)
    }
    TapHandler {
        onTapped: {
            cell.host.launchApp(cell.modelData);
        }
    }
}
