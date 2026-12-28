pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// Artists and Genres, as Music lays them out: the names in a list at the left (an artist's
// with its picture in a circle), and the chosen one's albums beside it.
Item {
    id: page

    required property var host
    // "artists" or "genres".
    property string kind: "artists"
    property real topInset: Look.gridTop
    property string chosen
    readonly property var entries: {
        library.revision;
        return kind === "artists" ? library.artists() : library.genres();
    }
    readonly property color ink: Tokens.dark ? Look.tintDark : Look.tint

    onEntriesChanged: if (chosen === "" && entries.length > 0) chosen = entries[0].name

    ListView {
        id: names
        x: 12
        y: page.topInset
        width: 230
        height: parent.height - y
        model: page.entries
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        bottomMargin: Look.playerHeight + Look.playerBottom + 20
        T.ScrollBar.vertical: ScrollBar {}
        delegate: Item {
            id: entry
            required property var modelData
            width: names.width - 8
            height: page.kind === "artists" ? 52 : 34
            readonly property bool current: page.chosen === modelData.name
            Rectangle {
                anchors.fill: parent
                radius: 8
                visible: entry.current
                color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06)
            }
            Artwork {
                id: face
                visible: page.kind === "artists"
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 38
                height: 38
                radius: 19
                source: entry.modelData.art || ""
            }
            Text {
                x: page.kind === "artists" ? 56 : 12
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 8
                text: entry.modelData.name
                elide: Text.ElideRight
                color: entry.current ? page.ink : Tokens.colors.labelsPrimary
                font.pixelSize: WindowMetrics.body
                font.weight: Font.Medium
            }
            ActionArea {
                label: entry.modelData.name
                onClicked: page.chosen = entry.modelData.name
            }
        }
    }
    Rectangle {
        x: names.x + names.width + 6
        y: page.topInset
        width: 1
        height: parent.height - y
        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
    }

    AlbumGrid {
        x: names.x + names.width + 8
        width: parent.width - x
        height: parent.height
        topInset: page.topInset
        heading: page.chosen
        showArtist: page.kind !== "artists"
        albums: {
            library.revision;
            return page.chosen === "" ? [] : page.kind === "artists" ? library.albums(page.chosen, "", "year")
                 : library.albums("", page.chosen === "Unknown Genre" ? "" : page.chosen, "");
        }
        onOpened: (key) => page.host.openAlbum(key)
        onPlayRequested: (key, shuffled) => page.host.playAlbum(key, shuffled)
        onMenuRequested: (key) => page.host.albumMenu(key)
    }

    Text {
        anchors.centerIn: parent
        visible: page.entries.length === 0 && !library.scanning
        text: page.kind === "artists" ? "No Artists" : "No Genres"
        color: Tokens.colors.labelsSecondary
        font.pixelSize: 20
        font.weight: Font.Bold
    }
}
