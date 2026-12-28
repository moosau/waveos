pragma Singleton
import QtQuick
import WaveOS.Design

QtObject {
    readonly property bool dark: Tokens.dark
    readonly property bool darkIcons: appearance.iconStyle === "dark"
    // The widgets on the desktop (DesktopWidgets.qml): on the wallpaper, under the windows.
    // Measured on the design, at twice the pixels and halved here.
    // A small widget is a square 164 across, with the continuous corners of a radius of 27.
    readonly property int widgetSize: 164
    readonly property int widgetRadius: 27
    // They lie on a grid that starts at the top left, 16 from the usable edge and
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
    readonly property color widgetCard: (dark || darkIcons) ? "#1e1e1e" : "#ffffff"
    // The ink on a widget: near black (28, 28, 30) on the clock, black at 85% for the
    // calendar's days, at 50% for Sundays. In Dark white, white at 85%
    // and at 55%, measured on the design.
    readonly property color widgetInk: (dark || darkIcons) ? "#ffffff" : "#1c1c1e"
    readonly property color widgetDayInk: (dark || darkIcons) ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(0, 0, 0, 0.85)
    readonly property color widgetWeekendInk: (dark || darkIcons) ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.50)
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
    readonly property color clockMinuteTick: (dark || darkIcons) ? "#6a6a6a" : "#b3b3b3"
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
    readonly property color widgetButtonHairline: dark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.14)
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

    // Maximum dimensions at desktop size. The gallery scales previews down
    // on narrower screens and leaves space for the Dock below the panel.
    readonly property int galleryWidth: 1060
    readonly property int galleryHeight: 558
    readonly property int galleryRadius: widgetRadius
    readonly property color galleryFill: dark ? Qt.rgba(0.12, 0.12, 0.13, 0.78) : Qt.rgba(0.97, 0.97, 0.97, 0.80)
    readonly property int galleryBottom: 96
    readonly property int gallerySidebar: 220
    readonly property real galleryPreviewScale: 0.82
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
    readonly property color galleryAdd: Tokens.colors.accentsGreen

}
