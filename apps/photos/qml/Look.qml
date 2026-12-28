pragma Singleton
import QtQuick
import WaveOS.Design

// Photos' own layout figures, in points (a window 1198 points wide at 2x): every colour,
// font and control is WaveOS.Design's.
QtObject {
    // The window, a little smaller than 1198 points so it fits a 1440 x 900 screen with the bar.
    readonly property int windowWidth: 1200
    readonly property int windowHeight: 720
    readonly property int windowMinimumWidth: 640
    readonly property int windowMinimumHeight: 420
    readonly property int resizeEdge: 6

    // The sidebar's glass ends 214.5 points in (8 of the kit's margin, then 206.5 of glass).
    readonly property int sidebarWidth: 216
    // The toolbar: its controls' middles 24 points under the window's top, on the kit's XL
    // glass (36 tall); the title 13 points after the sidebar, the controls 8 from the right.
    readonly property int toolbarHeight: WindowMetrics.toolbarHeight
    readonly property real toolbarCentre: WindowMetrics.toolbarCenter
    readonly property int titleGap: 13
    readonly property int toolbarEnd: 8
    readonly property int toolbarSpacing: 10
    // Between the groups at its end: 18 to 25 in the design, 22 here; as little as 10 where the
    // content is narrower than this.
    readonly property int groupSpacing: 22
    readonly property int groupSpacingFrom: 900
    // Years, Months and All Photos, on one capsule.
    readonly property int viewsWidth: 260
    // The title: 13 point bold, (76, 76, 76) on white, over what it spans in 11 point.
    readonly property int titleSize: WindowMetrics.body
    readonly property int subtitleSize: WindowMetrics.caption
    readonly property real titleInk: 0.7
    // What scrolls under the toolbar is blurred and fades into the window, this deep.
    readonly property int edgeDepth: 64

    // The sidebar's rows: a symbol's middle 46 in from the window's edge and a name's start 63
    // (here from the glass's, 8 in), 9 more than other sidebars', and 2 more over the first.
    readonly property int sidebarSymbolCentre: 38
    readonly property int sidebarLabelInset: 55
    readonly property int sidebarTop: 2

    // The grid: its pictures start 17 after the sidebar's glass (9 after the content's edge)
    // and end 17 before the window's; at five a row each cell is 193.5 apart with 17 between
    // the pictures (8.8 % of the cell). A picture's corners are 6 round.
    readonly property int gridLeft: 9
    readonly property int gridRight: 17
    readonly property int gridCorner: 6
    readonly property int gridTop: 58
    readonly property real gridGapRatio: 0.088
    // How many a row, from zoomed in to zoomed out (View > Zoom In / Zoom Out).
    readonly property var zoomColumns: [1, 2, 3, 4, 5, 7, 9, 13, 21]
    readonly property int defaultZoom: 4
    // From seven a row the pictures are cropped square, with hairline gaps.
    readonly property int squareFrom: 7
    readonly property int squareGap: 2

    // Years' and Months' cards.
    readonly property int cardRadius: 14
    readonly property int cardGap: 18
    readonly property int yearCardWidth: 440
    readonly property int monthCardWidth: 340
    readonly property int cardTitleSize: 26
    readonly property int cardSubtitleSize: WindowMetrics.body

    // The viewer.
    readonly property int arrowSize: 36
    readonly property int infoWidth: 290

    // The editor's panel at the right.
    readonly property int editPanelWidth: 270

    // The count on what a drag carries: WaveOS's badge red.
    readonly property color badgeRed: "#FF3B30"

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
    function duration(ms) {
        const s = Math.round(ms / 1000);
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), r = s % 60;
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }
}
