pragma Singleton
import QtQuick
import WaveOS.Design

// The Store's own layout: the sizes and places of things that are the Store's. Every
// number here is in points, measured at 2x, unless it says otherwise. Every colour, font
// and control comes from the design system (WaveOS.Design); the few colours here are the
// Store's own.
QtObject {
    // ---- the window --------------------------------------------------------------------

    // Measured from the design: 1180 x 725, its corners the
    // kit's window radius (26). It can be made larger or smaller; the pages fill it.
    readonly property int windowWidth: 1180
    readonly property int windowHeight: 725
    readonly property int windowMinimumWidth: 900
    readonly property int windowMinimumHeight: 560
    readonly property int resizeEdge: 6

    // Measured from the design: their middle 26 under the
    // window's top, the first 19 in from its left, on the sidebar's glass.
    readonly property int controlsX: WindowMetrics.controlsInset
    readonly property real controlsCentre: WindowMetrics.toolbarCenter

    // ---- the sidebar -------------------------------------------------------------------

    // Measured from the design: it ends 228 from the window's
    // left and is 220 wide, 8 in from the window's other edges (the kit's margin).
    readonly property int sidebarRight: 228

    // Measured from the design: 60 under the window's
    // top, 28 high, 10 in from the glass's sides, with round ends and no border, filled
    // with the kit's secondary fill; the magnifying glass and "Search" grey, 13-point.
    readonly property int searchTop: 60
    readonly property int searchHeight: 28
    readonly property int searchInset: 10
    readonly property int searchSize: Design.Large
    // The magnifying glass's middle 20 in from the field's left, the words 38 in, the clear
    // button's middle 18 in from its right. In WaveOS's Store: the glass's middle 16 in,
    // the words 32 in.
    readonly property real searchGlyphCentre: 16
    readonly property int searchTextX: 32

    // Measured from the design: a menu under the
    // field, 2 below it and 31 wider than it on the right, each suggestion 22
    // high with the magnifying glass 15 in and the words 36 in, 13-point.
    readonly property int suggestionsGap: 2
    readonly property int suggestionsExtra: 31
    readonly property int suggestionHeight: 22
    readonly property int suggestionGlyphX: 15
    readonly property int suggestionTextX: 36
    readonly property int suggestionsPadding: 6
    // Measured from the design: corners of 10, a pale blue-grey
    // with a faint edge;
    // in the dark appearance WaveOS's dark grey.
    readonly property int suggestionsRadius: 10
    readonly property color suggestionsLight: Qt.rgba(226 / 255, 230 / 255, 232 / 255, 1)
    readonly property color suggestionsDark: Qt.rgba(44 / 255, 44 / 255, 46 / 255, 1)

    // Measured from the design: 36
    // apart, the first one's top 106 under the window's top; the chosen one on a pill 200 x
    // 36 (10 in from the glass), its symbol and name in the accent. The symbol, 18.5 across
    // (WaveOS's symbols are drawn inside a square a quarter bigger, so 24), has its middle
    // 29.5 in from the glass and the name starts 48 in, in 13-point regular. The pill and
    // the count are SidebarItem's.
    readonly property int rowsTop: 106
    readonly property int rowHeight: 36
    readonly property real rowSymbolCentre: 29.5
    readonly property int rowSymbolSize: 24
    readonly property real rowTextX: 48
    // Updates' count ends 28 in from the glass's right.
    readonly property int badgeEnd: 28

    // Measured from the design: a circle 36
    // across, 18 in from the glass, its middle 36 above the glass's foot; the name 62 in,
    // in 14-point semibold. WaveOS shows the account signed in to the computer there.
    readonly property int accountPicture: 36
    readonly property int accountInset: 18
    readonly property int accountCentre: 36
    readonly property int accountTextX: 62
    readonly property int accountFontSize: 14

    // ---- a page ------------------------------------------------------------------------

    // Measured from the design: the page is 40 from the sidebar's
    // glass and 40 from the window's right edge (872 wide in a window 1180 wide); its name
    // in 34-point bold, its baseline 92.5 under the window's top, 2 in.
    readonly property int pageMargin: 40
    readonly property real titleBaseline: 92.5
    readonly property int titleSize: 34
    // Drawn in Inter Display's bold at 33, measured from the design: "Updates" is 126.5 by 30.5 there and 126 by 31 here; at 34 it
    // comes out 3% wider and 1.5 taller.
    readonly property font titleFont: Qt.font({ family: Tokens.displayFamily, pixelSize: 33, weight: Font.Bold })
    readonly property int textInset: 2
    readonly property int pageBottom: 40
    // Two columns 20 apart (426 each in the 872), or three (277.3 each).
    readonly property int columnGap: 20
    // How far what scrolls under the top of the window fades into it (WaveOS's scroll
    // edge), WaveOS's.
    readonly property int edgeFade: 60

    // Measured from the design: a section starts with a hairline (227 grey, 1 point) across
    // the page, its name in 22-point semibold with its baseline 32.5 under that, and "See All"
    // in the accent, 17-point, at the right on the same baseline, its end 5 in.
    readonly property real sectionTitleBaseline: 32.5
    readonly property int sectionTitleSize: 22
    // Drawn in Inter Display's semibold at 22, 0.3 closer, measured from the design: 86.5 by 17 there, 87 by 17 here, with its
    // ink to 2%. Inter Display's bold is 13% heavier.
    readonly property font sectionTitleFont: Qt.font({ family: Tokens.displayFamily, pixelSize: 22, weight: Font.DemiBold,
                                                       letterSpacing: -0.3 })
    readonly property int seeAllSize: 17
    readonly property int linkEnd: 5
    // The first row's top 20.5 under the section's baseline.
    readonly property real sectionRowsGap: 20.5
    readonly property color hairlineLight: Qt.rgba(227 / 255, 227 / 255, 227 / 255, 1)
    readonly property color hairlineDark: Qt.rgba(1, 1, 1, 0.12)

    // ---- an app's row ------------------------------------------------------------------

    // Measured from the design: 84 apart; the icon
    // 52.5 across where WaveOS draws it in a square of 64 (its picture is set in by the icon
    // grid); the name 74.5 in from the column, in 15-point medium, its baseline 29 under the
    // row's top, and the summary in 13-point grey, its baseline 46.5; Get, 66 x 26, at the
    // column's right, its middle 32 under the row's top; a hairline from the name to the
    // right edge, 73 under the row's top.
    readonly property int rowPitch: 84
    readonly property int iconBox: 64
    readonly property real iconSize: 52.5
    readonly property real nameX: 74.5
    readonly property real nameBaseline: 29
    readonly property real summaryBaseline: 46.5
    readonly property int nameSize: 15
    readonly property int summarySize: 13
    // The name in Inter's medium drawn 0.3 closer, measured from the design: 154 wide there and 154 here, its ink 4% less
    // (Inter's semibold is 9% more and wider). The summary, the date and the notes are
    // drawn 0.15 closer, as body text is (Tokens.textSpacing).
    readonly property font nameFont: Qt.font({ pixelSize: nameSize, weight: Font.Medium, letterSpacing: -0.3 })
    readonly property int buttonCentre: 32
    readonly property int rowRule: 73

    // The icon's tile: the app's own icon on a white tile with round corners, as WaveOS
    // draws the icon of every app that is not the system's (system/icons/waveos-app-icons:
    // the icon 74% of the tile, the corners 22.5% of its side, a faint edge).
    readonly property real tileIcon: 0.74
    readonly property real tileCorner: 0.225
    readonly property color tileEdge: Qt.rgba(0, 0, 0, 20 / 255)

    // Measured from the design: 66 x 26 capsules,
    // filled with (242, 242, 247) (WaveOS's sixth grey), the word in the accent in 14-point
    // semibold. On an app's page, Get is 63.5 x 30 filled with the accent, the word white
    // in 15-point semibold. While it is being installed: a ring of the accent, as wide as
    // the button is high, with a square in it to stop.
    readonly property int buttonWidth: 66
    readonly property int buttonHeight: 26
    // Room either side of the word: 10, so that Update (44) keeps the capsule at 66, as the design's
    // 65.5.
    readonly property int buttonPadding: 10
    // The word drawn in Inter's semibold at 13, measured from the design: 45 by 12.5 there, 44 by 12 here with its ink to 5%; at 14 Inter's
    // comes out 1.5 taller.
    readonly property int buttonFontSize: WindowMetrics.body
    readonly property color buttonFillLight: Qt.rgba(242 / 255, 242 / 255, 247 / 255, 1)
    readonly property color buttonFillDark: Qt.rgba(1, 1, 1, 0.12)
    readonly property real bigButtonWidth: 63.5
    readonly property int bigButtonHeight: 30
    readonly property int bigButtonFontSize: 15
    readonly property real ringWidth: 2.5

    // ---- Updates -------------------------------------------------------------------------

    // Measured from the design: "Update All" in the accent, 71
    // wide (15 point in Inter; 19 made it 92), at the page's right, its baseline 2.5 under the name's; "Available" (22-point
    // semibold) its baseline 47.5 under the name's. A row: the icon's square 21 under that; the name's baseline
    // 29 under the row's top, the date's (12-point grey) 47, Update's middle 32; the notes
    // in 13-point, lines 18 apart, the first's baseline 97.5 under the row's top, "more" in
    // the accent at the right of the last; a hairline across the column 18.5 under the
    // notes' last line, and the next row's top 19 under that.
    readonly property int updateAllSize: 15
    readonly property real updateAllDrop: 2.5
    readonly property real availableBaseline: 47.5
    readonly property real updatesRowsGap: 21
    readonly property real dateBaseline: 47
    readonly property int dateSize: 12
    readonly property real notesBaseline: 97.5
    readonly property int notesSize: 13
    readonly property int notesLine: 18
    readonly property int notesLines: 2
    readonly property real notesRule: 18.5
    readonly property int afterRule: 19

    // ---- Discover and Play: the large card ----------------------------------------------

    // Measured from the design: the page's width,
    // 360 high (Play's 340), 16.5 under the name's baseline, corners of 10; its left quarter
    // (218) a panel of one colour taken from the picture, the picture at the right. On the
    // panel, 28 in: a line in capitals (14-point bold, its baseline 58.5 under the card's
    // top), the headline in 26-point medium (lines 30 apart, the first's baseline 98), and
    // at its foot a line or two in 14-point medium, the last baseline 24 above the foot.
    // Discover's is 340 high too, its top 15.5 under the name's baseline.
    readonly property real heroTop: 15.5
    readonly property int heroHeight: 340
    readonly property int playHeroHeight: 340
    readonly property int heroPanel: 218
    // The hero's panel: one flat navy, measured from the design's Discover, where WaveOS blurred the picture. A card with no
    // picture is that colour all over, the app's icon on it 40% of the card's height (the
    // Store's cards of art). Dark is not measured: a little deeper.
    readonly property color artPanel: Qt.rgba(30 / 255, 46 / 255, 93 / 255, 1)
    readonly property color artPanelDark: Qt.rgba(22 / 255, 34 / 255, 70 / 255, 1)
    readonly property real artIcon: 0.4
    readonly property int cardRadius: 10
    readonly property int heroInset: 28
    readonly property real heroEyebrowBaseline: 58.5
    readonly property int heroEyebrowSize: 14
    readonly property int heroTitleBaseline: 98
    readonly property int heroTitleSize: 26
    readonly property int heroTitleLine: 30
    readonly property int heroFootSize: 14
    readonly property int heroFootLine: 18
    readonly property int heroFootBottom: 24

    // Measured from the design: 36 under it,
    // half the page each (426), 230 high, filled with (247, 247, 248); 32.5 in, a line in
    // capitals (11-point semibold grey, its baseline 36.5 under the card's top), the
    // headline in 24-point semibold (lines 28 apart, the first's baseline 63) and a few
    // lines in 14-point grey (18 apart, the first's baseline 121); a round picture 170
    // across, 241 in and 30 down.
    readonly property int storyGap: 36
    readonly property int storyHeight: 230
    readonly property color storyFillLight: Qt.rgba(247 / 255, 247 / 255, 248 / 255, 1)
    readonly property color storyFillDark: Qt.rgba(1, 1, 1, 0.07)
    readonly property real storyInset: 32.5
    readonly property real storyEyebrowBaseline: 36.5
    readonly property int storyEyebrowSize: 11
    readonly property int storyTitleBaseline: 63
    readonly property int storyTitleSize: 24
    readonly property int storyTitleLine: 28
    readonly property int storyBodyBaseline: 121
    readonly property int storyBodySize: 14
    readonly property int storyBodyLine: 18
    readonly property int storyTextWidth: 190
    readonly property int storyCircle: 170
    readonly property int storyCircleX: 241
    readonly property int storyCircleY: 30
    // Play's two pictures under its first card: 36 under it, 426 x 240.
    readonly property int playGap: 36
    readonly property int playPictureHeight: 240

    // ---- Create, Work, Develop: the two cards ------------------------------------------

    // Measured from the design: two
    // columns; a line in capitals in the accent (11-point semibold, its baseline 36 under
    // the name's), the headline in 17-point (baseline 61.5), a line under it in 17-point
    // grey (88.5), and the picture 426 x 274, 103.5 under the name's baseline. The first
    // section's hairline 36 under the picture.
    readonly property real featureEyebrowBaseline: 36
    readonly property int featureEyebrowSize: 11
    readonly property real featureTitleBaseline: 61.5
    readonly property real featureSubBaseline: 88.5
    readonly property int featureTitleSize: 17
    readonly property real featurePictureTop: 103.5
    readonly property int featurePictureHeight: 274
    readonly property int afterPictures: 36

    // ---- Categories --------------------------------------------------------------------

    // Measured from the design: three columns of rows 48 high,
    // the first row's top 7.5 under the name's baseline; each row's symbol 28 across with its
    // middle 17 in and 24 down, its name 49 in in 15-point with its baseline 30.5 under the
    // row's top, and a hairline at its foot from 46 in to the column's right. The next
    // section 30 under the last row.
    readonly property real categoriesTop: 7.5
    readonly property int categoryRow: 48
    readonly property int categorySymbol: 28
    readonly property int categorySymbolX: 17
    readonly property int categorySymbolY: 24
    readonly property int categoryTextX: 49
    readonly property real categoryBaseline: 30.5
    readonly property int categoryRuleX: 46
    readonly property int categorySize: 15
    readonly property int afterCategories: 30

    // ---- search results ------------------------------------------------------------------

    // Measured from the design: under the name, 19.5 under
    // its baseline, a segmented control 28 high of capsules: the one chosen filled with the
    // accent, its words white, the other on the track (232 grey), 13-point medium, 13 in;
    // a hairline across the page 8 under it. Results in two columns 358.5 apart, the first
    // 40.5 under the hairline: the icon 48.3 across in a square of 60, the name 74 in in
    // 17-point medium (its baseline 16.5 under the row's top), the summary in 13-point grey
    // (35.5), the developer under it (52); Get with its middle 29.5 down; the first
    // screenshot 383.5 x 240, 21.5 in, 76.5 under the row's top, corners of 8.
    readonly property real segmentTop: 19.5
    readonly property int segmentHeight: 28
    readonly property int segmentPadding: 13
    readonly property int segmentSize: 13
    readonly property color segmentTrackLight: Qt.rgba(232 / 255, 232 / 255, 232 / 255, 1)
    readonly property color segmentTrackDark: Qt.rgba(1, 1, 1, 0.1)
    readonly property int segmentRule: 8
    readonly property real resultsTop: 40.5
    readonly property real resultPitch: 358.5
    readonly property int resultIconBox: 60
    readonly property real resultIconSize: 48.3
    readonly property int resultNameX: 74
    readonly property real resultNameBaseline: 16.5
    readonly property real resultSummaryBaseline: 35.5
    readonly property real resultDeveloperBaseline: 52
    readonly property int resultNameSize: 17
    readonly property real resultButtonCentre: 29.5
    readonly property real resultShotX: 21.5
    readonly property real resultShotTop: 76.5
    readonly property real resultShotWidth: 383.5
    readonly property int resultShotHeight: 240
    readonly property int shotRadius: 8
    // Measured from the design: the
    // magnifying glass and "No Results" in the page's middle.
    readonly property int emptyGlyph: 40

    // ---- an app's page -------------------------------------------------------------------

    // Measured from the design: Back, a circle of glass 36
    // across, 9 after the sidebar's glass and 8 under the window's top. The icon 95.5
    // across, 9 in and 72 down; the name in 26-point bold, 147.5 in, its baseline 86 down;
    // the summary in 15-point grey, its baseline 110.5; Get, 145.5 in and 145 down; a
    // hairline at 192. The facts under it in six columns: their names in 11-point semibold
    // capitals (baseline 219), their values in 20-point bold (245.5), a line in 12-point
    // under each (265); a hairline at 301; then the sections, as a page's.
    readonly property int backX: 9
    readonly property int backY: 8
    readonly property int backSize: 36
    readonly property real headerIconX: 9
    readonly property int headerIconY: 72
    readonly property real headerIconSize: 95.5
    readonly property real headerTextX: 147.5
    readonly property int headerNameBaseline: 86
    readonly property int headerNameSize: 26
    readonly property real headerSummaryBaseline: 110.5
    readonly property int headerSummarySize: 15
    readonly property int headerButtonY: 145
    readonly property int headerRule: 192
    readonly property int factLabelBaseline: 219
    readonly property real factValueBaseline: 245.5
    readonly property int factNoteBaseline: 265
    readonly property int factLabelSize: 11
    readonly property int factValueSize: 20
    readonly property int factNoteSize: 12
    readonly property int factsRule: 301
    // Measured from the design: screenshots 426 x 266 (two in
    // view, 20 apart) 20.5 under the section's baseline, corners of 10; the arrows to page
    // through them outside the page's edges.
    readonly property real galleryTop: 20.5
    readonly property int galleryHeight: 266
    readonly property int galleryArrow: 22
    // Measured from the design: 13-point, lines 18 apart,
    // four lines and "more"; two thirds of the page wide, the developer's name in the accent
    // and Website and Support at the right.
    readonly property int bodySize: 13
    readonly property int bodyLine: 18
    readonly property int bodyLines: 4
    readonly property real bodyWidth: 0.775
    // Measured from the design: two columns of a grey
    // name (13-point) over its value (13-point), 65 apart, the first 22 under the
    // section's baseline; links in the accent under a hairline.
    readonly property int infoPitch: 65
    readonly property int infoTop: 22
    readonly property int infoValueGap: 18
    // Measured from the design: once Get has gone under the top,
    // the icon (20) and name (15-point semibold) in the middle of the top and Get at the
    // right, on the scroll edge.
    readonly property int barIcon: 20
    readonly property int barNameSize: 15
    // Measured from the design:
    // Develop's large rows, 136 apart; the icon 82, 9 in from the page's edge; the name
    // 17-point medium at 112 in, its baseline 17 under the icon's top, the summary's 36;
    // Get under them, its middle 77 down; a hairline 108 down from the name to the edge.
    readonly property int largePitch: 136
    readonly property int largeIcon: 82
    readonly property int largeIconX: 9
    readonly property int largeTextX: 112
    readonly property int largeNameSize: 17
    readonly property int largeNameBaseline: 17
    readonly property int largeSummaryBaseline: 36
    readonly property int largeButtonCentre: 77
    readonly property int largeRule: 108

    // Measured from the design: the bar is a grey band over the page, 182 at its top, 221 46
    // down and gone by 66 (black at 29% and 13% over white); the name on it in white; Get
    // ends 53 from the window's right edge, and Share, a round button of glass like Back,
    // 9 from it.
    readonly property int appBarHeight: 66
    readonly property var appBarShade: [0.29, 0.13]
    readonly property real appBarShadeMiddle: 46 / 66
    readonly property int appBarGetEnd: 53
    readonly property int shareEnd: 9

    // Measured from the design: a page takes another's place at once; it comes in
    // empty with its name, and what it shows appears as it arrives. Measured again frame by
    // frame from the design: the page changes whole from one
    // frame to the next (7.217 and 9.000 s), what it lists comes in one frame (11.467 s), and
    // each picture is grey in one frame and whole in the next; nothing fades. So it is 0, and the fades that
    // read it are instant.
    readonly property int fadeIn: 0

    // A size in bytes as the Store gives it: the number ("2.83") and its unit ("GB").
    function sizeParts(bytes) {
        if (!bytes || bytes <= 0)
            return ["", ""];
        const units = ["bytes", "KB", "MB", "GB", "TB"];
        let value = bytes;
        let unit = 0;
        while (value >= 1000 && unit < units.length - 1) {
            value /= 1000;
            unit++;
        }
        const shown = value >= 100 || unit === 0 ? Math.round(value).toString()
                    : value >= 10 ? value.toFixed(1) : value.toFixed(2);
        return [shown, units[unit]];
    }
    function size(bytes) {
        const parts = sizeParts(bytes);
        return parts[0] === "" ? "" : parts[0] + " " + parts[1];
    }
    // A date as the Store's Updates gives it: "Today", "Yesterday", "3 Days Ago" in the
    // week gone, otherwise "14 Nov 2026".
    function when(date) {
        if (!date || isNaN(date.getTime()))
            return "";
        const days = Math.floor((Date.now() - date.getTime()) / 86400000);
        if (days <= 0)
            return "Today";
        if (days === 1)
            return "Yesterday";
        if (days < 7)
            return days + " Days Ago";
        return date.toLocaleDateString(Qt.locale("en_GB"), "d MMM yyyy");
    }

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
    function hairline() {
        return Tokens.dark ? hairlineDark : hairlineLight;
    }
}
