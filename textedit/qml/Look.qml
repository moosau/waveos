pragma Singleton
import QtQuick

// TextEdit's own layout figures, in points (a point is a pixel on WaveOS's screen): the
// window's chrome from a plain text window and a full format bar (460 x 522 at 2x).
// Every colour, font and control comes from WaveOS.Design.
QtObject {
    // The window a document opens in: 537 was measured, as wide as the sample's lines need
    // to break; 600, so that the whole format bar (the list pop-up last) is shown in it.
    readonly property int windowWidth: 600
    readonly property int windowHeight: 285
    readonly property int windowMinimumWidth: 300
    readonly property int windowMinimumHeight: 160
    readonly property int resizeEdge: 4

    // The band at the top, in the window's own colour (no grey of its own): the title row,
    // 30 (a plain document's line under it 30 down), and the format bar under it, the line
    // under both 71 down, its controls (20 tall) centred 52 down.
    readonly property real titleRowHeight: 30
    readonly property real formatRowHeight: 41
    readonly property real formatCentre: 52
    readonly property real formatX: 14.5
    // Between the format bar's controls, and between its groups (the styles; the colours;
    // the font, typeface and size; the alignment; the list and spacing).
    readonly property real formatSpacing: 5
    readonly property real formatGroupSpacing: 11
    // The traffic lights: centred 16 down; the first 9 in and each 23 after the last (14
    // across, 9 between), as every window with a toolbar has them.
    readonly property real controlsX: 9
    readonly property real controlsCentre: 16
    readonly property real controlsSpacing: 9
    // The title follows the lights, as a window with a toolbar sets it: the document's
    // icon 84 in, its name 103 in, bold 15, black at 65% in the window in use.
    readonly property real titleX: 84
    readonly property real titleSize: 15
    readonly property real titleInkActive: 0.65
    readonly property real titleInkInactive: 0.33
    readonly property real proxyIconSize: 16
    readonly property real proxyIconSpacing: 3

    // The format bar's controls: B I U S as one control (67 across, four segments), the two
    // colour wells (20 square), the font and typeface pop-ups (80), the size (51), the
    // alignment (67 again), then the list and spacing pop-ups.
    readonly property real fontPopUpWidth: 80
    readonly property real typefacePopUpWidth: 80
    readonly property real sizeComboWidth: 51
    readonly property real wellWidth: 20
    readonly property real wellSpacing: 5
    readonly property real styleSegmentWidth: 16.75
    readonly property real alignSegmentWidth: 16.75
    readonly property real spacingPopUpWidth: 46
    readonly property real listPopUpWidth: 40

    // The ruler: a line across it 15 down (black at 26 %, as its marks), on which the indents
    // and the tab stops stand, and from which its marks hang, each inch's number to the
    // right of its mark; another line (18 %) at its foot. The text starts 104 down.
    readonly property real rulerLine: 15
    readonly property real rulerFootInk: 0.18
    readonly property real rulerHeight: 32
    readonly property real inch: 72
    readonly property real rulerTickInch: 10
    readonly property real rulerTickHalf: 4
    readonly property real rulerTickQuarter: 3
    readonly property real rulerTickEighth: 2
    readonly property real rulerNumberSize: 10
    readonly property real rulerNumberX: 3
    readonly property real rulerNumberBaseline: 28
    // An indent's triangle, 9 by 6, pointing down at the line; the first line's bar over it, 5
    // down and 2 thick, a stem from it to the line; all half black.
    readonly property real rulerMarkerSize: 9
    readonly property real rulerMarkerHeight: 6
    readonly property real rulerBarTop: 5
    readonly property real rulerBarHeight: 2
    readonly property real rulerMarkerInk: 0.5

    // The text: 5 from each side of the window, as far as the ruler's zero and its right
    // margin; a little room above the first line.
    readonly property real textInset: 5
    readonly property real textTop: 1

    // A new rich document is in Helvetica 12, a plain one in a monospaced 11.
    readonly property string richFontFamily: "Helvetica"
    readonly property int richFontSize: 12
    readonly property string plainFontFamily: "monospace"
    readonly property int plainFontSize: 11

    // The Fonts panel: its controls in the row of the traffic lights, the families in a
    // sidebar floating 8 in from the panel's edges, rows of 26 with a 20 point "Aa" tile,
    // the typefaces beside it in rows of 24.
    readonly property real fontsPanelWidth: 520
    readonly property real fontsPanelHeight: 400
    readonly property real fontsPanelMinimumWidth: 480
    readonly property real fontsPanelMinimumHeight: 240
    readonly property real fontsBarHeight: 36
    readonly property real fontsBarX: 78
    readonly property real fontsCollectionWidth: 112
    readonly property real fontsSearchWidth: 120
    readonly property real fontsMargin: 8
    readonly property real fontsSidebarWidth: 190
    readonly property real fontsSidebarRadius: 12
    readonly property real fontsListInset: 6
    readonly property real fontsSectionHeight: 22
    readonly property real fontsRowInset: 6
    readonly property real fontsRowRadius: 6
    readonly property real fontsFamilyRowHeight: 26
    readonly property real fontsTileSize: 20
    readonly property real fontsStyleRowHeight: 24

    // The Colours panel: the ways of choosing on top, the colour under them, the wheel (176
    // across) or the sliders, and the opacity at the foot.
    readonly property real colorsPanelWidth: 240
    readonly property real colorsPanelHeight: 352
    readonly property real colorsMargin: 12
    readonly property real colorsSpacing: 8
    readonly property real colorsModeWidth: 34
    readonly property real colorsSwatchHeight: 22
    readonly property real colorsWheelSize: 176
    readonly property real colorsRowHeight: 34
    readonly property real colorsFieldWidth: 44

    // Wrap to Page: the room round the pages and between them.
    readonly property real pageSide: 16
    readonly property real pageGap: 12

    // The find bar under the ruler.
    readonly property real findBarHeight: 32

    readonly property var fontSizes: [9, 10, 11, 12, 13, 14, 18, 24, 36, 48, 64, 72, 96, 144, 288]
    readonly property var lineSpacings: [1.0, 1.15, 1.5, 2.0]
    // The list pop-up's kinds of marker, as TextEdit's, by DocumentHandler.listStyle's names.
    readonly property var listStyles: [
        { label: "None", style: "" },
        { label: "•  Bullet", style: "disc" },
        { label: "◦  Hollow Bullet", style: "circle" },
        { label: "▪  Square", style: "square" },
        { label: "1.  2.  3.", style: "decimal." },
        { label: "1)  2)  3)", style: "decimal)" },
        { label: "A.  B.  C.", style: "upper-alpha." },
        { label: "a.  b.  c.", style: "lower-alpha." },
        { label: "I.  II.  III.", style: "upper-roman." },
        { label: "i.  ii.  iii.", style: "lower-roman." }
    ]
    // A menu in a window of its own (the text's context menu): the clear room round its
    // glass for the glass's shadow, as Files's.
    readonly property int menuShadowSide: 26
    readonly property int menuShadowTop: 18
    readonly property int menuShadowBottom: 34
    // The context menu lists this many guesses for a misspelt word at most.
    readonly property int contextGuesses: 6

    // The Spelling and Grammar panel: the word's field over the guesses on the left, the
    // buttons in a column on the right, the language under them.
    readonly property real spellingPanelWidth: 420
    readonly property real spellingPanelHeight: 286
    readonly property real spellingPanelMargin: 16
    readonly property real spellingButtonWidth: 96
    readonly property real spellingButtonSpacing: 8
    readonly property real spellingListTop: 64
    readonly property real spellingListHeight: 128

    // A tab stop on the ruler: a triangle pointing right, 6 by 9, its back at the stop and its
    // foot on the line, as TextEdit's left tab; new documents have one every 28.
    readonly property real tabMarkerWidth: 6
    readonly property real tabMarkerHeight: 9
}
