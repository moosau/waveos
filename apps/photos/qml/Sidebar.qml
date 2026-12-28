pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSPhotos

// Photos' sidebar, as WaveOS's: the design system's sidebar glass inside the window's
// edge with the traffic lights on it, then Library; Pinned (Favorites, Videos, Screenshots,
// Recently Deleted); the albums made here, which photos can be dragged onto (with none, the
// heading alone: New Album is its plus, or in the menus); Utilities (Recently
// Deleted again, and Imports); and Media Types. Features that would need online services,
// face or scene analysis (Collections' Memories, People & Pets, Map, Shared Albums) are
// left out.
SidebarPanel {
    id: sidebar

    property string current: "library"
    // Albums: [{id, name, count}].
    property var albums: []
    // The album being renamed, if any.
    property int renaming: -1

    signal chosen(string collection)
    signal newAlbum()
    signal dropped(string collection, var paths)
    signal renameAlbum(int id, string name)
    signal deleteAlbum(int id)

    readonly property real listHeight: height - 2 * look.margin - look.padding[0] - look.padding[2] - look.controlsHeight

    component Entry: SidebarItem {
        id: row
        required property string key
        property string symbol
        width: parent ? parent.width : 0
        text: ""
        leadCentre: Look.sidebarSymbolCentre
        labelInset: Look.sidebarLabelInset
        icon.source: symbol !== "" ? Look.sym(symbol) : ""
        selectionColor: Tokens.colors.accentLabel
        highlighted: sidebar.current === key
        onClicked: sidebar.chosen(key)
    }
    component Header: SidebarSectionHeader {
        width: parent ? parent.width : 0
    }

    Item {
        width: parent.width
        height: sidebar.listHeight

        Flickable {
            id: flick
            anchors.fill: parent
            contentHeight: list.implicitHeight + 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: ScrollBar {}

            Column {
                id: list
                width: flick.width
                topPadding: Look.sidebarTop

                Entry { key: "library"; symbol: "photos-library"; text: "Library" }

                Header { id: pinned; text: "Pinned" }
                Column {
                    width: parent.width
                    visible: pinned.expanded
                    Entry { key: "favourites"; symbol: "photos-heart"; text: "Favorites" }
                    Entry { key: "videos"; symbol: "photos-video"; text: "Videos" }
                    Entry { key: "screenshots"; symbol: "photos-screenshot"; text: "Screenshots" }
                    Entry { key: "deleted"; symbol: "photos-trash"; text: "Recently Deleted" }
                }

                Item {
                    width: parent.width
                    height: albumsHeader.height
                    Header { id: albumsHeader; text: "Albums" }
                    // New Album, centered on the Albums heading text row rather than the
                    // full header box (which includes top spacing above the label).
                    SymbolIcon {
                        id: plus
                        anchors.right: parent.right
                        anchors.rightMargin: 32
                        y: albumsHeader.topPadding + (albumsHeader.height - albumsHeader.topPadding - albumsHeader.bottomPadding - height) / 2
                        size: 13
                        source: Look.sym("photos-plus")
                        color: Tokens.colors.labelsSecondary
                        opacity: plusArea.containsMouse ? 1 : (albumsHeader.hovered ? 0.75 : 0)
                        Behavior on opacity {
                            NumberAnimation { duration: Motion.instant }
                        }
                        MouseArea {
                            id: plusArea
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            onClicked: sidebar.newAlbum()
                        }
                    }
                }
                Column {
                    width: parent.width
                    visible: albumsHeader.expanded
                    Repeater {
                        model: sidebar.albums
                        delegate: Item {
                            id: albumRow
                            required property var modelData
                            readonly property string key: "album:" + modelData.id
                            width: list.width
                            height: item.height

                            SidebarItem {
                                id: item
                                width: parent.width
                                text: sidebar.renaming === albumRow.modelData.id ? "" : albumRow.modelData.name
                                leadCentre: Look.sidebarSymbolCentre
                                labelInset: Look.sidebarLabelInset
                                icon.source: Look.sym("photos-album")
                                highlighted: sidebar.current === albumRow.key || drop.containsDrag
                                onClicked: sidebar.chosen(albumRow.key)
                                onDoubleClicked: sidebar.renaming = albumRow.modelData.id
                                TapHandler {
                                    acceptedButtons: Qt.RightButton
                                    onTapped: albumMenu.popup()
                                }
                            }
                            TextField {
                                visible: sidebar.renaming === albumRow.modelData.id
                                // Where the row's name is.
                                x: Look.sidebarLabelInset
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - 14
                                controlSize: Design.Small
                                text: albumRow.modelData.name
                                onVisibleChanged: if (visible) { forceActiveFocus(); selectAll(); }
                                onAccepted: {
                                    sidebar.renameAlbum(albumRow.modelData.id, text);
                                    sidebar.renaming = -1;
                                }
                                onActiveFocusChanged: if (!activeFocus && visible) {
                                    sidebar.renameAlbum(albumRow.modelData.id, text);
                                    sidebar.renaming = -1;
                                }
                                Keys.onEscapePressed: sidebar.renaming = -1
                            }
                            DropArea {
                                id: drop
                                anchors.fill: parent
                                keys: ["photos"]
                                onDropped: (event) => {
                                    sidebar.dropped(albumRow.key, event.source.paths);
                                    event.accept();
                                }
                            }
                            Menu {
                                id: albumMenu
                                popupType: T.Popup.Window
                                MenuItem { text: "Rename Album"; onTriggered: sidebar.renaming = albumRow.modelData.id }
                                MenuItem { text: "Delete Album"; onTriggered: sidebar.deleteAlbum(albumRow.modelData.id) }
                            }
                        }
                    }
                }

                Header { id: utilities; text: "Utilities" }
                Column {
                    width: parent.width
                    visible: utilities.expanded
                    Entry { key: "deleted"; symbol: "photos-trash"; text: "Recently Deleted" }
                    Entry { key: "imports"; symbol: "photos-imports"; text: "Imports" }
                }

                Header { id: mediaTypes; text: "Media Types" }
                Column {
                    width: parent.width
                    visible: mediaTypes.expanded
                    Entry { key: "videos"; symbol: "photos-video"; text: "Videos" }
                    Entry { key: "screenshots"; symbol: "photos-screenshot"; text: "Screenshots" }
                    Entry { key: "screenRecordings"; symbol: "photos-recording"; text: "Screen Recordings" }
                    Entry { key: "animated"; symbol: "photos-animated"; text: "Animated" }
                    Entry { key: "raw"; symbol: "photos-raw"; text: "RAW" }
                    Entry { key: "panoramas"; symbol: "photos-panorama"; text: "Panoramas" }
                }
            }
        }
    }
}
