pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// Albums as Music shows them: their artwork in a grid, each with its name and its artist
// under it; with the pointer over one, a play button on its artwork. A click opens it.
GridView {
    id: grid

    property var albums: []
    property string heading
    property real topInset: Look.gridTop
    property bool showArtist: true

    signal opened(string key)
    signal playRequested(string key, bool shuffled)
    signal menuRequested(string key)

    readonly property int columns: Math.max(2, Math.floor((width - leftMargin - rightMargin + Look.gridGap) / (Look.gridTileWidth + Look.gridGap)))
    readonly property real tile: (width - leftMargin - rightMargin - (columns - 1) * Look.gridGap) / columns

    model: albums
    leftMargin: Look.albumLeft
    rightMargin: Look.albumLeft
    topMargin: topInset + (heading !== "" ? 52 : 0)
    bottomMargin: Look.playerHeight + Look.playerBottom + 24
    cellWidth: tile + Look.gridGap
    cellHeight: tile + 54
    boundsBehavior: Flickable.StopAtBounds
    cacheBuffer: cellHeight * 2
    reuseItems: true
    T.ScrollBar.vertical: ScrollBar {}

    // The page's name, large, scrolling with it.
    Text {
        parent: grid.contentItem
        visible: grid.heading !== ""
        x: 0
        y: -grid.topMargin + grid.topInset + 6
        text: grid.heading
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

        HoverHandler { id: hover }

        Artwork {
            id: art
            width: grid.tile
            height: grid.tile
            source: cell.modelData.art || ""
            radius: 6
            scale: press.pressed ? 0.97 : 1
            Behavior on scale { NumberAnimation { duration: Motion.instant } }

            MouseArea {
                id: press
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (event) => {
                    if (event.button === Qt.RightButton)
                        grid.menuRequested(cell.modelData.key);
                    else
                        grid.opened(cell.modelData.key);
                }
            }
            // Play, on the artwork while the pointer is over it.
            Rectangle {
                visible: hover.hovered
                x: 10
                y: parent.height - height - 10
                width: 34
                height: 34
                radius: 17
                color: playPress.pressed ? Qt.rgba(0, 0, 0, 0.75) : Qt.rgba(0, 0, 0, 0.55)
                SymbolIcon {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 1
                    size: 15
                    source: Look.sym("music-play")
                    color: "white"
                }
                ActionArea {
                    label: qsTr("Play album")
                    id: playPress
                    onClicked: grid.playRequested(cell.modelData.key, false)
                }
            }
            Rectangle {
                visible: hover.hovered
                x: parent.width - width - 10
                y: parent.height - height - 10
                width: 34
                height: 34
                radius: 17
                color: morePress.pressed ? Qt.rgba(0, 0, 0, 0.75) : Qt.rgba(0, 0, 0, 0.55)
                SymbolIcon {
                    anchors.centerIn: parent
                    size: 16
                    source: Look.sym("music-more")
                    color: "white"
                }
                ActionArea {
                    label: qsTr("Album options")
                    id: morePress
                    onClicked: grid.menuRequested(cell.modelData.key)
                }
            }
        }
        Text {
            y: art.height + 7
            width: grid.tile
            text: cell.modelData.title
            elide: Text.ElideRight
            color: Tokens.colors.labelsPrimary
            font.pixelSize: WindowMetrics.body
            font.weight: Font.Medium
        }
        Text {
            visible: grid.showArtist
            y: art.height + 25
            width: grid.tile
            text: cell.modelData.artist
            elide: Text.ElideRight
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.body
        }
    }
}
