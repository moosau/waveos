pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// Music's sidebar: the design system's sidebar glass with the traffic lights, Search, then
// Library (Recently Added, Artists, Albums, Songs, Genres) and Playlists (All Playlists,
// and each one made here, which songs can be dragged onto). The row chosen is in Music's
// red. Home, New, Radio and the store are online services and are left out.
SidebarPanel {
    id: sidebar

    property string current: "albums"
    property int renaming: -1
    readonly property var playlists: library.playlists
    readonly property color tint: Tokens.dark ? Look.tintDark : Look.tint

    signal chosen(string page)
    signal newPlaylist()
    signal dropped(int playlist, var paths)
    signal playlistMenu(int playlist)

    readonly property real listHeight: height - 2 * look.margin - look.padding[0] - look.padding[2] - look.controlsHeight

    // A row: the kit's item with its symbol 8 points further in and its name 9.5 (measured
    // against the traffic lights: symbols centred 19 from the first one's centre, names
    // 38).
    component Row_: SidebarItem {
        leftPadding: look.inset + look.padding[3] + 8
        spacing: look.spacing + 1.5
    }

    // A heading, its words 1.5 higher than Files's: their baseline 26.5 over the first name's
    // under it, where Files's is 25.
    component Heading: SidebarSectionHeader {
        width: parent.width
        topPadding: look.padding[0] - 1.5
        bottomPadding: look.padding[2] + 1.5
    }

    // A row chosen in Music's red (symbol and name) on its grey pill.
    component Entry: Row_ {
        id: entry
        required property string key
        property string symbol
        width: parent ? parent.width : 0
        icon.source: symbol !== "" ? Look.sym(symbol) : ""
        selectionColor: sidebar.tint
        highlighted: sidebar.current === key
        onClicked: sidebar.chosen(key)
    }

    Item {
        width: parent.width
        height: sidebar.listHeight

        Flickable {
            id: flick
            anchors.fill: parent
            contentHeight: list.y + list.implicitHeight + 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}

            Column {
                id: list
                y: Look.sidebarTop
                width: flick.width

                Entry { key: "search"; symbol: "music-search"; text: "Search" }

                Heading { id: libraryHeader; text: "Library" }
                Column {
                    width: parent.width
                    visible: libraryHeader.expanded
                    Entry { key: "recent"; symbol: "music-recent"; text: "Recently Added" }
                    Entry { key: "artists"; symbol: "music-artists"; text: "Artists" }
                    Entry { key: "albums"; symbol: "music-albums"; text: "Albums" }
                    Entry { key: "songs"; symbol: "music-songs"; text: "Songs" }
                    Entry { key: "genres"; symbol: "music-genres"; text: "Genres" }
                }

                Heading { id: playlistsHeader; text: "Playlists" }
                Column {
                    width: parent.width
                    visible: playlistsHeader.expanded
                    Entry { key: "playlists"; symbol: "music-playlists"; text: "All Playlists" }
                    Repeater {
                        model: sidebar.playlists
                        delegate: Item {
                            id: row
                            required property var modelData
                            readonly property string key: "playlist:" + modelData.id
                            width: list.width
                            height: item.height
                            Entry {
                                id: item
                                key: row.key
                                symbol: "music-playlist"
                                text: sidebar.renaming === row.modelData.id ? "" : row.modelData.name
                                highlighted: sidebar.current === row.key || drop.containsDrag
                                onDoubleClicked: sidebar.renaming = row.modelData.id
                                TapHandler {
                                    acceptedButtons: Qt.RightButton
                                    onTapped: sidebar.playlistMenu(row.modelData.id)
                                }
                            }
                            TextField {
                                visible: sidebar.renaming === row.modelData.id
                                // Where the row's name is.
                                x: item.leftPadding + item.look.iconSize + item.spacing
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - 14
                                controlSize: Design.Small
                                text: row.modelData.name
                                onVisibleChanged: if (visible) { forceActiveFocus(); selectAll(); }
                                onAccepted: {
                                    library.renamePlaylist(row.modelData.id, text);
                                    sidebar.renaming = -1;
                                }
                                onActiveFocusChanged: if (!activeFocus && visible) {
                                    library.renamePlaylist(row.modelData.id, text);
                                    sidebar.renaming = -1;
                                }
                                Keys.onEscapePressed: sidebar.renaming = -1
                            }
                            DropArea {
                                id: drop
                                anchors.fill: parent
                                keys: ["songs"]
                                onDropped: (event) => {
                                    sidebar.dropped(row.modelData.id, event.source.paths);
                                    event.accept();
                                }
                            }
                        }
                    }
                    Row_ {
                        width: parent.width
                        text: "New Playlist"
                        icon.source: Look.sym("music-plus")
                        opacity: 0.7
                        onClicked: sidebar.newPlaylist()
                        DropArea {
                            anchors.fill: parent
                            keys: ["songs"]
                            onDropped: (event) => {
                                sidebar.dropped(-1, event.source.paths);
                                event.accept();
                            }
                        }
                    }
                }
            }
        }
    }
}
