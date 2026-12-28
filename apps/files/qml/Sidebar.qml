pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSFiles

// Files's sidebar: the design system's sidebar panel (its Liquid Wave inside the
// window's edge), with Recents at the top, then Favorites (Applications, Desktop,
// Documents and Downloads), Locations (the home folder, this computer's disk, disks
// plugged in, the network, the Trash) and Tags, as WaveOS's Files lists them. The
// traffic lights are the window's, laid over the panel's top.
SidebarPanel {
    id: sidebar

    required property string location
    signal navigate(string url)

    showsControls: false

    // A section's heading: Files's (11 bold, grey; fainter in a window not in use), its
    // disclosure shown while the pointer is over it. The design system's heading is
    // Files's, measured (Tokens.sidebarLooks["medium.header"]): 32 tall, its text 16 in
    // with its middle 23.5 down.
    component Header: SidebarSectionHeader {
        id: header
        property string title
        text: title
        showsDisclosure: hover.hovered || visualFocus || !expanded
        HoverHandler { id: hover }
    }

    function choose(url) {
        sidebar.navigate(url);
    }

    // The room above the rows, where the traffic lights are: the rows start under the
    // toolbar's height.
    Item {
        width: parent.width
        height: Look.sidebarTop - sidebar.look.margin - sidebar.look.padding[0]
        WindowMover {
            anchors.fill: parent
        }
    }

    Flickable {
        id: list
        width: parent.width
        height: sidebar.height - Look.sidebarTop - sidebar.look.margin - Look.sidebarBottom
        contentHeight: rows.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: ScrollBar {}

        Column {
            id: rows
            width: list.width

            SidebarRow {
                width: rows.width
                location: sidebar.location
                label: "Recents"
                symbol: "clock"
                url: "recents:/"
                acceptsDrops: false
                onPicked: sidebar.choose(url)
            }

            Header {
                id: favorites
                width: rows.width
                title: "Favorites"
            }
            Column {
                width: rows.width
                visible: favorites.expanded

                SidebarRow {
                    width: rows.width
                    location: sidebar.location
                    label: "Applications"
                    symbol: "applications"
                    url: "applications:/"
                    acceptsDrops: false
                    onPicked: sidebar.choose(url)
                }
                Repeater {
                    model: [
                        { title: "Desktop", which: "desktop", symbol: "desktop" },
                        { title: "Documents", which: "documents", symbol: "doc" },
                        { title: "Downloads", which: "downloads", symbol: "download" },
                        { title: "Pictures", which: "pictures", symbol: "pictures" },
                        { title: "Music", which: "music", symbol: "music" },
                        { title: "Videos", which: "movies", symbol: "videos" },
                    ]
                    SidebarRow {
                        required property var modelData
                        width: rows.width
                        location: sidebar.location
                        label: modelData.title
                        symbol: modelData.symbol
                        url: FileOps.standardUrl(modelData.which)
                        onPicked: sidebar.choose(url)
                    }
                }
            }

            Header {
                id: locations
                width: rows.width
                title: "Locations"
            }
            Column {
                width: rows.width
                visible: locations.expanded

                Repeater {
                    model: Places.locations
                    SidebarRow {
                        required property var modelData
                        width: rows.width
                        location: sidebar.location
                        label: modelData.title
                        symbol: modelData.symbol
                        url: modelData.url
                        ejectable: modelData.ejectable
                        acceptsDrops: (modelData.url.startsWith("file:") || modelData.url.startsWith("trash:")) && !modelData.setupNeeded
                        onPicked: {
                            if (modelData.index >= 0)
                                Places.open(modelData.index);
                            else
                                sidebar.choose(modelData.url);
                        }
                        onEjectClicked: Places.eject(modelData.index)
                    }
                }
            }

            Header {
                id: tags
                width: rows.width
                title: "Tags"
            }
            Column {
                width: rows.width
                visible: tags.expanded

                Repeater {
                    model: Look.tags
                    SidebarRow {
                        required property var modelData
                        width: rows.width
                        location: sidebar.location
                        label: modelData.name
                        tagColor: modelData.color
                        url: "tags:/" + modelData.name
                        acceptsDrops: false
                        onPicked: sidebar.choose(url)
                    }
                }
                SidebarRow {
                    width: rows.width
                    location: sidebar.location
                    label: "All Tags…"
                    symbol: "alltags"
                    url: "tags:/"
                    acceptsDrops: false
                    onPicked: sidebar.choose(url)
                }
            }
        }
    }
}
