pragma Singleton
import QtQuick
import WaveOS.Design

// Files's own layout: the sizes and places of things that are Files's. Most are measured
// at 2x (a 918 x 436-point window of Recents in icon view with the sidebar, and an open
// panel of Settings with the same Files views in a window in use). The figures describe
// neither the list nor the column view; those say where they come from. Every colour,
// font and control comes from the design system (WaveOS.Design's Tokens and controls);
// what is here is how far, how big, and how strong a grey is, never a colour of its own.
QtObject {
    // The window: 918 x 436 points. Its corners are the design system's window corners
    // (26, continuous: the edge fits a continuous corner of 26 to half a pixel). How small
    // it may be made and the room along its edges that resizes it are WaveOS's.
    readonly property int windowWidth: 918
    readonly property int windowHeight: 436
    readonly property int windowMinimumWidth: 540
    readonly property int windowMinimumHeight: 280
    readonly property int resizeEdge: 6

    // The sidebar: its glass ends 344 from the window's left, its 8 of margin all round, corners and glass being the kit's;
    // the width given here is the glass's and that margin. It can be dragged wider or
    // narrower, within WaveOS's limits.
    readonly property int sidebarWidth: 352
    readonly property int sidebarMinimumWidth: 166
    readonly property int sidebarMaximumWidth: 420

    // The traffic lights: their middle 25.75 down, the first one's left edge 18.75 in.
    readonly property real controlsCentre: 25.75
    readonly property int controlsX: 18

    // The sidebar's rows: the first
    // starts 52 down, under the toolbar's height; a row is 32 tall; its symbol is 20 points
    // square with its middle 37 from the window's left (19 into the row, which starts at
    // the glass), drawn with strokes of 1.5; its name starts 46 into the row.
    readonly property int sidebarTop: 52
    readonly property int sidebarRowHeight: 32
    readonly property int sidebarSymbolX: 19
    readonly property int sidebarTextX: 46
    readonly property int sidebarSymbolSize: 20
    // A section's heading ("Favorites"), measured from the design: 32 tall, its text's middle 23.5 down and 16 in from the glass.
    readonly property int sidebarHeaderHeight: 32
    readonly property real sidebarHeaderCentre: 23.5
    readonly property int sidebarHeaderX: 16
    // The room under the last row, inside the glass (WaveOS's).
    readonly property int sidebarBottom: 10
    // How strong the sidebar's greys are, as alphas of the palette's label colour: a
    // place's name 0.9 (24 on 249) and 0.51. The headings and the chosen place's pill are
    // the design system's.
    readonly property real sidebarInk: 0.9
    readonly property real sidebarInkInactive: 0.51
    // The symbols' strokes are 1.4 points at 2x, which at 1x fill a whole pixel at the names' grey and read
    // near black beside the names' anti-aliased strokes. They are drawn 1.2 wide in a grey
    // that makes their darkest pixels the names' (0.78 and 0.45 of the label colour).
    readonly property real sidebarSymbolInk: 0.78
    readonly property real sidebarSymbolInkInactive: 0.45

    // The toolbar, measured from the design: 52 tall, its
    // capsules 36 tall with their middle 26 down. Back and Forward start 8 after the
    // sidebar's glass, on a capsule 73 wide; the folder's name starts 13 after it. At the
    // end the search button is 6 from the window's edge, the share group (110 wide) 18
    // before it, the group-by button (49.5 wide) 18 before that and the view button (48
    // wide) 16.5 before that. The buttons on a group's capsule are the
    // design system's, 36 apart.
    readonly property int toolbarHeight: 52
    readonly property real toolbarCentre: 26
    readonly property int navGap: 8
    readonly property int titleGap: 12
    readonly property int toolbarEnd: 6
    readonly property int searchGap: 18
    readonly property int shareGap: 18
    readonly property int groupGap: 17
    readonly property int viewButtonWidth: 48
    readonly property int sortButtonWidth: 50
    // The chevrons on the view and group-by buttons: 10-point symbols, 8 points wide.
    readonly property int toolbarChevronSize: 10
    // The search field, open (WaveOS's).
    readonly property int searchFieldWidth: 200
    readonly property int toolbarSize: Design.Large
    // In a window not in use: the
    // folder's name 0.345 of black (167 on white), the symbols 0.33 (172), a disabled one
    // half that (215); the capsules flat, with no rim or shadow, 0.04 of black (245 on
    // white).
    readonly property real titleInkInactive: 0.345
    readonly property real toolbarInkInactive: 0.33
    readonly property real capsuleInactive: 0.04
    // The tab bar under the toolbar (a window with more than one tab, or Window > Show Tab
    // Bar). It is drawn as the bar WaveOS's Files puts in the same place for a search:
    // 31.5 tall from the toolbar to its hairline (0.13 of black over half a pixel, a whole pixel at 0.1 here),
    // its buttons 19.5 tall 6 under the toolbar with corners of 5.5, the chosen one on 0.13 of black (221 on
    // 253) with its name in 13-point semibold, the others' names in the secondary grey. The
    // tabs share the bar's width equally, 4 apart and 8 in from its ends, with the button
    // that adds one (24 wide) at its right; a tab's close button (16 round, its cross 8)
    // shows at its left while the pointer is over it. Those last figures are WaveOS's.
    readonly property int tabBarHeight: 32
    readonly property int tabTop: 6
    readonly property real tabHeight: 19.5
    readonly property real tabRadius: 5.5
    readonly property int tabInset: 8
    readonly property int tabSpacing: 4
    readonly property int tabAddWidth: 24
    readonly property int tabCloseSize: 16
    readonly property real tabFill: 0.13
    readonly property real tabFillInactive: 0.07
    readonly property real tabHoverFill: 0.05
    readonly property real tabRuleInk: 0.1

    // How far the toolbar fades the content scrolled under it.
    readonly property int edgeFade: 64

    // The icon view, measured from the design: an item every 114
    // across and 130 down, the first column's middle 57 into the content; a 64 icon (a
    // picture of the content at most 56 tall inside it), its name 12 on 15 under it in two
    // lines at most, about 7 under the icon and at most 102 wide. A selected item's icon is
    // on a grey rounded square 4 larger all round, its name on a pill of the accent.
    readonly property int iconCellWidth: 114
    readonly property int iconCellHeight: 130
    readonly property int iconSize: 64
    readonly property int iconTop: 8
    readonly property int iconLabelGap: 6
    readonly property int iconLabelSize: 12
    readonly property int iconLabelLine: 15
    readonly property int iconLabelWidth: 104
    // The names are black, not the label colour's 85%: 3 at their darkest, in a window not
    // in use as in one in use.
    readonly property real iconLabelInk: 0.98
    readonly property int iconSelectionRadius: 5
    readonly property int iconSelectionPad: 4
    readonly property int labelPillRadius: 4
    readonly property int gridTop: 6
    // A group's heading in the icon view (Recents, and View > Use Groups): a band 32
    // tall under the toolbar (its hairline 31.5 down) on the window's colour, the
    // name in 16-point semibold 18 into the content with its baseline 21 down, Show Less in
    // 11-point regular ending 37 from the window's edge with its baseline 20 down, the
    // hairline running from the sidebar's glass to 17 from the edge. In a window not in use
    // the name is 0.52 of black (122 on white) and Show Less 0.29 (180); the hairline is
    // 0.15 of black over half a pixel at 2x, drawn as a whole pixel at 0.1 here. The room
    // after a group's last row (8) is WaveOS's. The list view's headings are 13-point semibold in a band 28 tall.
    readonly property int groupHeaderHeight: 32
    readonly property int groupHeaderX: 18
    readonly property real groupHeaderBaseline: 21
    readonly property int groupHeaderSize: 16
    readonly property real groupHeaderInkInactive: 0.52
    readonly property int groupToggleSize: 11
    readonly property real groupToggleBaseline: 20
    readonly property real groupToggleEnd: 37
    readonly property real groupToggleInkInactive: 0.29
    readonly property real groupRuleEnd: 17
    readonly property real groupRuleInk: 0.1
    readonly property real groupRuleInkDark: 0.14
    readonly property int groupSpacing: 8
    readonly property int listGroupHeaderHeight: 28
    readonly property real listGroupHeaderBaseline: 19
    readonly property int listGroupHeaderSize: 13

    // View > Show View Options, for the icon view: the icons 16 to 256 (64 at first), the
    // grid's spacing 0 to 100 (50 at first, which makes the cells 114 across and 130 down,
    // as measured above), the names 10 to 16 points (12), under the icons or at their
    // right. The scale of the spacing is WaveOS's.
    readonly property int iconSizeMinimum: 16
    readonly property int iconSizeMaximum: 256
    readonly property int gridSpacingDefault: 50
    readonly property int textSizeMinimum: 10
    readonly property int textSizeMaximum: 16
    // Names at the right of the icons: up to this many points of text per point of the
    // text's size across (WaveOS's).
    readonly property int rightLabelEms: 11

    // The content starts 2 after the sidebar's glass.
    readonly property int contentGap: 2

    // The list view (WaveOS's Files at its default text size, as WaveOS has it): rows
    // 24 tall; the columns after the name.
    readonly property int listRowHeight: 24
    readonly property int dateColumnWidth: 180
    readonly property int sizeColumnWidth: 84
    readonly property int kindColumnWidth: 140

    // The column view (WaveOS's Files defaults, as WaveOS has them): each column this
    // wide, its rows 22 tall, the preview at the end.
    readonly property int columnWidth: 236
    readonly property int columnRowHeight: 22
    readonly property int previewWidth: 260

    // Quick Look (QuickLook.qml): a window sized to what it shows, at most this much of the
    // screen across and only as tall as fits over the middle of its Files window, never
    // smaller than 420 by 300; its bar 44 high with round buttons 26 across
    // 12 in from the edge; a page (a PDF, text) 760 by 860, anything else 520 by 380 with
    // its icon 256 across; text in 12 pt, 28 in from the page's edge.
    readonly property real quickLookMost: 0.85
    // Kept below the menu bar (24) and above the Dock (74 from the screen's foot), 8 clear.
    readonly property int quickLookTop: 32
    readonly property int quickLookBottom: 82
    readonly property int quickLookMinimumWidth: 420
    readonly property int quickLookMinimumHeight: 300
    readonly property int quickLookBarHeight: 44
    readonly property int quickLookButton: 26
    readonly property int quickLookEdge: 12
    readonly property int quickLookPageWidth: 760
    readonly property int quickLookPageHeight: 860
    readonly property int quickLookOtherWidth: 520
    readonly property int quickLookOtherHeight: 380
    readonly property int quickLookIcon: 256
    readonly property int quickLookTextMargin: 28
    readonly property int quickLookTextSize: 12
    // Kinds of file that are text without saying so in their type.
    readonly property var textTypes: ["application/json", "application/xml", "application/x-shellscript", "application/javascript",
        "application/x-yaml", "application/toml", "application/x-desktop", "application/x-perl", "application/x-ruby",
        "application/sql", "application/x-php", "application/x-python"]

    // The gallery view (GalleryMode.qml): the file large, 20 from the edges; what it is at
    // the right, 260 wide with 16 of room; the strip of pictures along the foot, 64 high,
    // 6 apart, 12 off the bottom.
    readonly property int galleryPadding: 20
    readonly property int galleryInfoWidth: 260
    readonly property int galleryInfoPadding: 16
    readonly property int galleryStripHeight: 64
    readonly property int galleryStripGap: 6
    readonly property int galleryStripBottom: 12

    // The path bar and status bar along the bottom (View menu).
    readonly property int pathBarHeight: 24
    readonly property int statusBarHeight: 22

    // A menu's window leaves this much room round it for its shadow (the design system's
    // menu shadow's reach).
    readonly property int menuShadowSide: 26
    readonly property int menuShadowTop: 18
    readonly property int menuShadowBottom: 34

    // A sheet's width (Go to Folder; WaveOS's).
    readonly property int sheetWidth: 420

    // Get Info's window (InfoSheet.qml), measured from the design: 324 wide; a title bar 31 tall
    // with a hairline under it, the lights' middle 16 down and the first 8.5 in, the title
    // (13 bold) at its left from 102, after the item's small icon. Under the bar the item's
    // 32 icon 8 in and 12 down, its name (13 bold) from 49 with its baseline 23.5 down and
    // its size (13) ending 8 from the edge on the same line, "Modified:" (11, grey) under
    // them with its baseline 40 down. Each section is ruled off from the one before by a
    // hairline (0.1 of black) and has a row 20 tall with its chevron's middle 12 in and its
    // name (12, regular) from 22; its lines are 12 on 14, the names ending at 66 (General)
    // with what they are 6 after, and 7 of room after the last. The preview is 214 tall in
    // a frame 15 in from either side. The wider column (90, for "Last opened" and
    // "Permissions") is WaveOS's; WaveOS widens the column to the longest name.
    readonly property int infoWidth: 324
    readonly property int infoBarHeight: 31
    readonly property real infoControlsCentre: 16
    readonly property real infoControlsX: 8.5
    readonly property int infoTitleX: 102
    readonly property int infoHeaderHeight: 52
    readonly property int infoIconX: 8
    readonly property int infoIconY: 12
    readonly property int infoNameX: 49
    readonly property real infoNameBaseline: 23.5
    readonly property real infoModifiedBaseline: 40
    readonly property int infoSizeEnd: 8
    readonly property int infoSectionHeight: 19
    readonly property real infoChevronCentre: 12.25
    readonly property int infoSectionTitleX: 22
    readonly property int infoTextSize: 12
    readonly property int infoRowPitch: 14
    readonly property int infoSectionTop: 3
    readonly property int infoSectionBottom: 7
    readonly property real infoColumn: 66
    readonly property real infoWideColumn: 90
    readonly property int infoValueGap: 6
    readonly property int infoPadding: 14
    readonly property int infoPreview: 214
    readonly property int infoPreviewInset: 15
    readonly property real infoRuleInk: 0.1

    // View Options' panel (ViewOptions.qml; not measured either): 264 wide, 16 of room at
    // its sides.
    readonly property int viewOptionsWidth: 264
    readonly property int viewOptionsPadding: 16

    // The colours of Files's tags, as names of the design system's palette.
    readonly property var tags: [
        { name: "Red", color: "accentsRed" },
        { name: "Orange", color: "accentsOrange" },
        { name: "Yellow", color: "accentsYellow" },
        { name: "Green", color: "accentsGreen" },
        { name: "Blue", color: "accentsBlue" },
        { name: "Purple", color: "accentsPurple" },
        { name: "Gray", color: "graysGray" },
    ]

    // The palette's label colour (black in Light, white in Dark) at an alpha: the greys
    // above.
    function ink(alpha) {
        const c = Tokens.colors.labelsPrimary;
        return Qt.rgba(c.r, c.g, c.b, alpha);
    }

    // One of Files's symbols (icons/*.svg) in one colour, as an image URL.
    function sym(name, color) {
        const c = Qt.color(color);
        const hex = (v) => ("0" + Math.round(v * 255).toString(16)).slice(-2);
        return "image://sym/" + name + "/" + hex(c.a) + hex(c.r) + hex(c.g) + hex(c.b);
    }
    function icon(name) {
        return "image://icon/" + encodeURIComponent(name || "text-x-generic");
    }
}
