pragma Singleton
import QtQuick
import WaveOS.Design

// Voice Memos' own layout figures, in points, measured from the design:
// the waveform on a pale band from 135 to 496 down, the whole recording in a strip 44 tall
// 67 under it, 23 in from the window's sides; the time in bold with its middle 658 down;
// the controls along the foot on capsules of glass, their middle 42 from it. Its red is the
// system red.
QtObject {
    readonly property int windowWidth: 1024
    readonly property int windowHeight: 768
    readonly property int windowMinimumWidth: 720
    readonly property int windowMinimumHeight: 480
    readonly property int resizeEdge: 6

    readonly property real controlsCentre: WindowMetrics.toolbarCenter
    readonly property int controlsX: WindowMetrics.controlsInset
    readonly property int toolbarHeight: WindowMetrics.toolbarHeight
    readonly property int toolbarSize: Design.Large

    readonly property int sidebarWidth: 200
    readonly property int listWidth: 290
    readonly property int rowHeight: 58

    readonly property color red: Tokens.colors.accentsRed
    readonly property color redDark: "#ff453a"
    readonly property color bandLight: "#f4f4f5"
    readonly property color bandDark: "#262628"
    readonly property color trimYellow: Tokens.colors.accentsYellow

    // The waveform: a hundred points a second, a bar 1 wide every 4 of them, at its loudest
    // 10 short of the band's top and foot.
    readonly property int pointsPerSecond: 100
    readonly property int stripHeight: 44
    readonly property int stripSide: 23
    // The ruler under the band, 34 tall: ticks 1 wide, 10 tall at a second and 5 at a
    // quarter of one (238 on white), the seconds in 11-point under them.
    readonly property int rulerHeight: 34
    readonly property int tickLong: 10
    readonly property int tickShort: 5
    readonly property color tickLight: Qt.rgba(0, 0, 0, 0.067)
    readonly property color tickDark: Qt.rgba(1, 1, 1, 0.16)
    // The playhead: a line 1 wide with a dot 7 across at each end, its middle 4 out of the
    // band. The strip's handle: 5 by 50.
    readonly property int playheadDot: 7
    readonly property int playheadOut: 4
    // In the strip a bar 1 wide every 2, at its loudest 24 of the 44.
    readonly property int stripBarPitch: 2
    readonly property int stripBarHeight: 24
    // While recording the strip starts as 20 seconds wide and fills (8.79 seconds reach 44%
    // of it there), then holds the whole recording.
    readonly property int stripLeast: 20000
    // From the band's foot to the window's, and what stands in it: the strip under the
    // ruler, the time under the strip's own times, and the controls above the foot.
    readonly property int underBand: 272
    readonly property int stripGap: 33
    readonly property int timerGap: 10
    // 140 long there ("00:08.79"), as Inter's bold is at 32.
    readonly property int timerSize: 32

    // The controls: Play and the 15 seconds back and forward on a capsule 182 by 44, 58
    // apart; Pause on one 134 by 42, its two bars 24 square; Done 62 by 34, on a grey (226)
    // capsule, its word 13-point.
    readonly property int transportHeight: 44
    readonly property int transportFoot: 20
    readonly property int transportPadding: 11
    readonly property int transportGap: 14
    readonly property int skipSize: 30
    readonly property int playSize: 34
    readonly property int pauseWidth: 134
    readonly property int pauseHeight: 42
    readonly property int pauseInset: 20
    readonly property int pauseSymbol: 40
    readonly property int doneWidth: 62
    readonly property int doneHeight: 34
    readonly property int controlsFoot: 42
    readonly property color doneLight: Qt.rgba(0, 0, 0, 0.114)
    readonly property color doneDark: Qt.rgba(1, 1, 1, 0.16)
    // The sidebar button's symbol is 19.5 wide, its svg's ink 0.87 of its square.
    readonly property real sidebarSymbol: 22.5

    function sym(name) {
        return "qrc:/qt/qml/WaveOSVoiceMemos/icons/" + name + ".svg";
    }
    // 0:08, 1:02:03
    function clock(ms) {
        const s = Math.max(0, Math.floor(ms / 1000));
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = s % 60;
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (sec < 10 ? "0" : "") + sec;
    }
    // 00:08.79, as the big time shows it.
    function fine(ms) {
        ms = Math.max(0, ms);
        const m = Math.floor(ms / 60000), s = Math.floor(ms / 1000) % 60, c = Math.floor(ms / 10) % 100;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s + "." + (c < 10 ? "0" : "") + c;
    }
}
