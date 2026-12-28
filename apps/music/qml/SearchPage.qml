pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// Search's results in the library, as Music lists them: the artists that match, the
// albums, then the songs.
Flickable {
    id: page

    required property var host
    property string text
    property real topInset: Look.gridTop
    readonly property var results: {
        library.revision;
        return library.search(text);
    }
    readonly property var artists: results.artists || []
    readonly property var albums: results.albums || []
    readonly property var songs: results.songs || []

    contentHeight: body.implicitHeight + topInset + Look.playerHeight + Look.playerBottom + 40
    boundsBehavior: Flickable.StopAtBounds
    T.ScrollBar.vertical: ScrollBar {}

    component Heading: Text {
        topPadding: 18
        bottomPadding: 8
        color: Tokens.colors.labelsPrimary
        font.pixelSize: 20
        font.weight: Font.Bold
        font.family: Tokens.displayFamily
    }

    Column {
        id: body
        x: Look.albumLeft
        y: page.topInset
        width: page.width - 2 * Look.albumLeft

        Heading {
            topPadding: 6
            text: page.text === "" ? "Search Your Library" : "Results for “" + page.text + "”"
            font.pixelSize: Tokens.largeTitleRegular.pixelSize
        }
        Text {
            visible: page.text !== "" && page.artists.length + page.albums.length + page.songs.length === 0
            text: "No Results"
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.title3Regular.pixelSize
        }

        Heading { visible: page.artists.length > 0; text: "Artists" }
        Flow {
            width: parent.width
            spacing: 18
            visible: page.artists.length > 0
            Repeater {
                model: page.artists.slice(0, 12)
                Column {
                    id: artistCell
                    required property var modelData
                    width: 110
                    spacing: 6
                    Artwork {
                        width: 110
                        height: 110
                        radius: 55
                        source: artistCell.modelData.art || ""
                        ActionArea {
                            label: artistCell.modelData.name
                            onClicked: page.host.openArtist(artistCell.modelData.name)
                        }
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: artistCell.modelData.name
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: WindowMetrics.body
                    }
                }
            }
        }

        Heading { visible: page.albums.length > 0; text: "Albums" }
        Flow {
            width: parent.width
            spacing: 18
            visible: page.albums.length > 0
            Repeater {
                model: page.albums.slice(0, 18)
                Column {
                    id: albumCell
                    required property var modelData
                    width: 150
                    spacing: 4
                    Artwork {
                        width: 150
                        height: 150
                        source: albumCell.modelData.art || ""
                        ActionArea {
                            label: albumCell.modelData.title
                            onClicked: page.host.openAlbum(albumCell.modelData.key)
                        }
                    }
                    Text {
                        width: parent.width
                        text: albumCell.modelData.title
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: WindowMetrics.body
                        font.weight: Font.Medium
                    }
                    Text {
                        width: parent.width
                        text: albumCell.modelData.artist
                        elide: Text.ElideRight
                        color: Tokens.colors.labelsSecondary
                        font.pixelSize: WindowMetrics.body
                    }
                }
            }
        }

        Heading { visible: page.songs.length > 0; text: "Songs" }
        Repeater {
            model: page.songs
            SongRow {
                required property var modelData
                required property int index
                width: body.width
                song: modelData
                showArtwork: true
                playing: modelData.path === (player.current.path || "")
                dragPaths: [modelData.path]
                onActivated: player.playSongs(page.songs.map(s => s.path), index, false)
                onMenuRequested: page.host.songMenu([modelData.path], -1)
            }
        }
    }
}
