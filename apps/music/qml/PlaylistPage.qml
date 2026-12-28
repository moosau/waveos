pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSMusic

// A playlist made here: its artwork (its albums' in a square), its name (a click renames
// it), how much is in it, Play and Shuffle, and its songs in its own order, which they can
// be dragged into. Songs dragged onto it from anywhere join it at its end.
Item {
    id: page

    required property var host
    property int playlistId: -1
    property real topInset: Look.gridTop
    readonly property var info: {
        const list = library.playlists;
        for (let i = 0; i < list.length; ++i)
            if (list[i].id === playlistId)
                return list[i];
        return ({});
    }

    readonly property var selection: table.selection
    function selectAll() {
        songs.selectAll();
    }

    SongModel {
        id: songs
        library: page.host.theLibrary
        source: "playlist:" + page.playlistId
    }

    SongTable {
        id: table
        anchors.fill: parent
        host: page.host
        songs: songs
        topInset: page.topInset
        reorderable: songs.sortKey === "" && songs.search === ""
        headerContent: Item {
            width: parent ? parent.width : 0
            height: 230
            Item {
                id: artBox
                width: 200
                height: 200
                RectangularShadow {
                    anchors.fill: parent
                    radius: Look.albumArtRadius
                    blur: 20
                    offset.y: 6
                    color: Qt.rgba(0, 0, 0, Tokens.dark ? 0.45 : 0.18)
                }
                Artwork {
                    anchors.fill: parent
                    radius: Look.albumArtRadius
                    mosaic: page.info.arts || []
                }
            }
            Column {
                x: artBox.width + Look.albumTextGap
                width: parent.width - x
                y: 40
                spacing: 4
                TextInput {
                    id: nameField
                    width: parent.width
                    text: page.info.name || ""
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: Look.albumTitleSize
                    font.weight: Font.Bold
                    font.family: Tokens.displayFamily
                    selectByMouse: true
                    onEditingFinished: if (text.trim() !== "" && text !== page.info.name) library.renamePlaylist(page.playlistId, text)
                    Keys.onEscapePressed: { text = page.info.name; focus = false; }
                }
                Text {
                    text: page.info.summary || ""
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Look.albumDetailSize
                    font.weight: Font.DemiBold
                }
            }
            Row {
                x: artBox.width + Look.albumTextGap
                y: artBox.height - Look.bigButtonHeight
                spacing: Look.bigButtonGap
                BigButton {
                    text: "Play"
                    symbol: "music-play"
                    onClicked: player.playSongs(songs.paths(), 0, false)
                }
                BigButton {
                    text: "Shuffle"
                    symbol: "music-shuffle"
                    symbolSize: 20
                    onClicked: player.playSongs(songs.paths(), -1, true)
                }
            }
        }
    }

    // Songs dragged onto the playlist join it.
    DropArea {
        anchors.fill: parent
        keys: ["songs"]
        z: -1
        onDropped: (event) => {
            if (event.keys.indexOf("rows") < 0) {
                library.addToPlaylist(page.playlistId, event.source.paths);
                event.accept();
            }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: page.topInset + 300
        visible: songs.count === 0
        text: "Drag songs here, or choose Add to Playlist on any song."
        color: Tokens.colors.labelsSecondary
        font.pixelSize: WindowMetrics.body
    }

    function selectedPaths() {
        return songs.selectedPaths();
    }
    function selectedPositions() {
        return songs.selectedPositions();
    }
}
