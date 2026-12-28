pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSMusic

// Songs, as Music lists them: a table with Title (with the artwork), Artist, Album, Genre,
// Time and Plays; clicking a column's header sorts by it, again the other way. A click
// chooses (⌃ adds, ⇧ extends), a double click plays from there, Return plays the chosen;
// chosen songs drag onto a playlist in the sidebar.
Item {
    id: table

    required property var host
    required property SongModel songs
    property string heading
    property real topInset: Look.gridTop
    // In a playlist: the rows can be dragged up and down.
    property bool reorderable: false
    property Component headerContent: null

    readonly property string playingPath: player.current.path || ""
    // The songs chosen, for the menus.
    readonly property var selection: {
        songs.selectionCount;
        return songs.selectedPaths();
    }
    function selectAll() {
        songs.selectAll();
    }
    readonly property var columns: [
        { key: "title", title: "Title", share: 0.38 },
        { key: "artist", title: "Artist", share: 0.22 },
        { key: "album", title: "Album", share: 0.25 },
        { key: "genre", title: "Genre", share: 0.15 },
        { key: "duration", title: "Time", fixed: 64, right: true },
        { key: "plays", title: "Plays", fixed: 58, right: true }
    ]
    // Time and Plays keep their width; the others share what is left.
    readonly property real flexible: listWidth - 122
    function columnWidth(i) {
        return columns[i].fixed ? columns[i].fixed : columns[i].share * flexible;
    }
    readonly property real listWidth: width - 2 * Look.albumLeft
    readonly property color ink: Tokens.dark ? Look.tintDark : Look.tint

    function columnX(i) {
        let x = 0;
        for (let k = 0; k < i; ++k)
            x += columnWidth(k);
        return x;
    }
    function playFrom(row) {
        player.playSongs(songs.paths(), row, false);
    }

    ListView {
        id: list
        anchors.fill: parent
        model: table.songs
        clip: false
        leftMargin: Look.albumLeft
        rightMargin: Look.albumLeft
        topMargin: table.topInset
        bottomMargin: Look.playerHeight + Look.playerBottom + 30
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: true
        cacheBuffer: 400
        focus: true
        T.ScrollBar.vertical: ScrollBar {}
        headerPositioning: ListView.InlineHeader

        Keys.onReturnPressed: {
            const p = table.songs.selectedPaths();
            if (p.length > 0)
                player.playSongs(p, 0, false);
        }
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_A && (event.modifiers & Qt.ControlModifier)) {
                table.songs.selectAll();
                event.accepted = true;
            }
        }

        header: Column {
            width: table.listWidth
            Text {
                visible: table.heading !== ""
                height: visible ? 46 : 0
                text: table.heading
                color: Tokens.colors.labelsPrimary
                font.pixelSize: Tokens.largeTitleRegular.pixelSize
                font.weight: Font.Bold
                font.family: Tokens.displayFamily
            }
            Loader {
                width: parent.width
                sourceComponent: table.headerContent
            }
            // The columns' headers.
            Item {
                width: parent.width
                height: 28
                Repeater {
                    model: table.columns
                    Item {
                        id: head
                        required property var modelData
                        required property int index
                        readonly property bool sorted: table.songs.sortKey === modelData.key
                        x: table.columnX(index)
                        width: table.columnWidth(index)
                        height: parent.height
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            x: head.modelData.right ? parent.width - width - 14 : (head.index === 0 ? 42 : 0)
                            spacing: 5
                            Text {
                                text: head.modelData.title
                                color: head.sorted ? Tokens.colors.labelsPrimary : Tokens.colors.labelsSecondary
                                font.pixelSize: Tokens.calloutRegular.pixelSize
                                font.weight: head.sorted ? Font.DemiBold : Font.Medium
                            }
                            // The column sorted by has a chevron, up or down.
                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: head.sorted
                                name: table.songs.ascending ? "chevronUp" : "chevronDown"
                                size: 9
                                color: Tokens.colors.labelsSecondary
                            }
                        }
                        ActionArea {
                            label: head.modelData.title
                            onClicked: table.songs.sortBy(head.modelData.key)
                        }
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)
                }
            }
        }

        delegate: Item {
            id: rowItem
            required property int index
            required property string path
            required property string title
            required property string artist
            required property string album
            required property string genre
            required property string durationText
            required property string art
            required property int plays
            required property bool selected
            required property bool favourite
            required property int position
            readonly property bool playing: path === table.playingPath

            width: table.listWidth
            height: 40

            HoverHandler { id: hover }
            Rectangle {
                x: -8
                width: parent.width + 16
                height: parent.height
                radius: 7
                visible: rowItem.selected || hover.hovered || rowItem.index % 2 === 1
                color: rowItem.selected ? (Tokens.dark ? Qt.rgba(table.ink.r, table.ink.g, table.ink.b, 0.35) : Qt.rgba(table.ink.r, table.ink.g, table.ink.b, 0.16))
                     : hover.hovered ? (Tokens.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05))
                     : (Tokens.dark ? Qt.rgba(1, 1, 1, 0.025) : Qt.rgba(0, 0, 0, 0.022))
            }
            // A line where a dragged row would go.
            Rectangle {
                visible: dropHere.containsDrag && table.reorderable
                y: -1
                width: parent.width
                height: 2
                color: table.ink
            }
            Artwork {
                x: 0
                anchors.verticalCenter: parent.verticalCenter
                width: 30
                height: 30
                radius: 4
                source: rowItem.art
                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    visible: rowItem.playing
                    color: Qt.rgba(0, 0, 0, 0.45)
                    SymbolIcon {
                        anchors.centerIn: parent
                        size: 13
                        source: Look.sym("volume-high")
                        color: "white"
                    }
                }
            }
            Repeater {
                model: table.columns
                Text {
                    required property var modelData
                    required property int index
                    x: table.columnX(index) + (index === 0 ? 42 : 0)
                    width: table.columnWidth(index) - (index === 0 ? 42 : 0) - 14
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: modelData.right ? Text.AlignRight : Text.AlignLeft
                    text: {
                        switch (modelData.key) {
                        case "title": return rowItem.title;
                        case "artist": return rowItem.artist;
                        case "album": return rowItem.album;
                        case "genre": return rowItem.genre;
                        case "duration": return rowItem.durationText;
                        case "plays": return rowItem.plays > 0 ? rowItem.plays : "";
                        }
                        return "";
                    }
                    elide: Text.ElideRight
                    color: index === 0 ? (rowItem.playing ? table.ink : Tokens.colors.labelsPrimary) : Tokens.colors.labelsSecondary
                    font.pixelSize: WindowMetrics.body
                    font.weight: index === 0 ? Font.Medium : Font.Normal
                    font.features: { "tnum": 1 }
                }
            }

            // What a drag carries.
            Item {
                id: carried
                property var paths: []
                property var positions: []
                width: carriedLabel.implicitWidth + 24
                height: 28
                visible: Drag.active
                Drag.keys: table.reorderable ? ["songs", "rows"] : ["songs"]
                Drag.hotSpot.x: 10
                Drag.hotSpot.y: 14
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: Tokens.colors.windowBackground
                    border.color: Qt.rgba(0, 0, 0, 0.2)
                }
                Text {
                    id: carriedLabel
                    anchors.centerIn: parent
                    text: carried.paths.length === 1 ? rowItem.title : carried.paths.length + " songs"
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: WindowMetrics.body
                }
            }
            DropArea {
                id: dropHere
                anchors.fill: parent
                keys: ["rows"]
                enabled: table.reorderable
                onDropped: (event) => {
                    table.host.moveInPlaylist(event.source.positions, rowItem.position);
                    event.accept();
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // A drag carries the songs; the list does not scroll under it.
                preventStealing: true
                onCanceled: {
                    carried.Drag.active = false;
                    dragging = false;
                }
                property point start
                property bool dragging: false
                onPressed: (event) => {
                    list.forceActiveFocus();
                    start = Qt.point(event.x, event.y);
                    dragging = false;
                    if (event.button === Qt.RightButton) {
                        if (!rowItem.selected)
                            table.songs.select(rowItem.index, 0);
                        table.host.songMenu(table.songs.selectedPaths(), table.reorderable ? 1 : -1);
                        return;
                    }
                    if (!rowItem.selected || (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                        table.songs.select(rowItem.index, event.modifiers);
                }
                onPositionChanged: (event) => {
                    if (!pressed || pressedButtons !== Qt.LeftButton)
                        return;
                    if (!dragging && Math.abs(event.x - start.x) + Math.abs(event.y - start.y) > 6) {
                        dragging = true;
                        carried.paths = table.songs.selectedPaths();
                        carried.positions = table.songs.selectedPositions();
                        carried.Drag.active = true;
                    }
                    if (dragging) {
                        carried.x = event.x - 10;
                        carried.y = event.y - 14;
                    }
                }
                onReleased: (event) => {
                    if (dragging) {
                        carried.Drag.drop();
                        carried.Drag.active = false;
                        carried.x = 0;
                        carried.y = 0;
                    } else if (event.button === Qt.LeftButton && !(event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                        table.songs.select(rowItem.index, 0);
                    dragging = false;
                }
                onDoubleClicked: (event) => {
                    if (event.button === Qt.LeftButton)
                        table.playFrom(rowItem.index);
                }
            }
        }

        footer: Text {
            topPadding: 14
            text: table.songs.count > 0 ? table.songs.summary : ""
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.body
        }
    }

    // Nothing here.
    Text {
        anchors.centerIn: parent
        visible: table.songs.count === 0 && !library.scanning
        text: table.songs.search !== "" ? "No Results" : "No Songs"
        color: Tokens.colors.labelsSecondary
        font.pixelSize: 20
        font.weight: Font.Bold
    }
}
