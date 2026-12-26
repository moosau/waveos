pragma Singleton
import QtQuick
import WaveOS.Design

// What is the shell's own in how it looks: the measures of its panels, its motion, and the
// looks of what the design system (WaveOS.Design, the design kit made into tokens and
// controls) has no design for: the menu bar itself, Control Center, Notification Center,
// Search, the screenshot bar and the glass they lie on. Colours, type and the
// controls' own sizes are the design system's (Tokens); a figure is kept here only where
// the kit has none, or where the design shows something else, which is said.
QtObject {
    readonly property bool dark: Tokens.dark

    // The menu bar.
    // The figures are measured from a screen of the design without a notch. The bar has no fill of its own: the wallpaper shows.
    readonly property int barHeight: 30
    // With "Automatically hide and show the menu bar" on, the bar slides up out of sight
    // and keeps this much of its window at the top edge for the pointer to find it. A
    // layer-shell window of no height at all would have nowhere to be pointed at.
    readonly property int barLiftStrip: 3
    // Set by the bar: the wallpaper behind it is light, so what is on it is dark.
    property bool barOnBright: !dark
    readonly property color barText: barOnBright ? "#1d1d1f" : "#ffffff"
    // The soft shadow under what is on the bar while that is white, so it can be read
    // over a wallpaper that is not dark everywhere: how far it spreads, and how far down.
    // Measured from the design: only a faint darkening
    // a point deep right under the glyphs, no halo round them.
    readonly property color barShadow: Qt.rgba(0, 0, 0, 0.18)
    // The bar's fill when Settings shows one, over the wallpaper blurred: WaveOS's frosted
    // glass tint (milk in Light, slate in Dark), letting the wallpaper's colour through.
    readonly property color barFillLight: Qt.rgba(246 / 255, 247 / 255, 250 / 255, 0.68)
    readonly property color barFillDark: Qt.rgba(32 / 255, 34 / 255, 40 / 255, 0.62)
    readonly property int barShadowBlur: 2
    readonly property int barShadowOffset: 1
    // The capsule behind the item whose menu is open, or that is pressed: its fill and
    // the light on its edge, its height, and how far it reaches past a title at each
    // side (so past the room the title shares with its neighbour).
    readonly property color barCapsule: barOnBright ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.16)
    readonly property color barCapsuleRim: barOnBright ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.14)
    readonly property int barCapsuleHeight: 24
    readonly property int barCapsuleOutset: 6
    // The room each side of a title (two titles are 22 apart, ink to ink, in the
    // design; this font's side bearings give the rest), from the start of the bar to
    // the mark, and from its end to the clock (whose last letter ends 19 from the edge).
    readonly property int barItemPadding: 10
    readonly property int barEdgePadding: 10
    readonly property int barEndPadding: 8
    // Text sits this much above the middle of the bar, as it does on WaveOS.
    readonly property int barTextRise: 1
    // Titles, the app's name, the clock and figures on the bar: 13 pt.
    readonly property int barTextSize: 13
    // Measured on the design
    // against Inter drawn here at 13: the app's name ("Calendar" 57.5, "Store" 63.5
    // wide) has the ink of Inter's extra bold (its bold carries a tenth less) at Inter's
    // own width.
    readonly property int barAppWeight: Font.ExtraBold
    // Titles, the clock and figures on the bar: Inter's medium has their ink to 3%, and
    // drawn 0.4 closer their widths ("Edit" 22, "Store" 31.5, "Window" 47.5, "Help" 26.5)
    // to 1%; its semibold is 16% heavier and 7% wider.
    readonly property int barTextWeight: Font.Medium
    readonly property real barTextSpacing: -0.4
    // The status signs: their size, the room each side of one, the gap between two
    // (signs are 37 apart, middle to middle), and the size of text among them.
    readonly property int statusIconSize: 16
    readonly property int statusPadding: 10
    readonly property int statusSpacing: 1
    readonly property int statusTextSize: 13
    // The mark at the start of the bar that opens the system's own menu: WaveOS's "Wave"
    // (WaveOSMark.qml), 15 across, its ring's line a little thicker than at large sizes so
    // that it holds here (a share of the side: 2.1 px).
    readonly property int markSize: 15
    readonly property real markLine: 0.14
    // A menu hangs this far under the bar, and stays this far from the screen's sides.
    readonly property int menuGap: 1
    readonly property int menuEdgeGap: 6

    // A menu. It is the design system's Menu; these are where the design
    // differ from the kit, each counted from
    // the panel's edge.
    readonly property int menuMinimumWidth: 120
    // The system's menu is never narrower than the system menu was measured; a longer name makes it wider, as there.
    readonly property int systemMenuWidth: 350
    // The highlight of the entry under the pointer: the accent, a little less saturated
    // by the glass. Measured in the design: (40, 118, 227) with the default blue, where
    // the kit has its #0088ff; a chosen accent is treated the same way (the same hue,
    // 0.84 of its saturation, 0.02 lighter).
    readonly property color menuHighlight: {
        const chosen = Tokens.chosenAccent;
        if (chosen.a <= 0) {
            return "#2876e3";
        }
        return Qt.hsla(Math.max(0, chosen.hslHue), chosen.hslSaturation * 0.84, Math.min(1, chosen.hslLightness + 0.02), 1);
    }
    // In a menu that has ticks: the tick 10.5 from the panel's edge and the names after
    // it 25 (the kit's: 18 and 36). The widest name ends 17 from the other edge (the
    // kit's 12).
    readonly property real menuTickEdge: 10.5
    readonly property int menuTickNameEdge: 25
    readonly property real menuNameEnd: 16.5
    // The search row at the top of an app's Help menu: "Search" and a small search field
    // after it, the row a little taller than an entry, as the design has it.
    readonly property int helpSearchWidth: 250
    readonly property int helpSearchHeight: 30
    readonly property int helpSearchGap: 8
    // How many of the entries it finds it shows.
    readonly property int helpSearchMost: 12
    // In a menu with a symbol on each entry, as the design's system menu: the symbols 15 across, their middles 24.75 from the
    // panel's edge, the names starting 41.5 from it; the shortcuts and chevrons stop 16.5
    // short of the other edge (menuNameEnd). A badge (Store's updates) is a capsule
    // of the label's colour at a tenth, 11 pt type, 20 high.
    readonly property real menuSymbolCenter: 24.75
    readonly property real menuSymbolNameEdge: 41.5
    readonly property int menuSymbolSize: 15
    readonly property int menuBadgeHeight: 20
    readonly property int menuBadgeSize: 11
    readonly property int menuBadgePadding: 8
    // The line between two groups stops 16 short of the panel's edges (the kit's runs
    // from 12).
    readonly property int menuSeparatorEdge: 16
    // The name over a group of entries: as tall as an entry, 11 pt (the kit's 10), with
    // its baseline 18 from the top of its row.
    readonly property int menuHeaderHeight: 24
    readonly property int menuHeaderSize: 11
    readonly property int menuHeaderBaseline: 18

    // How a menu is drawn, where it differs from other glass. Measured on the design,
    // each edge profiled out into the shadow and halved to points.
    // Its corners are round with a radius of 12 (the kit's 13).
    readonly property real menuRadius: 12
    // Its rim: WaveOS's crisp Liquid Glass specular, bright in Light and quiet in Dark,
    // lit from the top left and bottom right.
    readonly property color menuRimBright: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.78)
    readonly property color menuRimDim: dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.34)
    // The hairline round the outside: WaveOS's border hairline, a tenth black in Light
    // and a touch of white in Dark, so the menu edge reads over any wallpaper.
    readonly property color menuHairline: dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)
    // Its shadow: one soft shadow moved down a little, matched to the shell's other
    // Liquid Glass panels.
    readonly property color menuShadow: dark ? Qt.rgba(0, 0, 0, 0.30) : Qt.rgba(0, 0, 0, 0.20)
    readonly property int menuShadowOffset: 5

    // The Wi-Fi and Battery menus, measured on the design. They are menus of their own kind, laid out as Control Center is
    // rather than as a list of entries: both are 308 across, and everything in them, the
    // lines between groups too, keeps 14 from the panel's sides (16 for the lock, which
    // ends 2 further in). Each row's height is counted between the lines, with the menu's
    // padding of 5 at the top and bottom; a baseline is counted from the top of its row.
    readonly property int statusMenuWidth: 308
    readonly property int statusMenuInset: 14
    // At the top, the menu's name in bold 13 ("Wi-Fi", "Battery") on a row of 32, its
    // baseline 21 down; the switch at its end is the kit's regular one (54 by 24), its
    // middle 5.25 above the name's baseline.
    readonly property int statusMenuTitleHeight: 32
    readonly property real statusMenuTitleBaseline: 21
    readonly property real statusMenuSwitchRise: 5.25
    // The name over a group ("Known Networks", "Energy Mode") is 12 and bold, a little
    // smaller than the entries, in the secondary colour, on a row of 22 with its baseline
    // 15.5 down. A line of plain information ("No Apps Using Significant Energy") is set
    // the same, in regular type; the one under the Battery menu's name ("Power Source:
    // Battery") sits on a row of 18 with its baseline 12.5 down.
    readonly property int statusMenuHeadingHeight: 22
    readonly property real statusMenuHeadingBaseline: 15.5
    readonly property int statusMenuNoteSize: 12
    readonly property int statusMenuSubtitleHeight: 18
    readonly property real statusMenuSubtitleBaseline: 12.5
    // A network, or Low Power: a row of 32 with a disc of 26 at its start, its middle on
    // the row's; the disc is the label's colour at a tenth, or the accent with the sign
    // in white for the network joined (or the mode that is on). The name starts 48 from
    // the panel's edge, its baseline 21.5 down. A lock 12.5 high and 9 wide (SF's, filled,
    // drawn in a square of 13) ends the row of a network that wants a password, 16 short of
    // the panel's edge, so its square 14.
    readonly property int statusMenuRowHeight: 32
    readonly property real statusMenuRowBaseline: 21.5
    readonly property int statusMenuDisc: 26
    readonly property int statusMenuNameEdge: 48
    readonly property real statusMenuLockSize: 13
    readonly property int statusMenuLockEnd: 14
    // The Wi-Fi sign in a network's disc is 15 by 11 (the bar's at 0.9), its middle a
    // point under the disc's. The battery in Low Power's is SF's empty battery 19.5
    // across (9 high), its case at half the colour of what is left in it: a bar 3 by 4,
    // 2.5 in from the case's start.
    readonly property real statusMenuWifiScale: 0.9
    readonly property real statusMenuWifiDrop: 1
    readonly property real statusMenuBatterySize: 19.5
    readonly property real statusMenuBatteryLeft: 2.5
    readonly property real statusMenuBatteryFillWidth: 3
    readonly property real statusMenuBatteryFillHeight: 4
    // "Other Networks" is a heading that can be pressed: a chevron 6 by 10 at its end,
    // 14.5 short of the panel's edge, pointing right, and down while the other networks
    // are shown under it.
    readonly property real statusMenuChevronEnd: 15
    // The last entry, "Wi-Fi Settings…" on a row of 24 and "Battery Settings…" on one of
    // 22, its name a point above the row's middle in both.
    readonly property int networkSettingsHeight: 24
    readonly property int batterySettingsHeight: 22
    readonly property int statusMenuSettingsRise: 1
    // How much of a long network name is shown.
    readonly property int networkNameWidth: 200

    // The screen saver: how far a picture grows as it drifts and how long one way takes,
    // in milliseconds, and the time shown over it (its hours as the menu bar's clock writes
    // them).
    readonly property real saverDrift: 1.08
    readonly property int saverDriftTime: 40000
    readonly property color saverClock: "#ffffff"
    readonly property color saverClockShadow: Qt.rgba(0, 0, 0, 0.25)
    readonly property int saverClockSize: 124
    readonly property real saverClockTop: 0.08

    // Search: the panel, its search field, the list of what was found and the grid of
    // every app. The kit has no Search; everything here is measured from the design
    // at 2x.
    // What is said beside the main thing: the words in an empty field, the signs in it,
    // a result's kind. Measured #5b6064 on the field's #e8eef3: black at 0.6.
    readonly property color searchDim: dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.60)
    // Behind the result Return would start, until one is picked with the arrows or the
    // pointer; the picked one has the accent colour. Also behind a thing pointed at.
    // Measured #cad5d7 on #e6f2f0: black at 0.12.
    readonly property color searchQuiet: dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.12)
    readonly property color searchHairline: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)
    // Search is whiter than other glass: over the same picture the field is #e6edf3
    // where the picture round it is #bac2cd (white at ~0.65 over it); the shell's glass
    // alone gave ~0.52 in round 5. This is laid over the glass for it.
    readonly property color searchWash: dark ? Qt.rgba(1, 1, 1, 0.0) : Qt.rgba(1, 1, 1, 0.30)
    // Its edge: one faint line of light along the top and left, a tenth white, and no
    // dark line, from the design's views at 2x.
    readonly property color searchRim: Qt.rgba(1, 1, 1, 0.10)
    // How far down the screen its top is, as a part of the screen's height (191 of 900).
    readonly property real searchTop: 0.21
    // The field alone: 640 wide, a capsule 56 high. With the round mode buttons beside
    // it the field is shorter and the whole stays 640: four buttons, as the design has,
    // 388 + 4 x 63.
    readonly property int searchWidth: 640
    readonly property int searchRadius: 28
    readonly property int searchFieldHeight: 56
    // The field's part of a panel with something under it: the same 56, to the hairline.
    readonly property int searchHeadHeight: 56
    // Measured on the design's Search screens at 2x: the
    // buttons 51 across, 12 apart; the words in the field 24; a row's highlight's corners
    // 13; over a picture in the light look about three tenths white.
    readonly property int searchButtonSize: 51
    readonly property int searchButtonGap: 12
    readonly property int searchButtonCount: 4
    readonly property int searchShortWidth: searchWidth - searchButtonCount * (searchButtonSize + searchButtonGap)
    // A button's sign (its lines fill 18 of the 24 it is drawn on, so 30 makes a sign
    // about 23 across, as measured), and the field's Store sign in the Applications
    // view (24 x 21). A chosen button is the accent (#438bf7 on glass).
    readonly property int searchButtonGlyph: 30
    readonly property int searchHeadGlyph: 32
    // The keys of a mode, at the end of the field while it is chosen or pointed at:
    // two keycaps 18 square, 4 apart, 20 from the field's end.
    readonly property int searchKeySize: 18
    readonly property int searchKeyGap: 4
    readonly property int searchKeyRadius: 5
    readonly property int searchKeyTextSize: 11
    readonly property color searchKeyFill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color searchKeyText: dark ? Qt.rgba(1, 1, 1, 0.75) : Qt.rgba(0, 0, 0, 0.75)
    // Where the sign at the start of the field is (its middle 32 in), how large, and
    // where the text starts.
    readonly property int searchInset: 20
    readonly property int searchIconSize: 23
    readonly property int searchTextLeft: 60
    readonly property int searchTextSize: 24
    // The field's text and a result's name are a weight up from the font's regular:
    // measured on the design, the field's word
    // carries the ink of Inter's medium (its regular a fifth less), and drawn 0.3 closer is
    // as wide (134.5 there, 138 here without) and as tall (23.5, 23). Inter Display, the
    // display cut, comes out 1.5 lower.
    readonly property int searchTextWeight: Font.Medium
    readonly property real searchTextSpacing: -0.3
    // What is said after the completion (" — Open"), and the caret (white on dark
    // glass, the accent on light).
    readonly property int searchHintSize: 15
    readonly property int searchCaretWidth: 2
    // The list of what was found: the room above and below it, a row, the highlight's
    // distance from the panel's sides, and how many rows show before it scrolls.
    // Measured in the design's search for "chess": rows 56 apart, the
    // highlight 10 in from the panel's sides with corners of 18 (the panel's 28 less
    // those 10), an icon 32 with its left 19 in, the name from 70 in. Six and a half rows
    // show before it scrolls (the panel then 466 high), the half row saying there is more.
    readonly property int searchListPadding: 10
    readonly property int searchRowHeight: 56
    readonly property int searchRowInset: 10
    readonly property int searchRowRadius: 18
    readonly property int searchRowIcon: 32
    readonly property int searchRowIconLeft: 19
    readonly property int searchRowTextLeft: 70
    readonly property int searchRowTextSize: 17
    readonly property int searchRowKindSize: 13
    // The line under a file's name that says what its text matched.
    readonly property int searchSnippetSize: 12
    readonly property real searchRowsShown: 6.5
    // A search of everything lists at most so many of each: apps, files, copies.
    readonly property int searchMostApps: 6
    readonly property int searchMostFiles: 12
    readonly property int searchMostCopies: 6
    // Settings' panes and open windows a search of everything lists at most.
    readonly property int searchMostPanes: 4
    readonly property int searchMostWindows: 4
    // And WaveOS's own actions (Actions).
    readonly property int searchMostActions: 3
    // Files' chips name the apps its files open in, at most four, before their kinds; and
    // each file in its grid has its app's icon at its picture's lower right, 14 across.
    readonly property int searchMostOpenerChips: 4
    readonly property int searchOpenerBadge: 14
    // A file's picture lies on a white frame this wide.
    readonly property real searchPictureFrame: 2
    // What Return does to the marked row, at its end: "Search Chess" in 12 pt, 8 before
    // a keycap 18 high with 6 each side of its word, corners 5, nearly white on the
    // shaded row; the keycap's right 19 in from the panel's.
    readonly property int searchHitTextSize: 12
    readonly property int searchHitGap: 8
    readonly property int searchHitKeyHeight: 18
    readonly property int searchHitKeyPadding: 6
    readonly property int searchHitKeyRadius: 5
    readonly property int searchHitKeyTextSize: 12
    readonly property color searchHitKeyFill: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.60)
    // The marked one's picture at the field's end: 26 across, its right 19 in, or 15
    // short of the "..." button where there is one.
    readonly property int searchTopIconSize: 26
    readonly property int searchTopIconGap: 15
    // What the field completes the words with sits on a soft lighter capsule: 30 high,
    // corners 8, reaching 10 past the end of " — Open".
    readonly property int searchCompletionHeight: 30
    readonly property int searchCompletionRadius: 8
    readonly property int searchCompletionPadding: 10
    readonly property color searchCompletionFill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.35)
    // The chips under the field (the categories found, or the kinds of file): from the
    // field's line to the line under them 11 + 24 + 10; in a search of everything there
    // is no line under them, and the rows start 47 under the field's line.
    readonly property int searchChipsHeight: 45
    readonly property int searchHitsTop: 47
    // The Applications view: a panel 844 x 577, kept this far above the screen's foot
    // (the Dock) where the screen is too low for all of it.
    readonly property int searchAppsWidth: 844
    readonly property int searchAppsHeight: 577
    readonly property int searchAppsFoot: 64
    // Its "..." button at the end of the field: a ring 20 across, its middle 31 in; and
    // the menu it opens, which hangs this far over the field's foot and the panel's end.
    readonly property int searchMoreSize: 20
    readonly property int searchMoreInset: 31
    readonly property int searchMoreMenuOverlap: 10
    // The kinds of app, between two hairlines: 10 + 24 + 10. Each a white rounded tab,
    // 15 pt words with 8.5 each side, never narrower than 73, 9 apart. The one the view
    // is narrowed to is the accent.
    readonly property int searchKindsHeight: 44
    readonly property int searchKindHeight: 24
    readonly property int searchKindRadius: 8
    readonly property int searchKindPadding: 9
    readonly property int searchKindMinWidth: 73
    readonly property int searchKindSpacing: 9
    // Their words drawn 0.3 closer, as Inter's 15 is everywhere (Tokens.textSpacing):
    // measured on the design, without it all six
    // came out 3 to 4% wider than the design's ("Utilities" 51 against 49.5).
    readonly property int searchKindTextSize: 15
    // A row of them that is to fill its width sets its words smaller to fit, but no smaller.
    readonly property int searchKindSmallest: 12
    readonly property color searchKindFill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.60)
    readonly property color searchKindText: dark ? Qt.rgba(1, 1, 1, 0.60) : Qt.rgba(0, 0, 0, 0.55)
    // The icons: seven columns 112.5 apart from 20 in, rows 102 apart; an icon 60, its
    // top 18 under the line above, its name 13 pt with the baseline 22 under the icon.
    readonly property int searchColumns: 7
    readonly property real searchCellWidth: 112.5
    readonly property int searchGridInset: 20
    readonly property int searchCellHeight: 102
    readonly property int searchCellIcon: 60
    readonly property int searchCellIconTop: 18
    readonly property int searchCellBaseline: 22
    readonly property int searchCellTextSize: 13
    readonly property int searchCellRadius: 12
    // The suggested row over all of them, to its hairline; the grid starts 4 under that.
    readonly property int searchSuggestedHeight: 116
    readonly property int searchGridTop: 4
    // Files (Ctrl+2), measured frame by frame on the design: a panel 550
    // high; a grid of five columns 120 apart from 20 in, rows 127 apart. In a cell the
    // highlight is a square of 78 with corners 10, 10 under the cell's top, the picture
    // 64 in its middle, the name 13 pt in two lines 17 apart, the first baseline 27
    // under the picture. With nothing typed, Suggestions and Recents: the title 13 pt
    // bold with its baseline 25 under the line, the pictures' tops 40 under it, and the
    // next line 162 under the last.
    readonly property int searchFilesHeight: 550
    readonly property int searchFileColumns: 5
    readonly property int searchFileCellWidth: 120
    readonly property int searchFileCellHeight: 127
    readonly property int searchFileMark: 78
    readonly property int searchFileMarkTop: 10
    readonly property int searchFileMarkRadius: 10
    readonly property int searchFileIcon: 64
    readonly property int searchFileNameTop: 95
    readonly property int searchFileNameLine: 17
    readonly property int searchFileNameSize: 13
    readonly property int searchSectionTitleSize: 13
    readonly property int searchSectionBaseline: 25
    readonly property int searchSectionCellsTop: 23
    readonly property int searchSectionHeight: 162
    // Clipboard (Ctrl+3), in the design: rows 56 apart, each a page 26 x 34
    // with its left 22 in; the copy's first line 15 pt, its baseline 24 under the row's
    // top, and "Text · Copied 9:59 AM" 13 pt dim at 44; a round button 26 across, its
    // middle 31 in from the end, puts it back on the clipboard. With nothing kept, "No
    // Items" in the middle of 92 under the field.
    readonly property int searchPageWidth: 26
    readonly property int searchPageHeight: 34
    readonly property int searchPageLeft: 22
    readonly property int searchCopyTitleSize: 15
    readonly property int searchCopyTitleBaseline: 24
    readonly property int searchCopyNoteSize: 13
    readonly property int searchCopyNoteBaseline: 44
    readonly property int searchCopyButton: 26
    readonly property int searchCopyButtonInset: 31
    readonly property int searchCopyButtonGlyph: 15
    // Its disc is filled, black at 17% over the glass ((140, 175, 240) where the glass is
    // (168, 204, 255)), its sign solid and dark ((37, 48, 69)), measured on the design's
    // Clipboard; light on dark glass in Dark.
    readonly property color searchCopyButtonFill: dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.17)
    readonly property color searchCopyButtonInk: dark ? Qt.rgba(1, 1, 1, 0.9) : Qt.rgba(37 / 255, 48 / 255, 69 / 255, 1)
    readonly property int searchEmptyHeight: 92
    readonly property int searchEmptyTextSize: 15
    // The mode buttons coming out of the field: the field narrows cleanly and the
    // buttons ease out from under its end, one just after another. All from Motion.
    readonly property int searchSqueezeTime: Motion.spatial
    readonly property int searchButtonsTime: Motion.control
    readonly property int searchButtonsDelay: Motion.reduced ? 0 : 40
    readonly property int searchButtonsStagger: Motion.reduced ? 0 : 25
    // The buttons come out once the pointer is this near the field, and stay out until
    // Search is put away.
    readonly property int searchRevealReach: 60
    // Put away: what is on the glass goes at once and the glass fades out, shrinking a
    // touch.
    readonly property int searchLeaveTime: Motion.instant
    readonly property real searchLeaveScale: 0.99
    // The panel growing and shrinking, and the Applications view opening out of the field:
    // decelerating size changes, never going past their mark.
    readonly property int searchExpandTime: Motion.spatial
    readonly property var searchExpandCurve: Motion.outCubicCurve
    readonly property int searchCollapseTime: Motion.control
    readonly property var searchCollapseCurve: Motion.outCubicCurve
    readonly property int searchFaceTime: Motion.spatial
    readonly property var searchFaceCurve: Motion.outCubicCurve
    readonly property int searchFaceShutTime: Motion.control

    // Control Center. The kit has none.
    // Where each figure comes from is in refs/controlcenter/NUMBERS.md.
    //
    // Control Center has no panel: separate glass tiles lie on a grid of four columns.
    // A round tile is one unit across, a toggle with its name two, a slider all four.
    readonly property int controlUnit: 64
    readonly property int controlGap: 12
    readonly property int controlWidth: 4 * controlUnit + 3 * controlGap
    // How far the tiles keep from the screen's right edge and from the menu bar.
    // Measured on the design: the tiles
    // end 14 points from the right edge, and the first thing under the menu bar (there,
    // the capsule of what used the camera or screen lately) starts 6 points below it.
    // The grid itself measured 64-point units 12 apart, as here.
    readonly property int controlEdge: 14
    readonly property int controlTop: 6
    // A tile one unit high is a capsule. These are the corners of a slider's tile and
    // of the tile two units high: measured on the design, the two-unit tile's
    // corner bends exactly as a one-unit capsule's does, 32, and a slider's as 24.
    readonly property int controlSliderRadius: 24
    readonly property int controlLargeRadius: 32
    // The tiles are dark glass with white signs on them in either look, over anything:
    // measured on the design, its tiles stay the
    // clear dark glass with white names over a white screen, only lighter for what shows
    // through.
    readonly property bool controlOnDark: true
    // Dark tiles are the clear kind of dark glass, which lets the picture's colours
    // through as WaveOS's tiles do, in either look: the design keeps the same glass, rim
    // and shadow in Dark mode, and only the tint is darker.
    readonly property bool controlClear: controlOnDark
    // The design's colours for what lies on the tiles: its dark palette's whenever they
    // are dark (names, signs, a thing switched on), whatever the look.
    readonly property Palette controlColors: controlOnDark ? Tokens.darkColors : Tokens.lightColors
    // The blue of a thing switched on: the kit's own tint, not the accent chosen.
    readonly property color controlBlue: controlColors.controlsTint
    // The disc at the start of a toggle, and the sign on it: white with a blue sign
    // when on, faint with a white sign when off. A round tile that is on is filled
    // the same way.
    readonly property int controlDisc: 36
    readonly property int controlDiscInset: 14
    readonly property int controlDiscGap: 8
    // The room kept at the end of a toggle's name.
    readonly property int controlNameEnd: 10
    readonly property int controlDiscSign: 20
    readonly property int controlRoundSign: 22
    // Off, measured on the design: white at a quarter
    // over the tile, 87 where the tile is 31.
    readonly property color controlDiscOff: controlOnDark ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color controlDiscOn: controlOnDark ? controlColors.labelsWhite : controlBlue
    readonly property color controlSignOn: controlOnDark ? controlBlue : controlColors.labelsWhite
    // Dark Mode's round tile is the one lit tile with no blue: measured on the design, its disc is
    // white, 255, and its half-filled circle pure black, 0, the same sign in the other
    // colour from when it is off.
    readonly property color controlAppearanceSignOn: "#000000"

    // The words on the tiles. Measured on the design: each word's inked width and height, where its ink starts from the
    // tile's corner, and how much ink it carries. WaveOS sets these in the
    // system's font, Inter, at the size, weight and spacing that give the design's widths,
    // heights and stroke weight: the titles are
    // Inter's bold at 12 pixels (at 13, semibold, they come out 7% wider and 0.6 taller,
    // and lighter), the second lines its regular at 11.
    // Display and Sound: "Display" 42.0 by 11.7 from (16.9, 13.5), "Sound" 36.0 by 9.3
    // from (16.5, 13.9), baseline 23; white at 0.95 (244 where the tile is 31). Here
    // 42 by 12, and 37 by 9, with the design's ink to 1%.
    readonly property font controlLabel: Qt.font({ pixelSize: 12, weight: 700, letterSpacing: -0.1 })
    readonly property int controlLabelX: 16
    readonly property int controlLabelY: 10
    readonly property color controlLabelInk: Qt.rgba(1, 1, 1, 0.95)
    // A toggle's name: "Bluetooth" 55.6 by 9.2 from (56.9, 19.4), "Wi-Fi" 30.1 by 9.5,
    // baseline 28.5; white at 0.85 (221). Here 55 and 31 wide, 9 high, with the design's ink
    // to 1%.
    readonly property font controlName: Qt.font({ pixelSize: 12, weight: 700, letterSpacing: 0 })
    readonly property int controlNameX: 56
    readonly property int controlNameY: 16
    readonly property color controlNameInk: Qt.rgba(1, 1, 1, 0.85)
    //   Its second line: "Everyone" 46.7 by 10 from (56.9, 36.5), "On" 13.7 by 8.3,
    //   baseline 44.5; white at 0.62 (171). Here, 0.15 closer as Inter's 11 is drawn
    //   everywhere (Tokens.textSpacing), 47 by 11 and 14 by 9.
    readonly property font controlDetail: Qt.font({ pixelSize: 11, weight: 400, letterSpacing: -0.15 })
    readonly property int controlDetailY: 32
    readonly property color controlDetailInk: Qt.rgba(1, 1, 1, 0.62)
    //   "Not Playing" 65.6 by 11.7 from (14.9, 74.5); white at 0.9 (233). Here 66 by 12.
    readonly property font controlPlayingName: Qt.font({ pixelSize: 12, weight: 700, letterSpacing: 0 })
    readonly property int controlPlayingX: 14
    readonly property int controlPlayingY: 71
    readonly property color controlPlayingInk: Qt.rgba(1, 1, 1, 0.90)
    //   "Edit Controls" 71.6 by 9.3, 7.3 down its capsule; white at 0.55 (155). Here 72
    //   by 9.
    readonly property font controlEditFont: Qt.font({ pixelSize: 12, weight: 400, letterSpacing: 0.1 })
    readonly property int controlEditTextY: 4
    readonly property color controlEditInk: Qt.rgba(1, 1, 1, 0.55)

    // The signs on the sliders and where the tracks lie (see controlTrack), measured on
    // the design: the track's middle 42 points down; Display's from 36 in to
    // 38 from the end, its small sun's middle 23 in, the large one's 24 from the end;
    // Sound's from 34 in, its speaker's middle 21 in.
    readonly property int controlTrackMiddle: 42
    readonly property int controlDisplayTrackStart: 36
    readonly property int controlDisplayTrackEnd: 38
    readonly property int controlDisplayLowX: 23
    readonly property int controlDisplayLowSign: 16
    readonly property int controlDisplayHighX: 24
    readonly property int controlDisplayHighSign: 18
    readonly property int controlSoundTrackStart: 34
    readonly property int controlSoundTrackEnd: 43
    readonly property int controlSoundLowX: 21
    readonly property int controlSoundLowSign: 16
    readonly property int controlSoundHighX: 26
    readonly property int controlSoundHighSign: 22
    // A slider: a track with no knob, the part up to its value filled (WaveOS's Control
    // Center slider, which the kit's Slider is not). Measured on the design: the track 4 points high, its middle 42 points
    // down the tile, the fill solid white, the rest white at 0.16 over the glass (66 where
    // the tile is 31). Thicker while dragged (not measured).
    readonly property int controlTrack: 4
    readonly property int controlTrackOver: 4
    readonly property int controlTrackHeld: 6
    readonly property color controlTrackBack: controlOnDark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
    readonly property color controlTrackFill: controlOnDark ? Qt.rgba(1, 1, 1, 1) : controlBlue
    // What is playing: its picture, and the signs that play, pause and skip. Measured on
    // the design: the picture 40 points square with
    // corners of 10, 14 in from the tile's corner; with nothing playing, its place white
    // at 0.08 over the tile (49 where the tile is 31).
    readonly property int controlArt: 40
    readonly property int controlArtRadius: 10
    readonly property color controlArtEmpty: controlOnDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
    // The signs under it, measured on the design: play 18 by 20 points, the
    // skips 22 by 12.5, their middles 111 down the tile and 29.5, 71 and 111 in (here 30,
    // to keep the sign on whole pixels).
    readonly property int controlPlaySign: 24
    readonly property int controlPlayMiddle: 111
    readonly property int controlBackwardX: 30
    readonly property int controlPlayX: 71
    readonly property int controlForwardX: 111
    readonly property real controlPlayIdle: 0.62
    readonly property real controlSkipIdle: 0.29
    readonly property int controlSkipSign: 22
    // The button under the tiles.
    readonly property int controlEditHeight: 24
    readonly property int controlEditPadding: 10
    // A tile pressed shrinks a little and settles back without going past its size.
    readonly property real controlPressScale: 0.96
    readonly property int controlReleaseTime: Motion.control
    readonly property var controlReleaseCurve: Motion.outCubicCurve

    // Control Center's edit mode, which Edit Controls opens: the tiles stay where they are,
    // each with a badge that takes it away and with empty places under them, and a large
    // panel of glass to their left holds every control there is to add (ControlGallery.qml).
    // Measured on the design, halved to points.
    //
    // The badge at each tile's top left corner: a light disc 20 points across, its middle 8
    // in and 7 down from the tile's corner, whatever the tile's shape; a dark bar 8 by 2 on
    // it. The disc is (204, 221, 233), the bar (62, 66, 70).
    readonly property int controlEditBadge: 20
    readonly property int controlEditBadgeX: 8
    readonly property int controlEditBadgeY: 7
    readonly property color controlEditBadgeFill: Qt.rgba(204 / 255, 221 / 255, 233 / 255, 1)
    readonly property int controlEditBadgeBar: 8
    readonly property color controlEditBadgeInk: Qt.rgba(62 / 255, 66 / 255, 70 / 255, 1)
    // The empty places: round, one unit across, on the tiles' own grid, two rows of them
    // under the last tile (the first 12 under it, as a tile would be). The design's are clear glass
    // that lets through mostly the blue of what is behind; here a faint white.
    readonly property int controlEditSpareRows: 2
    readonly property color controlEditSpare: dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.16)
    // The tiles moving out of the way of one dragged among them, and the panel coming and
    // going (not measured: as quick as a menu's highlight, a little slower for the panel).
    readonly property int controlEditMoveTime: Motion.control
    readonly property var controlEditMoveCurve: Motion.outCubicCurve
    readonly property int controlEditPanelTime: Motion.control
    readonly property real controlEditPanelScale: 0.98
    readonly property real controlEditDragScale: 1.04

    // The panel: 736 by 767 points, its top 7 under the menu bar (37 down the screen) and its
    // bottom 96 above the screen's bottom, leaving the Dock clear; its right edge 46 short of
    // the tiles. Its corners fit a continuous corner of 27 (0.56 points off on average over
    // the curve; 26 and 28 are further off). Regular glass, as a window's.
    readonly property int controlEditPanelTop: 7
    readonly property int controlEditPanelBottom: 96
    readonly property int controlEditPanelWidth: 736
    readonly property int controlEditPanelGap: 46
    readonly property int controlEditPanelRadius: 27
    // The sidebar: 245 points wide, then a line half a point thick, black at about 0.12
    // ((149, 211, 242) to (123, 186, 217)); drawn here one pixel at half that.
    readonly property int controlEditSidebar: 245
    readonly property color controlEditDivider: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.07)
    // The search field: 204.5 by 27, 20 in from the panel's left and 20 down, round ended,
    // white; focused, a ring 3.5 thick round it of the accent at half ((104, 162, 244) over
    // the glass) and a caret 2 wide in the accent. The magnifying glass's middle 15 in, the
    // placeholder from 29 in, in secondaryLabelColor (127 on white).
    readonly property int controlEditSearchX: 20
    readonly property int controlEditSearchY: 20
    readonly property int controlEditSearchWidth: 205
    readonly property int controlEditSearchHeight: 27
    readonly property real controlEditSearchRing: 3.5
    readonly property color controlEditSearchFill: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 1)
    readonly property int controlEditSearchGlassX: 15
    readonly property int controlEditSearchGlass: 14
    readonly property int controlEditSearchTextX: 29
    readonly property font controlEditSearchFont: Qt.font({ pixelSize: 13, weight: 400 })
    // The categories: rows 46 high from 58 down, set in 20 from either side of the sidebar;
    // the row chosen is a pill of black at 0.1 ((177, 214, 242) to (158, 192, 216)) with
    // corners of 11. Each row's picture 26 square, 30 in from the panel's edge; its name from
    // 68 in, 13-point regular in labelColor (capitals 9.5 high: "Connectivity" 74.5 wide,
    // "All Controls" 68.5).
    readonly property int controlEditRowTop: 58
    readonly property int controlEditRowHeight: 46
    readonly property int controlEditRowInset: 20
    readonly property int controlEditRowRadius: 11
    readonly property int controlEditRowIcon: 26
    readonly property int controlEditRowIconRadius: 6
    readonly property int controlEditRowIconSign: 16
    readonly property int controlEditRowIconX: 30
    readonly property int controlEditRowTextX: 68
    readonly property font controlEditRowFont: Qt.font({ pixelSize: 13, weight: 400 })
    readonly property color controlEditRowChosen: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    // The controls' side: from 17 past the sidebar's line to 18 short of the panel's edge
    // (456 points). At its top a card 169 high, 20 down, black at 0.06 ((182, 214, 242) to
    // (170, 201, 229)) with corners of 7: its title's capitals 33 down and 20.5 in, bold,
    // 11 high; its words under in lines 15 apart, 13-point regular; a picture 200 by 129,
    // 20 in from the card's top and 18 from its right.
    readonly property int controlEditMainX: 17
    readonly property int controlEditMainEnd: 18
    readonly property int controlEditCardY: 20
    readonly property int controlEditCardHeight: 169
    readonly property int controlEditCardRadius: 7
    readonly property color controlEditCard: dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.06)
    readonly property int controlEditCardTextX: 20
    readonly property int controlEditCardTitleY: 28
    readonly property int controlEditCardBodyY: 49
    readonly property font controlEditCardTitle: Qt.font({ pixelSize: 15, weight: 700 })
    readonly property font controlEditCardBody: Qt.font({ pixelSize: 13, weight: 400 })
    readonly property int controlEditCardLine: 15
    readonly property int controlEditPictureWidth: 200
    readonly property int controlEditPictureHeight: 129
    readonly property int controlEditPictureInset: 18
    // The words stop 14 short of the picture.
    readonly property int controlEditCardTextEnd: 14
    // The design's picture is a shot of the edit mode; WaveOS's is a drawing of it on a picture
    // of its own colours, from blue to violet.
    readonly property color controlEditPictureTop: Qt.rgba(92 / 255, 128 / 255, 214 / 255, 1)
    readonly property color controlEditPictureBottom: Qt.rgba(176 / 255, 108 / 255, 196 / 255, 1)
    // A section: its name 13-point semibold (the system's bold at 12, as on the tiles), its
    // capitals 14.5 under the card or 15 under the line before it (here the text 11 under
    // either); the first tile 33 under the capitals (36 under the text's top). Between
    // sections a line 1 point thick across the column, black at about 0.13 ((135, 195, 243)
    // to (108, 170, 218)), 25 under the last name.
    readonly property font controlEditSectionFont: Qt.font({ pixelSize: 12, weight: 700, letterSpacing: -0.1 })
    readonly property int controlEditSectionTop: 11
    readonly property int controlEditSectionGap: 36
    readonly property int controlEditSectionAfter: 25
    readonly property color controlEditSeparator: dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.13)
    // The controls in a section, at the size they are in Control Center, on a grid of six of
    // Control Center's columns set 6 in from the column's sides; each laid in the highest
    // place its columns leave. Its name under it, centred, 11-point regular in labelColor,
    // its capitals 8 under the tile, in lines 14 apart, two at most, as wide as the tile but
    // never wider than 100 ("Tile Windows Left & Right" breaks under a two-unit tile). The
    // next tile 26 under the name, on average.
    readonly property int controlEditColumns: 6
    readonly property int controlEditGridInset: 6
    readonly property font controlEditNameFont: Qt.font({ pixelSize: 11, weight: 400 })
    readonly property int controlEditNameTop: 4
    readonly property int controlEditNameLine: 14
    readonly property int controlEditNameWidth: 100
    readonly property int controlEditItemGap: 26
    // The tiles there lie on the panel's glass, so they are not glass themselves: a shade
    // over it, (75, 156, 205) where the panel is (150, 205, 240).
    readonly property color controlEditPreview: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.30)
    // A control already in Control Center is shown as it is and cannot be added again.
    readonly property real controlEditPlacedOpacity: 1
    // The foot: a line like a section's 68.5 above the panel's bottom; under it the words,
    // 13-point regular, from 20 in on the controls' side, and Done, 60 by 28, round ended,
    // 20 from the panel's right and bottom, in the accent (0, 122, 255), white words.
    readonly property int controlEditFoot: 69
    readonly property int controlEditFootTextX: 3
    readonly property font controlEditFootFont: Qt.font({ pixelSize: 13, weight: 400 })
    readonly property int controlEditDoneWidth: 60
    readonly property int controlEditDoneHeight: 28
    readonly property int controlEditDoneInset: 20
    readonly property font controlEditDoneFont: Qt.font({ pixelSize: 13, weight: 400 })

    // The widgets on the desktop (DesktopWidgets.qml): on the wallpaper, under the windows.
    // Measured on the design, at twice the pixels and halved here.
    // A small widget is a square 164 across, with the continuous corners of a radius of 27.
    readonly property int widgetSize: 164
    readonly property int widgetRadius: 27
    // They lie on a grid that starts at the top right: 16 from the screen's right edge and
    // under the menu bar, and 16 between two of them, across and down.
    readonly property int widgetEdge: 16
    readonly property int widgetTop: 16
    readonly property int widgetGap: 16
    readonly property int widgetPitch: widgetSize + widgetGap
    // The plate of a widget that is not a white card, such as the Clock's: the wallpaper
    // blurred under a neutral grey veil, with a faint light rim and a broad soft shadow
    // (the wallpaper is 10% darker at its edge and back to itself some 30 points out). The
    // veil is fitted as fit.json's materials are, out = k * behind + m, over seven pairs of
    // the wallpaper beside the design's Clock plate and the plate just inside it (10.43.01):
    // k 0.72, m 30, so grey 107 at 28%, which leaves a grey of 128 at 122 and takes the design's
    // plate from the wallpaper's teal to its grey. Black at 12%, as before, left the blue
    // of the wallpaper through.
    readonly property color widgetPlateFill: Qt.rgba(107 / 255, 107 / 255, 107 / 255, 0.28)
    // Asked for as a hair over 1: exactly 1 is taken by the glass effect as "none given",
    // and it then makes the colours as strong as a panel's (windows/glass).
    readonly property real widgetPlateSaturation: 1.01
    readonly property color widgetRimBright: Qt.rgba(1, 1, 1, 0.34)
    readonly property color widgetRimDim: Qt.rgba(1, 1, 1, 0.14)
    readonly property color widgetShadow: Qt.rgba(0, 0, 0, 0.12)
    readonly property int widgetShadowBlur: 40
    readonly property int widgetShadowOffset: 6
    readonly property int widgetShadowRoom: 60
    // A white card (the Calendar's) is wholly white. In Dark the widgets turn dark, as
    // WaveOS's do in the Default widget style: the card, and the Clock's face, take the design's
    // window background (30, 30, 30), measured on the design.
    readonly property color widgetCard: dark ? "#1e1e1e" : "#ffffff"
    // The ink on a widget: near black (28, 28, 30) on the clock, black at 85% for the
    // calendar's days, at 50% for Sundays. In Dark white, white at 85%
    // and at 55%, measured on the design.
    readonly property color widgetInk: dark ? "#ffffff" : "#1c1c1e"
    readonly property color widgetDayInk: dark ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.85)
    readonly property color widgetWeekendInk: dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.50)
    // The the design's red, the month's name and the disc under today (255, 56, 60); in Dark
    // (255, 66, 69), measured on the design.
    readonly property color widgetRed: dark ? "#ff4245" : "#ff383c"
    // The badge that takes a widget away while editing: a light grey disc with a dark
    // dash, the other way round in Dark.
    readonly property color widgetBadgeFill: dark ? "#3a3a3c" : "#ececee"
    readonly property color widgetBadgePressed: dark ? "#48484a" : "#d0d0d2"
    readonly property color widgetBadgeRim: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.18)
    readonly property color widgetBadgeInk: dark ? "#ebebf0" : "#3c3c43"

    // The Clock: a white face 140 across in the middle of the plate; dark in Dark, the
    // Calendar's card colour.
    readonly property real clockFace: 140
    readonly property color clockFaceFill: widgetCard
    // Sixty marks, their outer ends 67 from the middle and 5 long: every fifth near black
    // and 1.5 wide, the others light grey (179) and 1.2 wide.
    readonly property real clockTickOuter: 67.2
    readonly property real clockTickLength: 5.2
    readonly property real clockHourTickWidth: 1.5
    readonly property real clockMinuteTickWidth: 1.2
    // In Dark the light grey marks are as far from the dark face as they are from the
    // white one in Light (76 above it).
    readonly property color clockMinuteTick: dark ? "#6a6a6a" : "#b3b3b3"
    // The hours' figures, their middles 51 from the face's: 11.75 tall, which Inter's
    // bold reaches at 16.
    readonly property real clockNumberRadius: 51
    readonly property real clockNumberSize: 16
    readonly property int clockNumberWeight: Font.Bold
    // The hands: a thin stem 2 wide out to 10 from the middle, then a bar 5.5 wide with a
    // round end, the hour's reaching 39.5 and the minute's 65.5; a black hub 4.25 round.
    readonly property real clockHourHand: 39.5
    readonly property real clockMinuteHand: 65.5
    readonly property real clockHandWidth: 5.5
    readonly property real clockStem: 10
    readonly property real clockStemWidth: 2
    readonly property real clockHub: 4.25
    // The second hand is orange (255, 149, 0), 1 wide, 67 long and 11 behind the middle,
    // over a ring of orange 2.5 round with a white point 1 round at its middle.
    readonly property color clockSecond: "#ff9500"
    readonly property real clockSecondHand: 67
    readonly property real clockSecondTail: 11
    readonly property real clockSecondWidth: 1
    readonly property real clockSecondRing: 2.5
    readonly property real clockSecondPoint: 1

    // The Calendar: the month's name in red caps, its letters 7.5 tall (the design's 11
    // points, bold), starting 18.5 in, their tops 20.5 down; the seven columns' middles
    // 22.25 in and 19.75 apart; the weekdays' letters centred 42.25 down, the first week
    // 61.75 down, and the weeks 19.25 apart. Today is on a red disc 18 across.
    readonly property real widgetCalendarTitleLeft: 18.5
    readonly property real widgetCalendarTitleTop: 20.5
    readonly property real widgetCalendarFirstColumn: 22.25
    readonly property real widgetCalendarColumn: 19.75
    readonly property real widgetCalendarWeekdays: 42.25
    readonly property real widgetCalendarFirstWeek: 61.75
    readonly property real widgetCalendarWeek: 19.25
    readonly property real widgetCalendarToday: 18
    // The weekdays and days are the design's 11 points, but medium: the semibold laid down
    // 40% more ink there than the design's does (measured over two weeks' rows in Noto Sans,
    // whose semibold is its bold; not measured again in Inter).
    readonly property int widgetCalendarWeight: Font.Medium

    // The button under the widgets, "Edit Widgets", and the round one beside it: glass
    // capsules 24 high, 16 under the widgets and centred on them, the label grey (102),
    // its capitals 8 tall (the design's 11 points), with 11.5 of room each side, and the
    // two 8 apart.
    readonly property int widgetButtonHeight: 24
    readonly property int widgetButtonGap: 16
    readonly property real widgetButtonPadding: 11.5
    readonly property int widgetButtonSpacing: 8
    // In Dark the label is light, white at 70%, on the dark glass below.
    readonly property color widgetButtonInk: dark ? Qt.rgba(1, 1, 1, 0.70) : "#666666"
    // Their glass: white at 35% over the blurred wallpaper (206 where the wallpaper is
    // 180), in a dark hairline. In Dark the design's small glass (24, 24, 24 at 42%), in
    // the dark glass's hairline.
    readonly property color widgetButtonFill: dark ? Tokens.darkColors.glassSmall : Qt.rgba(1, 1, 1, 0.35)
    readonly property color widgetButtonHairline: dark ? glassHairline : Qt.rgba(0, 0, 0, 0.14)
    // While editing: the round badge at a widget's top left that takes it away.
    readonly property int widgetBadge: 20

    // The sizes a widget comes in (WidgetCatalog.js), on the grid: a medium widget is two
    // small ones abreast and the gap between, 344 by 164; a large one two each way, 344 by
    // 344. the design's are the same two and four of its small one, and WaveOS's small one is the 164 measured above.
    function widgetWidth(size) {
        return (size === "medium" || size === "large" ? 2 : 1) * widgetPitch - widgetGap;
    }
    function widgetHeight(size) {
        return (size === "large" ? 2 : 1) * widgetPitch - widgetGap;
    }
    // In front of an app's window the desktop's widgets go pale, as the design's do: the plate a grey glass that
    // keeps little of the wallpaper's colour, and all they show in white. Fitted on the
    // Batteries plate there, (141, 152, 174) over a wallpaper of (145, 191, 228): its
    // colours at 0.4 and black at 15% over it.
    readonly property real widgetDimSaturation: 0.4
    readonly property color widgetDimFill: Qt.rgba(0, 0, 0, 0.15)
    readonly property color widgetDimInk: Qt.rgba(1, 1, 1, 0.92)
    readonly property color widgetDimSecondary: Qt.rgba(1, 1, 1, 0.6)
    readonly property int widgetDimTime: Motion.control
    // The gallery's pictures of the glass widgets have no wallpaper behind them, only the
    // gallery's light glass, on which their white would not read: their plate is drawn as
    // it looks over a mid-grey wallpaper, solid.
    readonly property color widgetPreviewFill: dark ? Qt.rgba(72 / 255, 72 / 255, 76 / 255, 1) : Qt.rgba(118 / 255, 124 / 255, 134 / 255, 1)
    // What the newer widgets show, in the design's colours: the Batteries' rings green, red
    // when low (20% and under), on a track of white at 20%; the Weather's sky, a blue that
    // deepens downwards by day (the design's day gradient, about (63, 135, 205) to (40, 95, 170))
    // and night blue after dark.
    readonly property color widgetBatteryFull: "#30d158"
    readonly property color widgetBatteryLow: "#ff453a"
    readonly property color widgetBatteryTrack: Qt.rgba(1, 1, 1, 0.2)
    readonly property color widgetSkyDayTop: Qt.rgba(63 / 255, 135 / 255, 205 / 255, 1)
    readonly property color widgetSkyDayBottom: Qt.rgba(40 / 255, 95 / 255, 170 / 255, 1)
    readonly property color widgetSkyNightTop: Qt.rgba(28 / 255, 38 / 255, 70 / 255, 1)
    readonly property color widgetSkyNightBottom: Qt.rgba(12 / 255, 17 / 255, 36 / 255, 1)
    // A widget's own words: its labels, 11-point semibold and regular, and its large figures.
    readonly property font widgetLabelFont: Qt.font({ pixelSize: 11, weight: 600 })
    readonly property font widgetSmallFont: Qt.font({ pixelSize: 11, weight: 400 })
    readonly property font widgetBodyFont: Qt.font({ pixelSize: 13, weight: 600 })

    // The gallery of widgets, at the bottom of the screen while widgets are edited, made as
    // Control Center's gallery is: a search field and
    // the apps there are widgets from down the side, and beside them each kind in every size
    // it comes in, drawn live at 0.6 of their size with the size's name under each; a line,
    // what to do, and Done at the foot. Not measured itself: WaveOS's widget gallery has every
    // app's widgets and is as large as it needs; this one is 860 by 470, centred, its bottom
    // 96 over the screen's (the Dock clear) and its corners Control Center's panel's 27.
    readonly property int galleryWidth: 860
    readonly property int galleryHeight: 470
    readonly property int galleryRadius: controlEditPanelRadius
    readonly property color galleryFill: dark ? Qt.rgba(0.12, 0.12, 0.13, 0.78) : Qt.rgba(0.97, 0.97, 0.97, 0.80)
    readonly property int galleryBottom: 96
    readonly property int gallerySidebar: 220
    readonly property real galleryPreviewScale: 0.6
    // The kinds down the right: each one's name 13-point semibold and what it shows under
    // it in 11-point secondary, the pictures 12 under that and 22 apart, the size's name
    // 6 under each picture, and 28 between one kind and the next.
    readonly property int galleryKindTop: 20
    readonly property int galleryAboutTop: 18
    readonly property int galleryPreviewTop: 42
    readonly property int galleryPreviewGap: 22
    readonly property int gallerySizeTop: 6
    readonly property int galleryKindGap: 28
    // A widget's options (WidgetEditor.qml): a panel of the gallery's glass beside the
    // widget, 16 from it, 300 by 420, with corners of 20; its rows 40 high, the list's
    // highlight the accent, as a menu's.
    readonly property int widgetEditorGap: 16
    readonly property int widgetEditorWidth: 300
    readonly property int widgetEditorHeight: 420
    readonly property int widgetEditorRadius: 20
    readonly property int widgetEditorPadding: 16
    readonly property int widgetEditorRow: 40
    // A plus over the picture under the pointer: the design's green disc (52, 199, 89).
    readonly property color galleryAdd: "#34c759"

    // Notification Center (NotificationCenter.qml), opened from the clock. Measured on
    // the design. With no
    // notifications it has no panel at all: its widgets lie on the wallpaper in two
    // columns of small widgets, the desktop widgets' size and gap, 16 from the screen's
    // right edge and 16 under the menu bar (the Clock from 1080 to 1244 across, the
    // Calendar from 1260 to 1424, both from 46 to 210 down), and "Edit Widgets" with the
    // round × beside it centred under them as on the desktop.
    readonly property int notificationCenterColumns: 2
    readonly property int notificationCenterEdge: widgetEdge
    readonly property int notificationCenterTop: widgetTop
    readonly property int notificationCenterWidth: notificationCenterColumns * widgetPitch - widgetGap
    // The whole column slides in from and back off to the right, decelerating from the
    // motion tokens.
    readonly property int notificationCenterTime: Motion.spatial
    readonly property var notificationCenterCurve: Motion.outCubicCurve
    // How far it goes: its own width, the edge, and the widgets' shadows, which go too.
    readonly property int notificationCenterTravel: notificationCenterWidth + notificationCenterEdge + widgetShadowRoom
    // Held over the ×, it offers "Clear All Notifications" under it: a capsule of glass 34
    // high, 10 under the × and from 18.5 left of it, holding one entry as a menu holds
    // its own, a capsule 24 high 5 in from its edges, lit in the menus' accent under the
    // pointer, with the menus' 13-point words 11 in from the entry's ends. It comes half a
    // second after the pointer does, at once, and fades over 200 ms 300 ms after the
    // pointer has left it.
    readonly property int notificationClearHeight: 34
    readonly property int notificationClearGap: 10
    readonly property real notificationClearLeft: 18.5
    readonly property int notificationClearInset: 5
    readonly property int notificationClearPadding: 11
    readonly property color notificationClearFill: dark ? Tokens.darkColors.glassSmall : Qt.rgba(1, 1, 1, 0.45)
    readonly property color notificationClearInk: dark ? "#ffffff" : "#1c1c21"
    readonly property int notificationClearWait: 500
    readonly property int notificationClearLinger: 300
    readonly property int notificationClearFadeTime: Motion.control

    // The Force Quit Applications window (ForceQuit.qml). After the design's, drawn from
    // memory of it, not measured yet: a small window
    // with only a title bar, so the smaller corners of such a window, a line of words over
    // a white list of the apps, and the key's hint beside the Force Quit button under it.
    readonly property int forceQuitWidth: 420
    readonly property int forceQuitRadius: 16
    readonly property int forceQuitShadowRoom: 64
    readonly property int forceQuitTitleHeight: 32
    readonly property int forceQuitControlsInset: 12
    readonly property int forceQuitPadding: 20
    readonly property int forceQuitTextTop: 4
    readonly property int forceQuitSpacing: 12
    readonly property int forceQuitListHeight: 228
    readonly property int forceQuitListRadius: 6
    readonly property int forceQuitListInset: 4
    readonly property int forceQuitRowHeight: 24
    readonly property int forceQuitRowRadius: 5
    readonly property int forceQuitRowPadding: 6
    readonly property int forceQuitIconSize: 18
    readonly property int forceQuitIconGap: 6

    // A dialog of the shell's own, such as the one that offers an update. It is the
    // design's Alert; these are what the shell adds. The shade over the screen behind
    // it (the design's alert dims nothing).
    readonly property color dialogShade: dark ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(0, 0, 0, 0.08)
    // Wider than the design's 260, with something long to read in it, such as what a
    // release says about itself.
    readonly property int dialogWideWidth: 380
    // How long Shut Down, Restart and Log Out wait for an answer before they go ahead, as
    // WaveOS's do.
    readonly property int leaveSeconds: 60
    // The power button's question, wide enough for its four buttons side by side.
    readonly property int leaveWideWidth: 484
    // The tile drawn in the room the design gives an alert's icon.
    readonly property int dialogMarkTile: 52
    // What a release says about itself: the box's height and the room inside it, how far
    // a list's entries are set in from their marks, the room between lines, and above a
    // heading that is not first.
    readonly property int dialogNotesHeight: 190
    readonly property int dialogNotesPadding: 8
    readonly property int dialogNotesIndent: 16
    readonly property int dialogNotesSpacing: 4
    readonly property int dialogNotesHeadingGap: 6

    // ---- Glass ---------------------------------------------------------------------
    // The material every panel of the shell is made of (Glass.qml): what is behind the
    // panel blurred by the window manager, and over that a tint, a bright rim and a
    // shadow. Its parts are the design system's; these figures are the shell's, matched
    // to the design where the kit's Liquid Wave gives only plain
    // fills and leaves out the hairline, the sheen and the solid fill.

    // The tint over the blur. Measured on the design itself. Inside, its glass
    // comes out as a straight line of what is behind, out = k × behind + m, the colours
    // then made stronger with the brightness kept; which is a fill of colour m / (1 - k)
    // at opacity 1 - k over a backdrop made more colourful (glassSaturation), with no
    // other change (glassContrast 1).
    // Regular, for anything with text on it (menus, Search, dialogs): WaveOS's frosted
    // milk (246, 247, 250) in Light and slate (32, 34, 40) in Dark, the same tints the
    // design module's Liquid Glass uses, so shell panels and app surfaces match.
    readonly property color glassFill: dark ? Qt.rgba(32 / 255, 34 / 255, 40 / 255, 0.66)
                                            : Qt.rgba(246 / 255, 247 / 255, 250 / 255, 0.64)
    // Clear lets most of what is behind through. Only for small things with bold content
    // over a picture, never for a panel of text. The dark kind is Control Center's tiles,
    // a thinner cut of the same slate; the light kind a thin milk glass.
    readonly property color glassFillClear: dark ? Qt.rgba(32 / 255, 34 / 255, 40 / 255, 0.50)
                                                 : Qt.rgba(246 / 255, 247 / 255, 250 / 255, 0.36)
    // What the glass is filled with where the window manager does not blur (no
    // compositing, or the blur effect turned off): nearly solid, so text stays readable.
    readonly property color glassFillSolid: dark ? Qt.rgba(28 / 255, 29 / 255, 32 / 255, 0.97)
                                                 : Qt.rgba(245 / 255, 245 / 255, 247 / 255, 0.97)
    // How much of a panel's own colour (Glass.tint) is mixed into the fill.
    readonly property real glassTintStrength: 0.55

    // What is behind the glass, besides blurred: its colours made stronger, brightness
    // kept, by as much as the design makes them (same measurements): Regular 2.3 times in
    // both looks, Control Center's tiles 2.0. Contrast stays 1: WaveOS's glass is a straight
    // line of what is behind, which the fill alone gives. Intensity is not read by WaveOS's
    // glass effect (windows/glass); it stays 1.
    readonly property real glassSaturation: 2.3
    readonly property real glassSaturationClear: 1.98
    readonly property real glassIntensity: 1.0
    readonly property real glassContrast: 1.0
    // A panel fading away stops being blurred behind once it is fainter than this. The
    // window manager's blur cannot fade; this is where it is let go.
    readonly property real glassBlurFloor: 0.4

    // The faint milk light along the top of the pane, fading out down it, as WaveOS's
    // Liquid Glass has it: a part of the panel's height.
    readonly property color glassSheen: dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.14)
    readonly property real glassSheenReach: 0.32

    // The bright rim along the edge, where glass catches the light: its width, and its
    // colour where it is brightest (the top left and bottom right corners) and where
    // it is dimmest (the other two). One crisp point of specular light, bright in Light
    // and quiet in Dark, matching the design module's GlassFace.
    readonly property real glassRimWidth: 1
    readonly property color glassRimBright: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.78)
    readonly property color glassRimDim: dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.34)
    // The fainter band just inside the rim, which gives the edge its thickness.
    // Clear glass, measured on the tiles of a real Control Center (same
    // measurements), the same in Light and Dark. Its rim: one point of white, about four
    // tenths where it faces the bottom right, a third along the top and bottom, a tenth at
    // the bottom left (GlassFace lights it by the way it faces).
    readonly property color glassRimClearBright: Qt.rgba(1, 1, 1, 0.42)
    readonly property color glassRimClearDim: Qt.rgba(1, 1, 1, 0.10)
    // Inside the rim: nothing. A real Control Center tile is its flat colour from the rim
    // in; the shadow and glow once drawn here were read off press pictures.
    readonly property color glassInnerShadowClear: Qt.rgba(0, 0, 0, 0)
    readonly property real glassInnerShadowClearDepth: 10
    readonly property color glassInnerGlowClear: Qt.rgba(1, 1, 1, 0)
    readonly property real glassInnerGlowClearDepth: 5
    // Its shadow: wide and faint. Round Control Center the backdrop is about a tenth darker
    // at the tiles' edge, fading out over some 130 points; no tight shadow under the edge.
    readonly property color glassShadowClear: Qt.rgba(0, 0, 0, 0.22)
    readonly property int glassShadowClearOffset: 4
    readonly property int glassShadowClearBlur: 128
    readonly property int glassShadowClearRoom: 190
    readonly property real glassInnerWidth: 1
    // None: on a real menu the rim is the whole edge, one point, and the fill starts
    // straight after it.
    readonly property color glassInnerBright: Qt.rgba(1, 1, 1, 0)
    readonly property color glassInnerDim: Qt.rgba(1, 1, 1, 0)
    // The hairline round the outside, which keeps the edge visible where what is
    // behind is as light, or as dark, as the glass: WaveOS's border hairline, a tenth
    // black in Light and a touch of white in Dark.
    readonly property color glassHairline: dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.10)

    // The shadow under a panel: a wide soft one moved down a little, and a tight one
    // right under the edge. Blur is counted as CSS counts it (twice the sigma).
    // Measured under a real menu over white: the backdrop about a sixth darker just
    // below the edge (less above, so it is moved down), gone some 24 points out; in Dark
    // only a little stronger. The hairline is the tight part, so no contact shadow.
    readonly property color glassShadow: dark ? Qt.rgba(0, 0, 0, 0.30) : Qt.rgba(0, 0, 0, 0.20)
    readonly property int glassShadowOffset: 4
    readonly property int glassShadowBlur: 16
    readonly property color glassContactShadow: Qt.rgba(0, 0, 0, 0)
    readonly property int glassContactOffset: 1
    readonly property int glassContactBlur: 3
    // The clear room a window must leave round a panel for that shadow: above, at each
    // side, and below. With less, the shadow is cut off where the window ends.
    readonly property int glassShadowTop: 18
    readonly property int glassShadowSide: 24
    readonly property int glassShadowBottom: 32

    // Dark glass's figures again, for glass that is dark in the light look too
    // (Glass.dark): the same as the dark sides of those above.
    readonly property color glassFillDark: Qt.rgba(32 / 255, 34 / 255, 40 / 255, 0.66)
    readonly property color glassFillClearDark: Qt.rgba(32 / 255, 34 / 255, 40 / 255, 0.50)
    readonly property color glassFillSolidDark: Qt.rgba(28 / 255, 29 / 255, 32 / 255, 0.97)
    readonly property real glassIntensityDark: 1.0
    readonly property real glassContrastDark: 1.0
    readonly property color glassSheenDark: Qt.rgba(1, 1, 1, 0.06)
    readonly property color glassRimBrightDark: Qt.rgba(1, 1, 1, 0.22)
    readonly property color glassRimDimDark: Qt.rgba(1, 1, 1, 0.06)
    readonly property color glassInnerBrightDark: Qt.rgba(1, 1, 1, 0)
    readonly property color glassInnerDimDark: Qt.rgba(1, 1, 1, 0)
    readonly property color glassHairlineDark: Qt.rgba(1, 1, 1, 0.13)
    readonly property color glassShadowDark: Qt.rgba(0, 0, 0, 0.30)
    readonly property color glassContactShadowDark: Qt.rgba(0, 0, 0, 0)

    // ---- Motion ---------------------------------------------------------------------
    // How panels come and go. Every time and curve below is one of WaveOS.Design's Motion
    // tokens (instant 100, control 180, spatial 260, workspace 320 ms, all OutCubic),
    // which collapse to 0 when Reduce Motion is on. The names stay because the shell's
    // components read them from Look. Nothing here overshoots, springs or bounces; a panel
    // that settles grows from at most 0.98 of its size to 1, never past it.
    //
    // A curve is the six numbers Easing.BezierSpline takes, or the tokens' own curve.

    // A menu is there at once, and fades out when it goes.
    readonly property int menuAppearTime: 0
    readonly property int menuFadeTime: Motion.control
    readonly property var menuFadeCurve: Motion.outCubicCurve
    // The entry chosen in a menu blinks off and on once before the menu goes. Reduced
    // motion skips the blink.
    readonly property int menuBlinkTime: Motion.reduced ? 0 : 60

    // A panel that comes out of something in the bar fades in and settles from a touch
    // small, and fades out the same way.
    readonly property real panelAppearScale: 0.98
    readonly property int panelAppearTime: Motion.control
    readonly property var panelAppearCurve: Motion.outCubicCurve
    readonly property int panelFadeInTime: 0
    readonly property var panelFadeInCurve: Motion.outCubicCurve
    readonly property real panelLeaveScale: 0.98
    readonly property int panelLeaveTime: Motion.control
    readonly property var panelLeaveCurve: Motion.outCubicCurve

    // Control Center itself does not grow: its tiles fade in where they lie and fade
    // away again when it is put away.
    readonly property int controlAppearTime: Motion.spatial
    readonly property var controlAppearCurve: Motion.outCubicCurve
    readonly property int controlLeaveTime: Motion.instant

    // Something in the middle of the screen (Search, a dialog) settles from a touch small
    // to its size while it fades in, and fades out shrinking a touch.
    readonly property real sheetAppearScale: 0.98
    readonly property int sheetAppearTime: Motion.spatial
    readonly property var sheetAppearCurve: Motion.outCubicCurve
    readonly property int sheetFadeInTime: Motion.control
    readonly property var sheetFadeInCurve: Motion.outCubicCurve
    readonly property int sheetLeaveTime: Motion.control
    readonly property real sheetLeaveScale: 0.98

    // A highlight following the pointer, a switch, a control pressed.
    readonly property int tapTime: Motion.instant
    readonly property var quickCurve: Motion.outCubicCurve

    // Shown when no window is in use, as WaveOS names the desktop's own app there.
    readonly property string desktopName: "Desktop"
    // Settings > Menu Bar > Clock Options..., as WaveOS's: a value of the clock's, or the
    // one given when it has not been set there (shellPrefs, read again as it changes).
    function clockOption(key, fallback) {
        return shellPrefs.revision >= 0 ? shellPrefs.read("Clock", key, fallback) : fallback;
    }
    // Whether the hours go to 12: as the region set for this account writes them, unless
    // "Use a 24-hour clock" says otherwise. Every clock of the shell asks this one, so none
    // of them can show 13:07 beside PM.
    readonly property bool clockHalves: !clockOption("Use24Hour", !/ap/i.test(Qt.locale().timeFormat(Locale.ShortFormat)))
    // The menu bar's AM or PM after the time ("Show AM/PM").
    readonly property bool clockShowsHalf: clockHalves && clockOption("ShowAMPM", true)
    // The menu bar's time with its seconds ("Display the time with seconds").
    readonly property bool clockSeconds: clockOption("ShowSeconds", false)
    // The hours and minutes alone, "1:07" or "13:07", and with seconds "1:07:42", for the
    // clocks that show the half of the day apart or not at all. Qt writes "h" to 24 unless
    // "AP" is in the same pattern, so the hour to 12 is worked out here.
    function clockTime(when, seconds) {
        const rest = Qt.formatTime(when, seconds ? ":mm:ss" : ":mm");
        if (!clockHalves) {
            return Qt.formatTime(when, "HH") + rest;
        }
        return (when.getHours() % 12 || 12) + rest;
    }
    // The menu bar's date, "Sun 15 Nov": the day before or after the month as the region
    // set for this account writes them; without the day of the week, or empty, as "Show
    // the day of the week" and "Show date" say.
    readonly property string clockDateFormat: {
        const date = Qt.locale().dateFormat(Locale.ShortFormat);
        const dayFirst = date.indexOf("d") < date.indexOf("M");
        const day = clockOption("ShowWeekday", true) ? "ddd " : "";
        if (!clockOption("ShowDate", true))
            return day.trim();
        return day + (dayFirst ? "d MMM" : "MMM d");
    }
    // The date and time at the end of the bar, "Sun 15 Nov  4:09 PM", with a wider gap
    // between the date and the time.
    readonly property string clockFormat: clockDateFormat + "  " + (clockHalves ? "h:mm AP" : "HH:mm")

    // Notification banners (NotificationBanners.qml) and the notifications in Notification
    // Center's list (NotificationList.qml). The card itself is the design system's
    // (Tokens.notificationLooks: 344 wide, corners of 16, the icon 32, the title bold 13,
    // from the design kit) on the shell's glass; the message runs to four lines, as
    // the design's banners let it. Where they lie and how they move were not measured: a banner takes the place the first notification has in
    // Notification Center, whose column is as wide, 16 from the screen's edge and 16
    // under the menu bar, and banners stack 8 apart, the latest at the top.
    readonly property int notificationBodyLines: 4
    readonly property int notificationBannerEdge: notificationCenterEdge
    readonly property int notificationBannerTop: notificationCenterTop
    readonly property int notificationBannerGap: 8
    // At most this many banners at once; an older one makes way (it is still in the list).
    readonly property int notificationBannersShown: 3
    // A banner slides in from past the screen's right edge, decelerating, and slides
    // back out the same way, quicker.
    readonly property int notificationBannerInTime: Motion.spatial
    readonly property int notificationBannerOutTime: Motion.control
    // The × that takes a notification away, on its top left corner while the pointer is
    // over it: a round button of glass 18 across, its middle 4 in from the card's corner.
    readonly property int notificationCloseSize: 18
    readonly property int notificationCloseInset: 4
    readonly property color notificationCloseFill: dark ? Qt.rgba(0.30, 0.30, 0.31, 0.92) : Qt.rgba(0.97, 0.97, 0.97, 0.92)
    readonly property color notificationCloseInk: dark ? Qt.rgba(1, 1, 1, 0.80) : Qt.rgba(0, 0, 0, 0.62)
    // The actions, shown at the card's end while the pointer is over it in place of the
    // time: capsules 22 high of the controls' secondary fill, with the 11-point label.
    readonly property int notificationActionHeight: 22
    readonly property int notificationActionPadding: 9
    readonly property color notificationActionFill: dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.07)
    readonly property color notificationActionFillPressed: dark ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.14)
    // In the list: the cards 8 apart, and 16 above the widgets. An app's notifications are
    // a stack: the latest whole, and under it the edges of up to two more, each 8 lower
    // and 12 narrower each side than the one over it, and paler. Opened, a stack has a
    // header over it: the app's name, bold 15, and at its end "Show Less" and a round ×
    // that clears it, capsules 24 high (as "Edit Widgets").
    readonly property int notificationListGap: 8
    readonly property int notificationListBottom: 16
    readonly property int notificationStackPeek: 8
    readonly property int notificationStackInset: 12
    readonly property int notificationStackDepth: 2
    readonly property real notificationStackFade: 0.25
    readonly property int notificationHeaderHeight: 28
    readonly property color notificationHeaderInk: dark ? "#ffffff" : "#1c1c21"

    // An app's menus, as the design has them: a symbol on the entries WaveOS gives one,
    // and an entry without one where it would be with none in the menu. With no ticks in
    // the menu the symbols' middles are 24 from the panel's edge and their names start
    // 38.5 from it (an entry without a symbol at 16.5, as ever); in a menu with ticks, 31.75
    // and 46 (the others at 25, menuTickNameEdge). The symbols are a little smaller than the
    // the menu's: 14 across.
    readonly property real appMenuSymbolCenter: 24
    readonly property real appMenuSymbolNameEdge: 38.5
    readonly property real appMenuTickedSymbolCenter: 31.75
    readonly property real appMenuTickedSymbolNameEdge: 46
    readonly property int appMenuSymbolSize: 14
    // Other apps' status icons in the bar (StatusNotifier): in a square of 18, as the menu
    // bar extras of third-party apps are drawn (a template image up to 18 high
    // in the 24-point capsule), with the room round them of the bar's own status signs.
    readonly property int trayIconSize: 18
    // The moon that shows while Do Not Disturb is on, left of Control Center's sign: the
    // Focus symbol (moon.fill), 13 high as the bar's other signs are (Control Center's
    // switches, the magnifying glass), in a square of 14.
    readonly property int focusMoonSize: 14
    // The clock's gaps, measured on the design's bar (at 2x): 10 between the
    // ink of the date and the time, 3.5 before AM or PM. The type's own side bearings give 2 and 2 of that (measured on the bar in
    // the VM), so the room put between the words is the rest.
    readonly property real clockDateGap: 8
    readonly property real clockHalfGap: 1.5

    // Control Center as the design has it by default (CC-1). Measured on the design's
    // Control Center over black (at 2x, halved).
    //
    // Sound's output button at the end of its track: a disc 26 across, white at a quarter
    // over the tile (87 where the tile is 31, as a toggle's disc that is off), its middle
    // 27 points from the tile's end and on the track's line; the output sign in it 12.5
    // high. With it the large speaker's middle is 61 from the end, and the track ends 78
    // from it, 38 before the disc.
    readonly property int controlOutputDisc: 26
    readonly property real controlOutputX: 27
    readonly property int controlOutputSign: 16
    readonly property real controlOutputHighX: 61
    readonly property real controlOutputTrackEnd: 78
    // Focus off says only its name, its middle on the tile's middle (the moon's disc at 36,
    // as every toggle's: 440 to 512 at 2x). Lit, the moon is Focus's indigo on white.
    readonly property color controlFocusSignOn: Tokens.darkColors.accentsIndigo
    // A toggle that cannot be used (Bluetooth with no adapter): its disc and words faint.
    readonly property real controlUnavailable: 0.45
    // A control two units high and two wide that is not Now Playing (Start Screen Saver):
    // its sign alone at the top left where a toggle's disc is, its name and second line at
    // the foot, 14 in, as the large controls of the design's gallery are.
    readonly property int controlLargeSign: 24
    readonly property int controlLargeNameBottom: 36
    readonly property int controlLargeDetailBottom: 20

    // A module opened out (Wi-Fi, Bluetooth, Display, Sound, Focus): in place of the tiles,
    // one panel of their glass the width of Control Center, laid out as the design's Wi-Fi menu
    // is (Look.statusMenu…: rows 32 high, a disc 26 across 14 in, names 48 in), in the
    // tiles' white inks. Its corners are a slider tile's.
    readonly property int controlPanelRadius: 24
    readonly property int controlPanelPadding: 6
    readonly property int controlPanelHeader: 44
    readonly property font controlPanelTitle: Qt.font({ pixelSize: 13, weight: 700 })
    readonly property font controlPanelRowFont: Qt.font({ pixelSize: 13, weight: 400 })
    readonly property font controlPanelHeading: Qt.font({ pixelSize: 11, weight: 600 })
    readonly property color controlPanelInk: Qt.rgba(1, 1, 1, 0.85)
    readonly property color controlPanelSecondary: Qt.rgba(1, 1, 1, 0.55)
    readonly property color controlPanelRule: Qt.rgba(1, 1, 1, 0.12)
    readonly property color controlPanelHover: Qt.rgba(1, 1, 1, 0.10)
    readonly property int controlPanelHoverRadius: 8
    readonly property int controlPanelBack: 12
    readonly property int controlPanelBackX: 20
    readonly property int controlPanelTitleX: 34
    readonly property int controlPanelSliderHeight: 40
    // The most rows shown before the list scrolls.
    readonly property int controlPanelMostRows: 8
    // It comes in from a little small, as the tiles go.
    readonly property int controlPanelTime: Motion.control
    readonly property real controlPanelScale: 0.98

    // Edit mode: a control is made another size by dragging the handle at its bottom right
    // corner, as on the design: a short white arc on the corner, shown on the tile under the
    // pointer. Controls placed are shown in the panel as they are, at full strength, as
    // WaveOS's live previews are.
    readonly property int controlResizeHandle: 18
    readonly property color controlResizeInk: Qt.rgba(1, 1, 1, 0.9)
}
