pragma Singleton
import QtQuick
import WaveOS.Design

QtObject {
    readonly property bool dark: Tokens.dark
    readonly property color lens: Qt.rgba(0.18, 0.18, 0.21, 0.37)
    readonly property color edge: Qt.rgba(1, 1, 1, 0.31)
    readonly property color rimBright: Qt.rgba(1, 1, 1, 0.56)
    readonly property color rimDim: Qt.rgba(1, 1, 1, 0.23)
    // Logical sizes from the 2x Control Center references.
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
    readonly property int controlTop: 10
    // A tile one unit high is a capsule. These are the corners of a slider's tile and
    // of the tile two units high: measured on the design, the two-unit tile's
    // corner bends exactly as a one-unit capsule's does, 32, and a slider's as 24.
    readonly property int controlSliderRadius: 24
    readonly property int controlLargeRadius: 30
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
    readonly property int controlNameX: controlDiscInset + controlDisc + 6
    readonly property int controlNameY: 17
    readonly property color controlNameInk: Qt.rgba(1, 1, 1, 0.97)
    //   Its second line: "Everyone" 46.7 by 10 from (56.9, 36.5), "On" 13.7 by 8.3,
    //   baseline 44.5; white at 0.62 (171). Here, 0.15 closer as Inter's 11 is drawn
    //   everywhere (Tokens.textSpacing), 47 by 11 and 14 by 9.
    readonly property font controlDetail: Qt.font({ pixelSize: 11, weight: 400, letterSpacing: -0.15 })
    readonly property int controlDetailY: 33
    readonly property color controlDetailInk: Qt.rgba(1, 1, 1, 0.80)
    //   "Not Playing" 65.6 by 11.7 from (14.9, 74.5); white at 0.9 (233). Here 66 by 12.
    readonly property font controlPlayingName: Qt.font({ pixelSize: 12, weight: 700, letterSpacing: 0 })
    readonly property int controlPlayingX: 14
    readonly property int controlPlayingY: 69
    readonly property color controlPlayingInk: Qt.rgba(1, 1, 1, 0.90)
    //   "Edit Controls" 71.6 by 9.3, 7.3 down its capsule; white at 0.55 (155). Here 72
    //   by 9.
    readonly property font controlEditFont: Qt.font({ pixelSize: 12, weight: 400, letterSpacing: 0.1 })
    readonly property int controlEditTextY: 4
    readonly property color controlEditInk: Qt.rgba(1, 1, 1, 0.88)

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
    readonly property color controlArtEmpty: Qt.rgba(1, 1, 1, 0.15)
    // The signs under it, measured on the design: play 18 by 20 points, the
    // skips 22 by 12.5, their middles 111 down the tile and 29.5, 71 and 111 in (here 30,
    // to keep the sign on whole pixels).
    readonly property int controlPlaySign: 24
    readonly property int controlPlayMiddle: controlUnit * 2 + controlGap - 29
    readonly property int controlBackwardX: 30
    readonly property int controlPlayX: (controlUnit * 2 + controlGap) / 2
    readonly property int controlForwardX: 2 * controlPlayX - controlBackwardX
    readonly property real controlPlayIdle: 0.62
    readonly property real controlSkipIdle: 0.50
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
    readonly property color controlEditBadgeFill: Qt.rgba(0.91, 0.91, 0.93, 0.93)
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
    readonly property real controlUnavailable: 0.78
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
