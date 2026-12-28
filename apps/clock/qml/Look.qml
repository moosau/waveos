pragma Singleton
import QtQuick
import WaveOS.Design

// The Clock's layout figures, in points: its window is 1073 by 792 points, a toolbar 52
// high with the four pages' tabs in a glass capsule in the middle and the round + at the
// right, World Clock's map under it across the whole window, and the cities' cards in a
// row below. Colours not in the design system are World Clock's own, taken in Dark;
// Light's are the same map drawn light.
QtObject {
    readonly property int windowWidth: 1025
    readonly property int windowHeight: 769
    readonly property int windowMinimumWidth: 720
    readonly property int windowMinimumHeight: 560
    readonly property int resizeEdge: 6
    // In Dark the window is 30, 30, 30, plain: the design system's dark window (44, 46, 48)
    // left the cards, 50, 50, 50, hardly to be seen.
    readonly property color windowDark: "#1E1E1E"

    // ---- the toolbar -------------------------------------------------------------------
    readonly property int toolbarHeight: WindowMetrics.toolbarHeight
    // The traffic lights' first, its centre 25.5 in and 25.5 down.
    readonly property int controlsX: WindowMetrics.controlsInset
    readonly property real controlsCentre: WindowMetrics.toolbarCenter
    // The tabs: a capsule 394 by 36 in the middle of the bar, each tab's chosen pill
    // 93.5 by 28, 4 in from the capsule's ends and 4 from the next; their names 13-point,
    // the chosen one's no heavier; between two not chosen a line 20 high, 8% lighter.
    readonly property int tabsWidth: 394
    readonly property int tabsHeight: 36
    readonly property int tabPill: 28
    readonly property int tabInset: 4
    readonly property int tabGap: 4
    readonly property int tabLineHeight: 20
    readonly property int tabFontSize: WindowMetrics.body
    // The + : a circle of glass 36 across, 8 in from the window's right,
    // the sign on it 13.5.
    readonly property int plusSize: 36
    readonly property int plusSymbol: 19
    readonly property int plusEnd: 8

    // ---- World Clock -------------------------------------------------------------------
    // The map: the window's width is the whole world, 180 W to 180 E; it shows from 72.6
    // N down to 85.7 S. Ocean black, land grey by day and nearly black by night, a pale
    // line where night begins, and a hairline at every 30 degrees, bright by day (105 on
    // black) and faint by night (39).
    readonly property real mapNorth: 72.6
    readonly property real mapSouth: -85.7
    readonly property color oceanDark: "#000000"
    readonly property color landDayDark: "#C0C0C0"
    readonly property color landNightDark: "#232323"
    readonly property color terminatorDark: "#E1E1E1"
    readonly property color oceanLight: "#DCDCE0"
    readonly property color landDayLight: "#FFFFFF"
    readonly property color landNightLight: "#A9A9AE"
    readonly property color terminatorLight: "#5A5A5E"
    readonly property int zoneLineStep: 30
    readonly property real zoneLineDayDark: 0.41
    readonly property real zoneLineNightDark: 0.15
    // Light is WaveOS's.
    readonly property real zoneLineLight: 0.16
    // A city on the map: an orange dot 8 across, its name bold and its time 10-point
    // under it, starting 3 right of the dot, the name level with it. The name is 12 in
    // Inter: "New York" is 56 long there, 60 in Inter's bold at 13.
    readonly property color pin: "#F09748"
    readonly property int pinSize: 8
    readonly property int pinGap: 3
    readonly property int pinNameSize: 12
    readonly property int pinTimeSize: 10

    // The cards: 161 by 238, 16 apart and 15 in from the window's left, 16 under the map,
    // corners of 12; the face 120 across, 20 from the card's top; four lines of text, the
    // first (the city and its time) white, the others grey, 16 apart, the first's middle
    // 165 from the card's top.
    readonly property int cardsHeight: 268
    readonly property int cardWidth: 161
    readonly property int cardHeight: 238
    readonly property int cardGap: 16
    readonly property int cardInset: 15
    readonly property int cardTop: 16
    readonly property int cardRadius: 12
    readonly property color cardDark: "#323232"
    readonly property color cardLight: "#F0F0F2"
    readonly property int faceSize: 120
    readonly property int faceTop: 20
    readonly property int cardLinesTop: 157
    readonly property int cardLineHeight: 16
    readonly property int cardFontSize: WindowMetrics.body

    // A clock face: white by day with black numbers and hands, black by night with white
    // ones; the second hand orange, over a disc of the hands' colour with an orange middle.
    // In parts of the face's radius: the hour hand 0.5 long, the minute hand 0.89, neither
    // with a tail, the second hand 0.89 with a tail of 0.1; the numbers' middles 0.81 out
    // sideways and 0.78 up and down.
    readonly property real hourHand: 0.5
    readonly property real minuteHand: 0.89
    readonly property real secondHandLength: 0.89
    readonly property real secondHandTail: 0.1
    readonly property real numbersAcross: 0.81
    readonly property real numbersDown: 0.78
    readonly property color secondHand: "#F09748"

    // ---- Alarms, Stopwatch, Timers -----------------------------------------------------
    readonly property int pageMargin: 24
    readonly property int alarmRowHeight: 84
    readonly property int alarmTimeSize: 44
    readonly property int stopwatchDigitsSize: 72
    readonly property int roundButton: 76
    readonly property color startGreen: "#30D158"
    readonly property color stopRed: "#FF453A"
    readonly property color pauseOrange: "#FF9F0A"
}
