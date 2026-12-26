pragma Singleton
import QtQuick
import WaveOS.Design

// Settings' own layout: the sizes and places of things that are Settings'. Every number
// here is in points, measured at 2x. Every colour, font and control comes from the design
// system (WaveOS.Design's Tokens and controls), never from here. Where the kit and the
// design disagree, the kit's component wins for the control itself and the design for
// where Settings puts it and how big Settings makes it; each such place says so.
QtObject {
    // The window: as wide as it is and no wider, and as tall as is wanted. 723 x 677.
    readonly property int windowWidth: 723
    readonly property int windowHeight: 677
    readonly property int windowMinimumHeight: 420
    readonly property int resizeEdge: 6

    // Measured from the design: it ends 222 from the
    // window's left (the kit's sidebar is 240 wide), 8 in from the window's other edges,
    // which is the kit's margin; its corners and padding are the kit's too. Measured again
    // from the Appearance screen (2x): it ends at 222.5, the selection
    // runs from 18 to 213 and the panes' boxes from 243 to 703, so 223.
    readonly property int sidebarWidth: 223
    // The window's background. In Dark, WaveOS tints Settings' window with the
    // wallpaper's colour ("Tint window background with wallpaper colour", on by default):
    // measured over the default wallpaper, 41,45,48. Light
    // is the design system's window.
    readonly property color background: Tokens.dark ? "#292D30" : Tokens.colors.windowBackground

    // Measured from the design: 61 from the window's
    // top, which is 11 under the traffic lights' row, 28 high, 10 in from the glass's
    // sides, with round ends and no border, filled with black at 8% (the kit's secondary
    // fill), the magnifying glass and "Search" in the secondary label colour.
    readonly property int searchTop: 11
    readonly property int searchBottom: 8
    readonly property int searchInset: 10
    readonly property int searchHeight: 28
    // The magnifying glass 9.5 inside the field and the text 28.
    readonly property real searchGlyphInset: 9.5
    readonly property int searchTextInset: 28

    // Measured from the design: its
    // picture a circle 38 across, 16 in from the glass's edge; the name 9 after it in
    // 13-point semibold, and under it, in 11-point regular secondary, what kind of account
    // it is; the row 47 high, the picture's top 5 down it, and 2 more between the two lines
    // than their own. It scrolls with the list under the search field.
    readonly property int accountHeight: 47
    readonly property int accountPictureTop: 5
    readonly property int accountLineGap: 2
    readonly property int accountPicture: 38
    readonly property int accountInset: 16
    readonly property int accountGap: 9

    // Measured from the design: 32 apart, the selection 32
    // high starting 10 in from the glass (the kit's inset); the icon tile, 20 across, 6
    // inside the selection, and the name 6 after the tile. The gap between one block of panes and the
    // next is 13.
    readonly property int sidebarIconInset: 6
    readonly property int sidebarIconGap: 6
    readonly property int sidebarGroupGap: 13

    // The Suggestions and Recents headings shown while the empty search field has the
    // keys (macOS 26/27 System Settings): a 24-high line set in with the icon tiles, 6
    // under the field and 12 under the section before it.
    readonly property int sidebarSectionGap: 6
    readonly property int sidebarSectionGapWide: 12
    readonly property int sidebarSectionHeight: 24
    readonly property int sidebarSectionInset: 16

    // Measured from the design: Back and Forward on one capsule 72
    // wide that starts 8 after the sidebar's glass (231 from the window's left), and the
    // pane's name 14 after it (the kit's toolbar puts 8 between its parts).
    readonly property int navGap: 8
    readonly property int titleGap: 14

    // Measured from the design: a row of settings is 37.5 high
    // (the kit's form row is 42); 43 with an icon tile before its name (General's list);
    // 52 with a second line under its name, 53 under an icon tile; 45 from one Wi-Fi
    // network to the next in the list, a known one 40.
    readonly property real rowHeight: 37.5
    readonly property int rowHeightIcon: 43
    readonly property int rowHeightDetail: 52
    readonly property int rowHeightDetailIcon: 53
    readonly property int rowHeightNetwork: 45
    readonly property int rowHeightKnownNetwork: 40
    // Off the Wi-Fi screen: a network's ··· ends 22 from the box's edge, 12 further
    // in than a row's own end; its lock, strength and ··· 11 apart, and in the row of the
    // network joined 15 between the lock, the strength and Details….
    readonly property int networkEnd: 12
    readonly property int networkSpacing: 11
    readonly property int joinedSpacing: 15
    // Off the Screen Time screen: its rows are 45 from one to the next.
    readonly property int rowHeightScreenTime: 45
    // Off the Notifications screen: the rows under "Show Notifications:" are set in
    // 31, their hairlines too.
    readonly property int subRowInset: 31
    // Measured from the design: in a network's row the
    // tick by the one joined is 20 in from the box's edge and the name 41.
    readonly property int networkTickInset: 20
    readonly property int networkNameInset: 41
    // Measured from the design: 7 above and below a control
    // that makes its row taller (a row with a slider is 50).
    readonly property int rowControlPadding: 7
    // The room above and below a row's text when it has wrapped onto more lines: as a
    // single line has in a 37.5 row.
    readonly property int rowTextPadding: 10
    // Measured from the design: a
    // group's heading is in 13-point bold in the label colour (the kit's form uses its
    // smaller grey group title), its capitals 34 under the box above and the box 13.5 under
    // its line; in line with the names in the box.
    readonly property int headingSpace: 20
    // The first heading of a pane starts nearer the toolbar.
    readonly property real firstHeadingSpace: 4.5
    readonly property real headingBelow: 9.5

    // Measured from the design: the pane's icon tile, 26 across (the kit's large tile),
    // 11 in and 12 down; its name in 13-point bold and under it a line or two in 11-point
    // secondary, 11.5 after the tile; the switch (the kit's Small, 44 x 20) 10 from the
    // right and 9 from the top; the box's first row 65.5 high.
    readonly property real headerHeight: 65.5
    readonly property int headerIconInset: 11
    readonly property int headerIconTop: 12
    readonly property real headerTextGap: 11.5
    readonly property int headerSwitchTop: 9

    // The buttons under a pane's last box (Footer): at the right, 12 apart, the help button
    // last; its popover's words 260 wide.
    // They stand 20 under the last box, 10 more than one box under another.
    readonly property int footerTop: 10
    readonly property int footerSpacing: 12
    readonly property int footerHelpWidth: 260
    // Keyboard's two sliders side by side, 24 apart.
    readonly property int keyboardSliderGap: 24
    // Battery, off the Battery screen: the (i) at a row's end, 16 across; the level
    // chart's plot 90 tall with 40 at its right for the percentages, 26 under it for the
    // charging line, and two rows of labels (hours, dates) under that; 12 between the
    // chart box's parts.
    readonly property int infoButtonSize: 16
    readonly property int batteryChartHeight: 90
    readonly property int batteryChartAxisWidth: 40
    readonly property int batteryChartChargeGap: 26
    readonly property int batteryChartLabels: 40
    readonly property int batteryChartSpacing: 12

    // Storage's bar, 14 thick; Date & Time's list of time zones, 280 high.
    readonly property int storageBarHeight: 14
    readonly property int zoneListHeight: 280

    readonly property int headerSwitchSize: Design.Small
    // Measured from the design: the name's capitals start 14 down the box, 2 above the tile's top,
    // and the box stays 65.5 high with two lines in it, the last 10.5 off its bottom. The
    // words were set at the tile's top with 12 under them, which made that box 70 high.
    readonly property int headerTextTop: 10
    readonly property real headerTextBottom: 9.5
    // Measured from the design: the line under the hairline
    // telling the name this computer is found by, 9 above and below it.
    readonly property int bluetoothNamePadding: 9

    // Measured from the design: 164 high; the
    // pane's icon, 52 across, 24 from its top and in the middle; the name under it in
    // 22-point bold, its capitals 90.5 from the box's top; and a line or two about the pane
    // in 13-point secondary, in the middle, 20.5 above the box's bottom. The toolbar shows
    // no name while the box is in sight.
    readonly property int heroHeight: 164
    readonly property int heroIcon: 52
    readonly property int heroIconTop: 24
    readonly property int heroTitleGap: 10
    readonly property int heroTextWidth: 400
    readonly property int heroLineHeight: 17
    readonly property real heroBottom: 16.5

    // Measured from the design: the dot before a service's state,
    // 8 across, green when connected, red when not, grey when inactive.
    readonly property int statusDot: 8
    // The second line set in past the dot: 8 across and 3 to the words.
    readonly property string statusIndent: "\u00a0\u00a0\u00a0\u00a0"

    // Measured from the design: small switches in rows (the kit's Mini, 36 x 16),
    // the search field at the top of the sidebar 28 high (the kit's Large), and the rest
    // of the controls 24 high (Medium, the kit's default).
    readonly property int switchSize: Design.Mini
    readonly property int searchSize: Design.Large
    readonly property int navSize: Design.Large
    // Back and Forward's chevrons, measured from the design: 14 high and 8.5 wide in a stroke of about 1.5, the same for both (the
    // one that cannot be used only greyer): a regular-weight chevron of 17 points.
    readonly property real navChevronSize: 17

    // Measured from the design: a slider in a row
    // is 242 wide; the volume's, between its speakers, 197.
    readonly property int sliderWidth: 242
    readonly property int volumeWidth: 197
    // Measured from the design: Mute, a checkbox, 4 under
    // the volume's slider, at its right.
    readonly property int muteGap: 4
    // Measured from the design: the Output/Input
    // switch 10 in from the box's edges and 10 above the table; the table across the whole
    // box, its headings on a band 27 high between hairlines, in 11-point type 8 in, the
    // Type column's 301 in; the devices' rows 24 high, their names 10 in.
    readonly property int soundSwitchInset: 10
    readonly property int deviceHeaderHeight: 27
    readonly property int deviceHeaderInset: 8
    readonly property int deviceTypeColumn: 301
    readonly property int deviceRowHeight: 24
    readonly property int deviceRowInset: 10
    // Measured from the design: the button that plays
    // the sound, a ring 17 across, after the pop-up button.
    readonly property int playButton: 17
    // Measured from the design: a field to type into,
    // in a row, 200 wide.
    readonly property int fieldWidth: 200
    // Measured from the design: a shortcut's keys, 120.
    readonly property int shortcutWidth: 120

    // Measured from the design: the picture of a look (67 x
    // 44, 82.5 from one to the next), the ring around the one chosen, the accent colours to
    // choose (24 across, 36 apart), and the rows' heights (86 and 61.5).
    readonly property int lookWidth: 67
    readonly property int lookHeight: 44
    readonly property int lookRadius: 7
    readonly property real lookSpacing: 15.5
    readonly property int chosenRing: 3
    readonly property int accentDot: 24
    readonly property int accentSpacing: 12
    // The pictures' top 14 down the row and the names 4 under them.
    readonly property int lookTop: 4
    readonly property int lookNameGap: 4
    readonly property int appearanceRowHeight: 86
    readonly property int accentRowHeight: 62

    // Measured from the design: 108 x 72, 9 apart, four
    // across; the one showing 160 x 100.
    readonly property int wallpaperTileWidth: 108
    readonly property int wallpaperTileHeight: 72
    // Corners of 5 and 9.33 between (four fill the 460 across), a name 3 under its picture;
    // the first list's name 10 under what is above it and the others' 20, the pictures 10
    // under the name.
    readonly property int wallpaperTileRadius: 5
    readonly property real wallpaperTileSpacing: 9.33
    readonly property int wallpaperNameGap: 3
    readonly property int wallpaperFirstListSpace: 10
    readonly property int wallpaperListSpace: 20
    readonly property int wallpaperListGap: 10
    // The signs on a picture (it follows the appearance, it is still to be fetched): 11
    // across, 6 in from its corner. The adding tile's picture sign: 30 by 23, its plus on a
    // disc of 13.
    readonly property int wallpaperSign: 11
    readonly property int wallpaperSignInset: 6
    readonly property int wallpaperAddSign: 36
    readonly property int wallpaperAddBadge: 13
    readonly property int wallpaperPreviewWidth: 160
    readonly property int wallpaperPreviewHeight: 100
    // Off the Wallpaper screen: the top is 16 under the toolbar and reaches 4 past
    // the panes' margins on both sides (the picture from 239, its box to 707); its buttons
    // are 8 apart, 10 under the box, and the line 16.5 under them.
    readonly property int wallpaperTopSpace: 16
    readonly property int wallpaperTopOutset: 4
    readonly property int wallpaperButtonSpacing: 8
    // Measured from the design: the one showing
    // outlined by a line of 1 in grey (black at 14%), 2 out from the picture; the line under
    // the top across the whole pane, 1 of black at 11%, 18 under the buttons; each list's
    // name in 13-point semibold over its first picture, Show Less at the right in grey.
    readonly property int wallpaperOutlineGap: 2
    readonly property color wallpaperOutlineLight: Qt.rgba(0, 0, 0, 0.14)
    readonly property color wallpaperOutlineDark: Qt.rgba(1, 1, 1, 0.22)
    readonly property color wallpaperRuleLight: Qt.rgba(0, 0, 0, 0.11)
    readonly property color wallpaperRuleDark: Qt.rgba(1, 1, 1, 0.1)
    readonly property int wallpaperRuleGap: 6

    // Displays, off the Displays screen: the band across the top, 158 high; the
    // displays' pictures standing on a line 114 down it, 15 apart, a laptop's lid 81 wide on
    // a base 100 by 5, a monitor 120 wide on a stand 4 high; their names 124 down; the
    // notch under the chosen one 18 by 7. The resolutions' rows 24 high, their words 10 in.
    // Arrange...'s drawing of the arrangement, 200 high.
    readonly property int displayBandHeight: 158
    readonly property int displayDeviceBottom: 114
    readonly property int displayDeviceGap: 15
    readonly property int displayLaptopWidth: 81
    readonly property int displayLaptopBase: 100
    readonly property int displayLaptopBaseHeight: 5
    readonly property int displayMonitorWidth: 120
    readonly property int displayStandHeight: 4
    readonly property int displayNameTop: 124
    readonly property int displayNotchWidth: 18
    readonly property int displayNotchHeight: 7
    readonly property int resolutionRowHeight: 24
    readonly property int resolutionInset: 10
    readonly property int displayStageHeight: 200

    // Measured from the design: a list to
    // pick from, in a sheet over the window, 380 x 440.
    readonly property int chooserWidth: 380
    readonly property int chooserHeight: 440

    // Measured from the design: the release's box (its picture,
    // name and buttons, 13 above and below; the notes under a hairline, 12 above and below;
    // the line about how long it takes), and the bar of an update that is going, under
    // its name.
    readonly property int updatePadding: 13
    readonly property int updateNotesPadding: 12
    readonly property int updateNotesSpacing: 6
    readonly property int updateNotesIndent: 14
    readonly property int updateBarGap: 6
    // Measured from the design: the row
    // under the account in the sidebar that tells of an update, and its red badge with the
    // count, 18 across.
    readonly property int updateBadge: 18

    // Measured from the design: a pane takes another's place at once, from one
    // frame to the next, in the design: there is no fade.

    // A pane's or a row's icon: one of WaveOS's own symbols, named by its URL (qrc:/symbols/,
    // drawn as Settings draws its tiles' symbols), or one of the icon
    // theme's, by its name.
    function icon(name) {
        return !name ? "" : name.indexOf(":") >= 0 ? name : "image://icon/" + name;
    }
}
