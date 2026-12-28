pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFontBook

// The grid, Font Book's first view: a tile for each family, its character
// ("Aa", or the first letter of its script) drawn in its regular typeface, how many styles
// it has under that, and its name under the tile; the slider makes the tiles larger or
// smaller. A click chooses a family, a double click opens it in the list; a right click
// has what can be done with it.
GridView {
    id: grid

    required property var host

    readonly property real tile: host.tileSize
    readonly property int across: Math.max(1, Math.floor((width - 2 * Look.gridSide + Look.tileGap) / (tile + Look.tileGap)))
    // The room left over is shared between the columns, as Font Book spreads its tiles.
    readonly property real gap: across > 1 ? (width - 2 * Look.gridSide - across * tile) / (across - 1) : 0

    clip: true
    leftMargin: Look.gridSide
    // The last column's tile ends the side's room from the edge: its cell's gap hangs past.
    rightMargin: Math.max(0, Look.gridSide - gap)
    topMargin: Look.gridTop
    bottomMargin: 20
    cellWidth: Math.floor((width - leftMargin - rightMargin) / across)
    cellHeight: tile + Look.tileNameRoom
    boundsBehavior: Flickable.StopAtBounds
    model: host.shownFamilies
    T.ScrollBar.vertical: ScrollBar {}
    focus: true
    keyNavigationEnabled: true
    currentIndex: host.shownFamilies.findIndex(f => f.family === host.selectedFamily)
    onCurrentIndexChanged: if (currentIndex >= 0 && host.shownFamilies[currentIndex]) host.select(host.shownFamilies[currentIndex].family, 0)
    Keys.onReturnPressed: if (currentIndex >= 0) host.openFamily(host.shownFamilies[currentIndex].family)

    delegate: Item {
        id: cell
        required property var modelData
        required property int index
        readonly property var regular: modelData.styles[0]
        readonly property bool chosen: grid.host.selectedFamily === modelData.family
        width: grid.tile
        height: grid.cellHeight

        Rectangle {
            id: card
            width: grid.tile
            height: grid.tile
            radius: Look.tileRadius * grid.tile / Look.tileSize
            color: Tokens.dark ? Look.tileDark : Look.tileLight
            border.width: cell.chosen ? 3 : 1
            border.color: cell.chosen ? Tokens.colors.accent : (Tokens.dark ? Look.tileRimDark : Look.tileRimLight)

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.43 - height / 2
                width: parent.width - 12
                horizontalAlignment: Text.AlignHCenter
                text: cell.modelData.sample
                color: Tokens.colors.labelsPrimary
                font.family: cell.modelData.family
                font.styleName: cell.regular.style
                font.pixelSize: grid.tile * 0.5
                elide: Text.ElideRight
                renderType: Text.QtRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - height - parent.height * 0.12
                visible: grid.tile >= 70
                text: cell.modelData.count + (cell.modelData.count === 1 ? " style" : " styles")
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Look.tileStyleSize
            }
        }
        // A soft shadow under the tile, as Font Book's.
        Rectangle {
            z: -1
            x: card.x
            y: card.y + 1
            width: card.width
            height: card.height
            radius: card.radius
            color: Qt.rgba(0, 0, 0, Tokens.dark ? 0.25 : 0.05)
        }
        Text {
            anchors.horizontalCenter: card.horizontalCenter
            y: card.height + 8
            width: grid.tile + grid.gap - 6
            horizontalAlignment: Text.AlignHCenter
            text: cell.modelData.family
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Look.tileNameSize
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: {
                grid.forceActiveFocus();
                grid.host.select(cell.modelData.family, 0);
            }
            onDoubleTapped: grid.host.openFamily(cell.modelData.family)
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: {
                grid.host.select(cell.modelData.family, 0);
                familyMenu.family = cell.modelData;
                familyMenu.popup();
            }
        }
    }

    FamilyMenu {
        id: familyMenu
        host: grid.host
    }
}
