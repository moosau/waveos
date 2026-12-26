pragma Singleton
import QtQuick
import WaveOS.Design

// Notes' layout figures, measured from the design (at 2 pixels a point): the
// window 1054 by 659 points; the folders on the sidebar's glass at
// the left; the list of notes from 239 to 481, a hairline after it; the editor beyond,
// its text 24 in. Colours not in the design system are Notes' own, measured there: its
// yellow (the folders' symbol and names, the chosen note's row).
QtObject {
    readonly property int windowWidth: 1054
    readonly property int windowHeight: 659
    readonly property int windowMinimumWidth: 760
    readonly property int windowMinimumHeight: 420
    readonly property int resizeEdge: 6

    // The traffic lights, on the sidebar: the first's centre 26 in and 26 down, as the
    // toolbar's.
    readonly property int controlsX: 18
    readonly property real controlsCentre: 26
    readonly property int toolbarCentre: 26

    // ---- the sidebar -------------------------------------------------------------------
    // The glass 8 in from the window's edges, 220 wide; New Folder (its symbol 22 across, its
    // middle 158 in) and the sidebar's button (19.5 across, 204 in) on it at the top right.
    // An account's name (the folders are under "On My Computer") has its middle 22 under the
    // row before it and 26 over its first folder's; a folder's row 32 high, its pill too, its
    // symbol 18.5 across with its middle 33 in and its name 48 in, its count ending 18.5
    // from the glass's right. Places across in a row are from the glass's edge.
    readonly property int sidebarWidth: 236
    readonly property int rowsTop: 52
    readonly property int headerHeight: 32
    readonly property int headerFoot: 3
    readonly property int folderRowHeight: 32
    readonly property real folderSymbol: 18.5
    readonly property real folderSymbolCentre: 25.2
    readonly property int folderNameX: 40
    readonly property real folderCountEnd: 18.5
    // A tag's chip: 26 high, corners of 6, 13-point, its words 8 in; 8 apart, the first 15.5
    // under the middle of "Tags".
    readonly property int chipHeight: 26
    readonly property int chipRadius: 6
    readonly property int chipPadding: 8
    readonly property int chipGap: 8

    // ---- the list ----------------------------------------------------------------------
    // From 238 to 481 (the hairline): "Notes" and its count at the top (13-point bold and
    // 11-point grey, 10 in, their middles 19 and 34 down), the groups' headings 15-point
    // bold (Inter's width for 16-point), 6 in, with a hairline 19.5 under their middles, the first's (72 down) all the way
    // across; rows 56 high and 230 wide with corners of 9, the title 13-point bold, 24.5 in,
    // the date and the start of the text 16 under it, a picture 44 across ending 20 from the
    // hairline.
    readonly property int listWidth: 243
    readonly property int listTitleX: 10
    readonly property int sectionSize: 15
    readonly property int sectionX: 6
    readonly property int sectionRuleEnd: 16
    readonly property int sectionHeight: 54
    readonly property int firstSectionHeight: 49
    // The heading's middle under its section's top, and the hairline.
    readonly property real sectionMiddle: 36.5
    readonly property real firstSectionMiddle: 22
    readonly property real sectionRule: 19
    readonly property int rowHeight: 56
    readonly property int rowRadius: 9
    readonly property int rowInset: 1
    readonly property int rowEnd: 12
    readonly property real rowTextX: 24.5
    readonly property int rowDateGap: 8
    readonly property int thumbEnd: 20
    readonly property int rowTitleSize: 13
    readonly property int rowDetailSize: 13
    readonly property int thumbSize: 44
    readonly property color yellow: "#F7B220"
    readonly property color selectionLight: "#FBE49B"
    readonly property color selectionDark: "#5C4A1C"
    readonly property color selectionInactiveLight: "#E9E9E9"
    readonly property color selectionInactiveDark: "#3A3A3A"

    // ---- the editor --------------------------------------------------------------------
    // Its toolbar: compose on a circle of glass 36 across; Format, Checklist, Table and
    // Attachment together on a capsule, 39.5 apart; Share and More on another; 17 between
    // them; the search button, a circle of glass 36 high, ending 8 from the window's right,
    // which opens into the search field 195 wide (macOS 26/27 Notes). The date at
    // the top, grey (41%) 12-point, its middle 68 down; the text, 13-point in a softer black
    // (69), 24 in from the hairline, from 82 down.
    readonly property int barButton: 36
    readonly property int barSymbol: 18
    readonly property int barX: 9
    readonly property int barGap: 17
    readonly property real barButtonWidth: 33.5
    readonly property int barEnd: 8
    readonly property int searchWidth: 195
    readonly property int dateCentre: 68
    readonly property color dateInk: Tokens.dark ? Qt.rgba(1, 1, 1, 0.41) : Qt.rgba(0, 0, 0, 0.41)
    readonly property color textInk: Tokens.dark ? Tokens.colors.labelsPrimary : "#454545"
    readonly property int textTop: 82
    readonly property int textInset: 24
    readonly property int bodySize: 13

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
}
