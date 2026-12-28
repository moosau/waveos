import QtQuick
import WaveOS.Design
import WaveOSMusic

// One song in an album's or a playlist's list, as Music draws them: its number (or, for a
// playlist, its artwork), its name and, where it differs, its artist, its time, and More;
// a hairline under it from the name on. The song playing has a speaker in Music's red in
// place of its number. A click chooses it, a double click plays it, and dragged it goes
// onto a playlist in the sidebar.
Item {
    id: row

    property var song: ({})
    property int number: 0
    property bool showArtist: false
    property bool showArtwork: false
    property bool playing: false
    property bool selected: false
    property var dragPaths: []

    signal choose(int modifiers)
    signal activated()
    signal menuRequested()

    height: Look.trackHeight

    readonly property color ink: Tokens.dark ? Look.tintDark : Look.tint
    readonly property real textX: showArtwork ? 52 : Look.trackTitleX

    HoverHandler { id: hover }

    // Chosen: a rounded band of Music's red; the pointer over it: a faint grey one.
    Rectangle {
        x: -8
        width: parent.width + 16
        height: parent.height - 2
        y: 1
        radius: 8
        visible: row.selected || hover.hovered
        color: row.selected ? (Tokens.dark ? Qt.rgba(row.ink.r, row.ink.g, row.ink.b, 0.35) : Qt.rgba(row.ink.r, row.ink.g, row.ink.b, 0.16))
                            : (Tokens.dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.035))
    }

    Text {
        visible: !row.showArtwork && !row.playing
        x: Look.trackNumberX - width / 2
        anchors.verticalCenter: parent.verticalCenter
        text: row.number > 0 ? row.number : ""
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.trackFontSize
        font.features: { "tnum": 1 }
    }
    SymbolIcon {
        visible: row.playing && !row.showArtwork
        x: Look.trackNumberX - width / 2
        anchors.verticalCenter: parent.verticalCenter
        size: 15
        source: Look.sym("volume-high")
        color: row.ink
    }
    Artwork {
        visible: row.showArtwork
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 36
        radius: 4
        source: row.showArtwork ? (row.song.art || "") : ""
        Rectangle {
            anchors.fill: parent
            visible: row.playing
            radius: 4
            color: Qt.rgba(0, 0, 0, 0.45)
            SymbolIcon {
                anchors.centerIn: parent
                size: 15
                source: Look.sym("volume-high")
                color: "white"
            }
        }
    }

    Column {
        x: row.textX
        anchors.verticalCenter: parent.verticalCenter
        width: duration.x - x - 16
        Text {
            width: parent.width
            text: row.song.title || ""
            elide: Text.ElideRight
            color: row.playing ? row.ink : Tokens.colors.labelsPrimary
            font.pixelSize: row.showArtwork ? 13 : Look.trackFontSize
            font.weight: row.showArtwork ? Font.Medium : Font.Normal
        }
        Text {
            visible: row.showArtist || row.showArtwork
            width: parent.width
            text: row.showArtwork ? (row.song.artist || "") + (row.song.album ? " — " + row.song.album : "") : (row.song.artist || "")
            elide: Text.ElideRight
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.calloutRegular.pixelSize
        }
    }
    Text {
        id: duration
        anchors.right: parent.right
        anchors.rightMargin: Look.trackTimeEnd
        anchors.verticalCenter: parent.verticalCenter
        text: row.song.durationText || ""
        color: Tokens.colors.labelsSecondary
        font.pixelSize: Look.trackFontSize
        font.features: { "tnum": 1 }
    }
    SymbolIcon {
        id: more
        x: parent.width - Look.trackMoreCentre - width / 2
        anchors.verticalCenter: parent.verticalCenter
        size: 19
        source: Look.sym("music-more")
        // Always there, grey as the time is, as in Music's own list.
        color: Tokens.colors.labelsSecondary
    }

    Rectangle {
        x: row.textX
        anchors.bottom: parent.bottom
        width: parent.width - x
        height: 1
        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)
    }

    // What a drag carries.
    Item {
        id: carried
        property var paths: []
        width: label.implicitWidth + 24
        height: 28
        visible: Drag.active
        Drag.keys: ["songs"]
        Drag.hotSpot.x: 10
        Drag.hotSpot.y: 14
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Tokens.colors.windowBackground
            border.color: Qt.rgba(0, 0, 0, 0.2)
        }
        Text {
            id: label
            anchors.centerIn: parent
            text: carried.paths.length === 1 ? (row.song.title || "") : carried.paths.length + " songs"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: WindowMetrics.body
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        // A drag carries the song; the list does not scroll under it.
        preventStealing: true
        onCanceled: {
            carried.Drag.active = false;
            dragging = false;
        }
        property point start
        property bool dragging: false
        onPressed: (event) => {
            start = Qt.point(event.x, event.y);
            dragging = false;
            if (event.button === Qt.RightButton) {
                row.menuRequested();
                return;
            }
            if (!row.selected || (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                row.choose(event.modifiers);
        }
        onPositionChanged: (event) => {
            if (!pressed || pressedButtons !== Qt.LeftButton)
                return;
            if (!dragging && Math.abs(event.x - start.x) + Math.abs(event.y - start.y) > 6) {
                dragging = true;
                carried.paths = row.dragPaths;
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
                row.choose(0);
            dragging = false;
        }
        onDoubleClicked: (event) => {
            if (event.button === Qt.LeftButton)
                row.activated();
        }
    }
    ActionArea {
        label: qsTr("Song options")
        anchors.fill: more
        anchors.margins: -8
        onClicked: row.menuRequested()
    }
}
