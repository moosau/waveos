pragma Singleton
import QtQuick
import WaveOS.Design

// Preview's own layout figures, in points (a point is a pixel on WaveOS's screen), measured
// from the design: the toolbar, the thumbnails and the pages (a window of 1067 by
// 749, at 2x exactly), the rest from a PDF shown in it (scaled: the window's traffic lights
// 23.6 points apart). Every colour, font and control comes from WaveOS.Design; the few
// colours here are Preview's own.
QtObject {
    readonly property int windowWidth: 1372
    readonly property int windowHeight: 726
    readonly property int windowMinimumWidth: 520
    readonly property int windowMinimumHeight: 320
    readonly property int resizeEdge: 6

    // The traffic lights, where every window with a toolbar has them (as Files's).
    readonly property real controlsCentre: WindowMetrics.toolbarCenter
    readonly property int controlsX: WindowMetrics.controlsInset

    // The toolbar: 52 tall, its capsules 36 (the kit's Large) with their middle 26 down.
    readonly property int toolbarHeight: WindowMetrics.toolbarHeight
    readonly property real toolbarCentre: WindowMetrics.toolbarCenter
    readonly property int toolbarSize: Design.Large
    // The sidebar button: a symbol and a chevron, no glass, a grey pill while its menu is
    // open; its chevron ends 10 inside the sidebar's edge, or, without the sidebar, 82 in,
    // after the traffic lights.
    readonly property int sidebarButtonWidth: 48
    readonly property int sidebarButtonHeight: 24
    readonly property int sidebarButtonEnd: 3
    readonly property int sidebarButtonX: 82
    // The document's name 20 after the sidebar (or 15 after the sidebar button), with
    // "Page 1 of 29" under it.
    readonly property int titleGap: 20
    readonly property int titleAfterButton: 15
    // A picture's window has no sidebar button: its name 18 after the traffic lights.
    readonly property int imageTitleX: 92
    // A picture's window opens at the picture's size, as large as fits: at most 0.9 of the
    // screen across, and between the menu bar (24, and 8 clear) and the Dock (74 from the
    // screen's foot, and 8 clear).
    readonly property real pictureWindowMost: 0.9
    readonly property int menuBarHeight: 24
    readonly property int pictureWindowTop: 32
    readonly property int pictureWindowBottom: 82
    // Between the toolbar's groups, from the left: zoom, highlight, crop/rotate/form,
    // markup, info/share, search; the search field 8 from the window's edge. Crop, Rotate and
    // Fill & Sign are wider than the others, 38 from one to the next. The search field is a
    // round button, opened by a click, where there is no room for the whole of it.
    readonly property var groupGaps: [16, 18, 10, 17, 10]
    readonly property int editButtonWidth: 34
    readonly property int toolbarEnd: 8
    readonly property int searchFieldWidth: 230
    readonly property int searchFieldMinimumWidth: 120
    // How far the toolbar fades the pages scrolled under it (the scroll edge).
    readonly property int edgeFade: 64

    // The markup toolbar, under the toolbar when Markup is on: 34 tall (its symbols' middle
    // 69 from the window's top, the pages 16 under it), no glass, from the sidebar's edge.
    // Its first symbol's middle 25 in; plain symbols 35 apart, a symbol with a chevron 45
    // from the next (the chevron 17 after the symbol's middle; Border and Fill Color's 20);
    // a hairline 26 after a group's last.
    readonly property int markupRowHeight: 34
    readonly property int markupButtonWidth: 28
    readonly property int markupButtonHeight: 24
    readonly property int markupSymbolSize: 16
    readonly property int markupFirstItem: 11
    readonly property int markupSpacing: 7
    readonly property int markupChevronRoom: 10
    readonly property int markupSwatchChevronRoom: 13
    readonly property int markupTextChevronRoom: 9
    readonly property int markupDividerRoom: 12

    // The sidebar: its glass ends 254 from the window's left (it can be dragged wider or
    // narrower), the kit's 8 of margin inside.
    readonly property int sidebarWidth: 205
    readonly property int sidebarMinimumWidth: 160
    readonly property int sidebarMaximumWidth: 420

    // A thumbnail: the page 28 from either side of the glass, its corners 5 round, the first
    // 63 down and 45 from one's foot to the next's top. The one chosen is framed in the
    // accent colour, 6 round the page, its number white on the frame's foot (19 tall);
    // another's number is grey, its middle 9 under its page.
    readonly property int thumbnailTop: 63
    readonly property int thumbnailSide: 28
    readonly property int thumbnailSpacing: 45
    readonly property int thumbnailCorner: 5
    readonly property int thumbnailFrameSide: 6
    readonly property int thumbnailFrameTop: 6
    readonly property int thumbnailFrameFoot: 19
    readonly property int thumbnailFrameRadius: 8
    readonly property int thumbnailNumberSize: 13

    // The pages: on Preview's grey, 6.5 from the sidebar and from the window's right, the
    // first 9.5 under the toolbar; 8 between pages, their corners 13 round. The grey is 245
    // round the pages and 248 under the toolbar, between its capsules.
    readonly property int pageMarginLeft: 6
    readonly property int pageMarginRight: 7
    readonly property int pageMarginTop: 10
    readonly property int pageSpacing: 8
    readonly property int pageCorner: 13
    readonly property color pageBackgroundLight: "#f5f5f5"
    readonly property color toolbarBackgroundLight: "#fafafa"
    readonly property color pageBackgroundDark: "#1f1f1f"
    readonly property color pageEdgeLight: Qt.rgba(0, 0, 0, 0.07)
    readonly property color pageEdgeDark: Qt.rgba(1, 1, 1, 0.08)
    readonly property real zoomStep: 1.25
    readonly property real zoomMinimum: 0.1
    readonly property real zoomMaximum: 16

    // The contact sheet: thumbnails 66 wide in cells 94 across and 128 down, under the
    // file's name.
    readonly property int sheetCellWidth: 94
    readonly property int sheetCellHeight: 128
    readonly property int sheetPageWidth: 66
    readonly property int sheetTop: 70
    readonly property int sheetSide: 14

    // The inspector: 283 wide at the window's right under the toolbar, white (251); its
    // capsule of tabs 12 under the toolbar, 13 from its left and 10 from its right; under
    // it 20 down, cards of grey (245) 10 round, 11 apart, of rows 38 tall, the label 10 in
    // and in 12 point, the value at the right in 11 point grey. (A point is a pixel; Dark
    // is a little lighter than the pages' grey.)
    readonly property int inspectorWidth: 283
    readonly property color inspectorBackgroundLight: "#fbfbfb"
    readonly property color inspectorBackgroundDark: "#232323"
    readonly property int inspectorTabsTop: 12
    readonly property int inspectorSideLeft: 13
    readonly property int inspectorSideRight: 10
    readonly property int inspectorCardsTop: 20
    readonly property int inspectorCardGap: 11
    readonly property int inspectorCardRadius: 10
    readonly property int inspectorRowHeight: 38
    readonly property int inspectorRowPadding: 10
    readonly property int inspectorLabelSize: 12
    readonly property int inspectorValueSize: 11

    // Menus: the clear room round a menu's glass in its window, for its shadow.
    readonly property int menuShadowSide: 26
    readonly property int menuShadowTop: 18
    readonly property int menuShadowBottom: 34

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
}
