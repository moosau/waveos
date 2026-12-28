pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// All Playlists: each playlist's artwork (its first four albums' in a square) with its name
// and how much is in it, and New Playlist first, as Music's.
GridView {
    id: grid

    required property var host
    property real topInset: Look.gridTop
    readonly property var items: [{ id: -1, name: "New Playlist", arts: [], summary: "" }].concat(library.playlists)

    readonly property int columns: Math.max(2, Math.floor((width - leftMargin - rightMargin + Look.gridGap) / (Look.gridTileWidth + Look.gridGap)))
    readonly property real tile: (width - leftMargin - rightMargin - (columns - 1) * Look.gridGap) / columns

    model: items
    leftMargin: Look.albumLeft
    rightMargin: Look.albumLeft
    topMargin: topInset + 52
    bottomMargin: Look.playerHeight + Look.playerBottom + 24
    cellWidth: tile + Look.gridGap
    cellHeight: tile + 54
    boundsBehavior: Flickable.StopAtBounds
    T.ScrollBar.vertical: ScrollBar {}

    Text {
        parent: grid.contentItem
        x: 0
        y: -grid.topMargin + grid.topInset + 6
        text: "All Playlists"
        color: Tokens.colors.labelsPrimary
        font.pixelSize: Tokens.largeTitleRegular.pixelSize
        font.weight: Font.Bold
        font.family: Tokens.displayFamily
    }

    delegate: Item {
        id: cell
        required property var modelData
        width: grid.cellWidth
        height: grid.cellHeight
        readonly property bool isNew: modelData.id === -1

        Rectangle {
            visible: cell.isNew
            width: grid.tile
            height: grid.tile
            radius: 6
            color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04)
            border.width: 1
            border.color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.1)
            SymbolIcon {
                anchors.centerIn: parent
                size: 34
                source: Look.sym("music-plus")
                color: Tokens.dark ? Look.tintDark : Look.tint
            }
        }
        Artwork {
            visible: !cell.isNew
            width: grid.tile
            height: grid.tile
            radius: 6
            mosaic: cell.modelData.arts || []
        }
        MouseArea {
            width: grid.tile
            height: grid.tile
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (event) => {
                if (cell.isNew)
                    grid.host.newPlaylist([]);
                else if (event.button === Qt.RightButton)
                    grid.host.playlistMenu(cell.modelData.id);
                else
                    grid.host.showPage("playlist:" + cell.modelData.id);
            }
        }
        DropArea {
            width: grid.tile
            height: grid.tile
            keys: ["songs"]
            enabled: !cell.isNew
            onDropped: (event) => {
                library.addToPlaylist(cell.modelData.id, event.source.paths);
                event.accept();
            }
        }
        Text {
            y: grid.tile + 7
            width: grid.tile
            text: cell.modelData.name
            elide: Text.ElideRight
            color: Tokens.colors.labelsPrimary
            font.pixelSize: WindowMetrics.body
            font.weight: Font.Medium
        }
        Text {
            y: grid.tile + 25
            width: grid.tile
            text: cell.modelData.summary || ""
            elide: Text.ElideRight
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.calloutRegular.pixelSize
        }
    }
}
