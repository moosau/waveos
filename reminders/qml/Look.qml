pragma Singleton
import QtQuick
import WaveOS.Design

// Reminders' own layout. Measured from the design: a list of 13 reminders open, one with
// its inspector. Every colour, font and control comes from the design system; the
// smart lists' colours are Reminders' own.
QtObject {
    // 588 x 644 in the design (its inspector outside it); it can be made larger or smaller.
    readonly property int windowWidth: 700
    readonly property int windowHeight: 644
    readonly property int windowMinimumWidth: 560
    readonly property int windowMinimumHeight: 420
    readonly property int resizeEdge: 6
    readonly property int controlsX: 18
    readonly property real controlsCentre: 26

    // ---- the sidebar -------------------------------------------------------------------

    // The glass ends 228 from the window's left. On it at the top, Add List (a list with a
    // plus, 19 x 17) with its middle 159.5 in and 27 down, and the sidebar button, 19.5
    // across, 204 in and 26 down.
    readonly property int sidebarRight: 228
    readonly property real addListCentre: 159.5
    readonly property real addListY: 27
    readonly property int addListSymbol: 20
    readonly property real sidebarButtonCentre: 204
    readonly property real sidebarSymbol: 19.5
    // The list of lists starts here in the sidebar's room, 18 under the window's top.
    readonly property int listTop: 34
    // The smart lists: tiles 94 x 60 in two columns 6 apart, the first 22 in and 55 down,
    // rows 66 apart; corners of 11. On each, its symbol, white (18 across), its middle 20 in
    // and 20 down; its count at the top right in 17-point bold white, its middle 20 down and
    // its end 11 in; its name, 10 in, its middle 45 down, 13-point semibold white. Places
    // across are from the glass's edge, 8 in from the window's.
    readonly property int tilesX: 14
    readonly property int tilesTop: 55
    readonly property int tileWidth: 94
    readonly property int tileHeight: 60
    readonly property int tileGap: 6
    readonly property int tilePitch: 66
    readonly property int tileRadius: 11
    readonly property int tileInset: 10
    readonly property int tileSymbol: 22
    readonly property int tileSymbolCentre: 20
    readonly property int tileCountSize: 17
    readonly property int tileCountEnd: 11
    readonly property int tileNameSize: 13
    readonly property int tileNameCentre: 45
    // "My Lists" has its middle 33 under the last row of tiles (43 under the last list
    // before it) and 28 over the first list's, 22 in; the lists 36 apart, the chosen one's pill as
    // high; each one's circle of its colour (24 across, a list's symbol white in it) with its
    // middle 30 in, its name 50.5 in (13-point) and its count, grey, ending 24.5 from the
    // glass's right.
    readonly property int headerX: 22
    readonly property int headerHeight: 43
    readonly property int laterHeaderHeight: 35
    readonly property int headerFoot: 3
    readonly property int listPitch: 36
    readonly property int listIcon: 24
    readonly property real listIconCentre: 30
    readonly property real listNameX: 50.5
    readonly property real listCountEnd: 24.5
    readonly property int listNameSize: 13

    // ---- the list --------------------------------------------------------------------

    // The list's name in its colour, 34-point bold, 17 after the sidebar's glass, its
    // middle 73 down; its count, the same size in medium, ending 16 from the window's right.
    // "N Completed • Clear" in 13-point grey (Clear and Show in the accent) 46 under it; a
    // hairline 16 under that. A reminder: its circle (16.5 across, a ring of grey, filled
    // with the list's colour once done) with its middle 26 after the glass; its title 45.5
    // after it, 13-point; its notes 16 under that in 12-point grey; rows 32 apart, one with
    // notes 49 high, with no line between them; the chosen one on grey from the sidebar to
    // the window's edge, its info button a ring 16.5 across
    // (Glyph draws it in a square of 19) with its middle 23.5 from that edge.
    readonly property int titleX: 17
    readonly property real titleCentre: 73
    readonly property int titleSize: 34
    // As close as the design: a 185-wide title.
    readonly property real titleSpacing: -0.9
    readonly property int listEnd: 16
    readonly property real completedLine: 119.5
    readonly property int ruleY: 136
    readonly property real circleCentre: 26
    readonly property real circle: 16.5
    readonly property real textX: 45.5
    readonly property int rowHeight: 32
    readonly property int rowPadding: 8
    readonly property int reminderSize: 13
    readonly property int noteSize: 12
    readonly property real infoSize: 19
    readonly property real infoEnd: 14

    // ---- the toolbar -------------------------------------------------------------------

    // The view's options and New Reminder, 38 apart on one capsule of glass 36 high, the
    // plus's middle 18 from its end; Search, a circle of glass 36 across, 9 after it and 7
    // from the window's right; their middles 26 down.
    readonly property int glassButton: 36
    readonly property real barCentre: 26
    readonly property int barGap: 9
    readonly property int barEnd: 7

    // The smart lists' tiles, each from its paler top to its foot, measured there; in Dark
    // they are WaveOS's.
    readonly property var tiles: Tokens.dark
        ? ({ today: ["#3F81E9", "#366EC8"], scheduled: ["#E7615B", "#C6534E"], all: ["#5B5B5F", "#4E4E51"],
             flagged: ["#E99738", "#C88230"], completed: ["#77777C", "#66666A"] })
        : ({ today: ["#8CB2E8", "#76A3E3"], scheduled: ["#E29491", "#DC7E7B"], all: ["#6F7071", "#585A5B"],
             flagged: ["#EBBF96", "#E7B485"], completed: ["#979DA1", "#858B91"] })
    // Their names over their reminders, in the system's blue, red, orange and grey.
    readonly property color today: Tokens.dark ? "#0a84ff" : "#007aff"
    readonly property color scheduled: Tokens.dark ? "#ff453a" : "#ff3b30"
    readonly property color flagged: Tokens.dark ? "#ff9f0a" : "#ff9500"
    readonly property color completed: Tokens.dark ? "#98989d" : "#8e8e93"

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
    function hairline() {
        return Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1);
    }
}
