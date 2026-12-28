pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// An album: its artwork, 270
// points square, with its name, its artist in Music's red and its genre and year beside
// it, Play and Shuffle under them; then its songs, numbered, 46 points apart, each with
// its time and More. The song playing has a speaker in place of its number. A double click
// plays from a song; songs can be dragged onto a playlist.
ListView {
    id: page

    required property var host
    property string albumKey
    property real topInset: Look.gridTop
    readonly property var album: {
        library.revision;
        return library.album(albumKey);
    }
    readonly property var songs: album.songs || []
    readonly property string playingPath: player.current.path || ""
    property var chosen: ({})
    // The songs chosen, for the menus.
    readonly property var selection: {
        chosen;
        return chosenPaths();
    }
    function selectAll() {
        const all = {};
        songs.forEach(s => all[s.path] = true);
        chosen = all;
    }

    function paths() {
        return songs.map(s => s.path);
    }
    function chosenPaths() {
        return songs.filter(s => chosen[s.path]).map(s => s.path);
    }

    model: songs
    clip: false
    boundsBehavior: Flickable.StopAtBounds
    leftMargin: Look.albumLeft
    rightMargin: Look.tracksRight
    topMargin: Look.albumTop
    bottomMargin: Look.playerHeight + Look.playerBottom + 30
    T.ScrollBar.vertical: ScrollBar {}

    header: Item {
        width: page.width - page.leftMargin - page.rightMargin
        height: Look.albumArt + Look.tracksGap

        Item {
            id: artBox
            width: Look.albumArt
            height: Look.albumArt
            // Music's artwork casts a soft shadow.
            RectangularShadow {
                anchors.fill: parent
                radius: Look.albumArtRadius
                blur: 24
                offset.y: 8
                color: Qt.rgba(0, 0, 0, Tokens.dark ? 0.5 : 0.22)
            }
            Artwork {
                anchors.fill: parent
                radius: Look.albumArtRadius
                source: page.album.art || ""
            }
        }
        Column {
            id: words
            x: Look.albumArt + Look.albumTextGap
            width: parent.width - x
            anchors.verticalCenter: artBox.verticalCenter
            anchors.verticalCenterOffset: -Look.albumWordsRise
            spacing: 0
            Text {
                width: parent.width
                text: page.album.title || ""
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Tokens.colors.labelsPrimary
                font.pixelSize: Look.albumTitleSize
                font.weight: Font.Bold
                font.family: Tokens.displayFamily
            }
            Text {
                width: parent.width
                text: page.album.artist || ""
                elide: Text.ElideRight
                color: Tokens.dark ? Look.tintDark : Look.tint
                font.pixelSize: Look.albumTitleSize
                font.family: Tokens.displayFamily
                ActionArea {
                    label: page.album.artist
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: page.host.openArtist(page.album.artist)
                }
            }
            Text {
                topPadding: 6
                text: [page.album.genre || "", page.album.year > 0 ? page.album.year : ""].filter(s => s !== "").join(" · ")
                color: Tokens.colors.labelsSecondary
                font.pixelSize: Look.albumDetailSize
                font.weight: Font.DemiBold
            }
        }
        Row {
            x: words.x
            y: artBox.height - Look.bigButtonHeight + Look.bigButtonDrop
            spacing: Look.bigButtonGap
            BigButton {
                text: "Play"
                symbol: "music-play"
                onClicked: player.playSongs(page.paths(), 0, false)
            }
            BigButton {
                text: "Shuffle"
                symbol: "music-shuffle"
                symbolSize: 20
                onClicked: player.playSongs(page.paths(), -1, true)
            }
        }
    }

    footer: Text {
        topPadding: 16
        leftPadding: Look.trackTitleX
        text: page.album.summary || ""
        color: Tokens.colors.labelsSecondary
        font.pixelSize: WindowMetrics.body
    }

    delegate: SongRow {
        required property var modelData
        required property int index
        width: page.width - page.leftMargin - page.rightMargin
        song: modelData
        number: modelData.track > 0 ? modelData.track : index + 1
        showArtist: modelData.artist !== page.album.artist
        playing: modelData.path === page.playingPath
        selected: page.chosen[modelData.path] === true
        dragPaths: page.chosen[modelData.path] ? page.chosenPaths() : [modelData.path]
        onChoose: (modifiers) => {
            const next = (modifiers & Qt.ControlModifier) ? Object.assign({}, page.chosen) : {};
            next[modelData.path] = !(modifiers & Qt.ControlModifier) || !page.chosen[modelData.path];
            page.chosen = next;
        }
        onActivated: player.playSongs(page.paths(), index, false)
        onMenuRequested: {
            if (!page.chosen[modelData.path])
                page.chosen = { [modelData.path]: true };
            page.host.songMenu(page.chosenPaths(), -1);
        }
    }
}
