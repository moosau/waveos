pragma Singleton
import QtQuick
import WaveOS.Design

// Passwords' own layout: the sizes and places of things that are Passwords'. Every number
// here was measured from the design
// unless it says otherwise. Every font and control, and every colour not written here,
// comes from the design system (WaveOS.Design).
QtObject {
    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }

    // ---- the window --------------------------------------------------------------------

    // The design's window is 900 x 530; WaveOS opens it a little larger, for the lists.
    readonly property int windowWidth: 900
    readonly property int windowHeight: 530
    readonly property int windowMinimumWidth: 760
    readonly property int windowMinimumHeight: 440
    readonly property int resizeEdge: 6

    // The traffic lights' middle 25.5 under the window's top, the first's left edge 19 in,
    // on the sidebar's glass; the sidebar button's middle 208 in, at the same height.
    readonly property int controlsX: WindowMetrics.controlsInset
    readonly property real controlsCentre: WindowMetrics.toolbarCenter
    readonly property real sidebarButtonCentre: 208
    readonly property real sidebarSymbol: 19.5

    // ---- the sidebar -------------------------------------------------------------------

    // The glass ends 232 from the window's left (224 wide, the kit's 8 in from the edges).
    readonly property int sidebarRight: 232

    // The tiles: two columns of 97 x 60, 8 apart both ways, the first 19 in from the
    // window's left and 56 under its top, with corners of 18. Each has its symbol on a disc
    // of 24 whose middle is 21 in and 20 down, the count at the top right 8.5 in, and the
    // name at the bottom left 8.5 in, its baseline 11 above the tile's foot, both 13-point
    // regular ("Passkeys" is 54.5 long there; Inter's is 58 at 13 and 63 at 14).
    readonly property real tilesX: 19
    readonly property real tilesTop: 56
    readonly property real tileWidth: 97
    readonly property real tileHeight: 60
    readonly property real tileGapX: 8
    readonly property real tileGapY: 8
    readonly property real tileRadius: 18
    readonly property real tileDisc: 24
    readonly property real tileDiscX: 21
    readonly property real tileDiscY: 20
    readonly property real tileSymbol: 18
    readonly property real tileTextInset: 8.5
    readonly property real tileCountInset: 8.5
    readonly property real tileNameBottom: 11
    readonly property int tileFontSize: WindowMetrics.body
    // The tiles are white on the glass (255 on 249); in Dark, white at 8% (WaveOS's).
    readonly property color tileLight: Qt.rgba(1, 1, 1, 1)
    readonly property color tileDark: Qt.rgba(1, 1, 1, 0.08)
    // The tiles' colours, measured with the picture's colour profile read: Wi-Fi 77, 179, 222;
    // Codes 245, 194, 0; Security 142, 142, 147; Deleted 246, 145, 30. All is the accent's
    // blue.
    readonly property color wifiColor: Qt.rgba(77 / 255, 179 / 255, 222 / 255, 1)
    readonly property color codesColor: Qt.rgba(245 / 255, 194 / 255, 0, 1)
    readonly property color securityColor: Qt.rgba(142 / 255, 142 / 255, 147 / 255, 1)
    readonly property color deletedColor: Qt.rgba(246 / 255, 145 / 255, 30 / 255, 1)

    // ---- the list ----------------------------------------------------------------------

    // From the sidebar's glass to the line before the detail, 262 wide; the title ("All",
    // 15-point bold, and its count under it) 20 in; Sort and Add on one capsule of glass
    // 73 x 36, 8 under the top, its right 10.5 before the line.
    readonly property int listWidth: 262
    readonly property int titleX: 20
    readonly property real titleCentre: WindowMetrics.toolbarCenter
    readonly property real barTop: 8
    readonly property real barEnd: 10.5
    // The rows: 56 high, 10 in from each side, corners of 9, the first 62 under the top;
    // the letter tile 30 across with corners of 7, 10 in; the name 54 in from the row's
    // left, 13-point bold, the user name under it. The row chosen is the selection's blue,
    // deeper than the accent (0, 100, 225, where the tile chosen is 0, 112, 245).
    readonly property real rowsTop: 62
    readonly property real rowHeight: 56
    readonly property real rowInset: 10
    readonly property real rowRadius: 9
    readonly property real rowIcon: 30
    readonly property real rowIconInset: 10
    readonly property real rowTextX: 53.5
    readonly property color rowChosen: Qt.darker(Tokens.colors.accent, Tokens.dark ? 1.25 : 1.16)
    // The letter tile's grey, 142, 142, 147; its letter, light, has capitals 17 high on a
    // tile of 30 and 34 on one of 60.
    readonly property color monogramColor: Qt.rgba(142 / 255, 142 / 255, 147 / 255, 1)
    readonly property real monogramLetter: 0.79

    // ---- the detail --------------------------------------------------------------------

    // Edit on a capsule of glass 40.5 wide and the search field 280 wide, both 36 high,
    // 8 apart, the field's right 8 in from the window's.
    readonly property real searchWidth: 280
    readonly property real searchEnd: 8
    readonly property real buttonGap: 8
    // The card: 20 in from the line, 20 from the window's right, 55 under its top,
    // corners of 12, 10 between two, a grey of 247 on white (black at 3%; in Dark white at 5%, WaveOS's).
    readonly property real cardLeft: 20
    readonly property real cardRight: 20
    readonly property real cardTop: 55
    readonly property real cardRadius: 12
    readonly property real cardGap: 10
    readonly property color cardLight: Qt.rgba(0, 0, 0, 0.031)
    readonly property color cardDark: Qt.rgba(1, 1, 1, 0.05)
    // In it: the letter tile 60 across with corners of 13, 26 under the card's top; the
    // name 22-point bold with its middle 106 under the top; the first line 135 under
    // it; then rows 37 high, their labels 10 in and their values 10 from the right,
    // 13-point.
    readonly property real heroIcon: 60
    readonly property real heroIconRadius: 13
    readonly property real heroIconTop: 26
    readonly property real heroTitleCentre: 106
    readonly property real heroBottom: 135
    readonly property real detailRowHeight: 37
    readonly property real detailInsetLeft: 10
    readonly property real detailInsetRight: 10
    // The lines between the rows, 235 on the card's 247, and the one before the detail, 230 on
    // white: how much of the design system's line each is. Dark is WaveOS's.
    readonly property real rowLine: Tokens.dark ? 0.6 : 0.22
    readonly property real columnLine: Tokens.dark ? 0.6 : 0.45
    // A password not shown: dots 6 across, 8 apart (Inter's at 8 point).
    readonly property int dotSize: 8
    readonly property real dotSpacing: 0.7
    // The security card: the shield, 21 wide, its middle 27.5 in, the words 57 in, the
    // title 13-point bold, what it says 6 under it in 12-point, its lines 15 apart; 14
    // above and below.
    readonly property real issueSymbolCentre: 27.5
    readonly property real issueSymbol: 32
    readonly property real issueTextX: 57
    readonly property int issueGap: 6
    readonly property int issueLine: 15
    readonly property int issuePadding: 14

    // ---- the lock --------------------------------------------------------------------

    // The app's icon while it is locked: its corners are the icons' (22.5% of the side).
    readonly property int lockIcon: 96
    readonly property real lockIconRadius: 21.6

    // Passwords locks itself after this long unused.
    readonly property int lockAfter: 10 * 60 * 1000
}
