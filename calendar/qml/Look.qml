pragma Singleton
import QtQuick
import WaveOS.Design

// Calendar's own layout: the sizes and places of what is Calendar's. Measured from the
// the design, the
// Week view with an event's inspector open, unless it says otherwise. Every
// colour, font and control comes from the design system; the few colours here are
// Calendar's own.
QtObject {
    // ---- the window --------------------------------------------------------------------

    // 1122 x 652 in the design; it can be made larger or smaller.
    readonly property int windowWidth: 1122
    readonly property int windowHeight: 680
    readonly property int windowMinimumWidth: 760
    readonly property int windowMinimumHeight: 480
    readonly property int resizeEdge: 6

    // The traffic lights' middle 26 under the window's top, on the sidebar's glass, the
    // first's left 18 in from the window's (as the Store's, 19).
    readonly property int controlsX: 18
    readonly property real controlsCentre: 26

    // ---- the sidebar -------------------------------------------------------------------

    // The glass ends 227 from the window's left (7 in from its edges).
    readonly property int sidebarRight: 227
    // The calendar list button (its symbol a calendar's grid, 16.5 across) on the glass, its
    // middle 170 in and 26 down, on a pale shape 31 x 24 while the list shows.
    readonly property real listButtonCentre: 170
    readonly property int listButtonWidth: 31
    readonly property int listButtonHeight: 24
    readonly property int listSymbol: 19
    // A section's name has its middle 32 over its first row's, and 45 under the
    // last row of the section before. A calendar's row 32 apart, the first's middle 100
    // down; its checkbox 14 across with its middle 33.5 in; its name 50 in. The chosen one
    // on a grey pill from 18 to 218, as high as its row (116 to 148 down). The places of the
    // checkbox and the name are from the glass's edge, 8 in from the window's.
    readonly property int listTop: 36
    readonly property int rowPitch: 32
    readonly property real firstRowCentre: 100
    readonly property int checkSize: 14
    readonly property real checkCentre: 25.5
    readonly property real nameX: 42.5
    readonly property int sectionGap: 45
    // From a section's name's line to its first row.
    readonly property int headerFoot: 9

    // The month at the foot of the sidebar: a hairline 419 down (233 over the foot of a
    // window 652 high) from 28 to 208, its name ("September 2025", 13-point semibold) with
    // its middle 32 under that, the arrows a point lower, 35 and 204 in; the weekdays'
    // letters 65 under the hairline, the first week 89, the weeks 23.6 apart, the days 27.9
    // apart with the first's middle 35.8 in, 11-point; today on a red disc 18 across. Places
    // across are from the glass's edge, 8 in from the window's.
    readonly property int miniHeight: 222
    readonly property int miniLineInset: 20
    readonly property int miniTitle: 32
    readonly property real miniArrowY: 33.5
    readonly property real miniArrowLeft: 27.2
    readonly property real miniArrowRight: 196.2
    readonly property int miniWeekdays: 65
    readonly property int miniFirstWeek: 89
    readonly property real miniWeek: 23.6
    readonly property real miniColumn: 27.9
    readonly property real miniFirstColumn: 27.8
    readonly property int miniToday: 18
    readonly property int miniSize: 11

    // ---- the toolbar -------------------------------------------------------------------

    // New Event (+), a circle of glass 36 across, its middle 254 in and 26 down; Day,
    // Week, Month and Year, a segmented control of glass 242 x 36 in the middle of the
    // content; Search, a circle of glass 36 across, its middle 26 from the window's right.
    readonly property int glassButton: 36
    readonly property real addCentre: 254
    readonly property real barCentre: 26
    readonly property int segmentWidth: 242
    readonly property int segmentHeight: 36
    readonly property real searchEnd: 26
    readonly property int searchFieldWidth: 220

    // ---- the heading ---------------------------------------------------------------------

    // "September 2025": the month in bold and the year in light, its figures 23.5 high
    // (Inter's at 32), starting 15 after the sidebar's glass, its middle 78.5 down. The
    // arrows and Today at the right, flat grey shapes 25 high (235 on the white, not glass),
    // their middle 80.5 down: Today 66 wide, the arrows 25 across 4 either side of it, the
    // last ending 13 from the window's right.
    readonly property int titleX: 15
    readonly property real titleCentre: 78.5
    readonly property int titleSize: 32
    readonly property int navHeight: 25
    readonly property int todayWidth: 66
    readonly property int navEnd: 13
    readonly property real navCentre: 80.5
    readonly property color navFill: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.078)

    // ---- Day and Week --------------------------------------------------------------------

    // The days' names ("Mon 8", all in the label's colour, the weekend's grey, figures 12
    // high; the number of today on a red disc 26 across) with their middle 127.5 down; a
    // hairline under them at 142 across the whole view; the all-day lane from 143 to 165,
    // "all-day" in 11-point grey at its left; under it a line 3 thick, darker (217 on the
    // white); then the hours, 54 apart, their numbers (14-point at 65%, "PM" 9-point at 32%)
    // ending 5 short of the grid, which starts 60 after the sidebar's glass.
    readonly property real dayNamesCentre: 127.5
    readonly property int dayNameSize: 16
    readonly property int todayDisc: 26
    readonly property int monthDisc: 24
    readonly property int allDayTop: 143
    readonly property int allDayRow: 22
    readonly property int allDayEvent: 20
    readonly property int hourHeight: 54
    readonly property int gutter: 60
    readonly property int hourSize: 14
    readonly property int hourEnd: 5
    readonly property color hourInk: Tokens.dark ? Qt.rgba(1, 1, 1, 0.65) : Qt.rgba(0, 0, 0, 0.65)
    readonly property color meridiemInk: Tokens.dark ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(0, 0, 0, 0.32)
    readonly property int laneLine: 3
    readonly property color laneLineColor: Tokens.dark ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.15)
    readonly property int meridiemSize: 9
    // An event: corners of 4, its calendar's colour pale (a fifth of it on the window) with a
    // bar of it 3 wide down its left, its words 8 in: its title in 12-point semibold, on as
    // many lines as it needs, and its time under it after a small clock, both in a deep shade
    // of the colour; chosen, filled with the colour, its words white. It fills its day but
    // for a point.
    readonly property int eventRadius: 4
    readonly property int eventBar: 3
    readonly property int eventTextX: 8
    readonly property int eventSize: 12
    // In a line of its own: all day, and in Month.
    readonly property int eventLineSize: 11
    readonly property real eventTint: 0.22
    readonly property real eventTintDark: 0.32
    // Time snaps to a quarter of an hour as an event is dragged.
    readonly property int snapMinutes: 15

    // ---- Month ---------------------------------------------------------------------------

    // The weekdays' names over the columns (13-point, right-aligned), each day's number at
    // the top right of its square (13-point, today on a red disc 24 across), its events
    // under it in rows of 16 (11-point: a dot of the colour, the title, the time).
    readonly property int monthHeader: 26
    readonly property int monthRow: 16
    readonly property int monthNumber: 13

    // ---- Year ----------------------------------------------------------------------------

    readonly property int yearColumns: 4

    // The red of today: the system red.
    readonly property color red: Tokens.dark ? "#ff453a" : "#ff3b30"
    readonly property color hourLine: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)
    readonly property color dayLine: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.1)
    // The weekend's days are a little greyer.
    readonly property color weekend: Tokens.dark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.025)

    function sym(name) {
        return "qrc:/symbols/" + name + ".svg";
    }
    // An event's colour, made paler on the window (as its fill) or deeper (its words).
    function tint(color, dark) {
        const c = Qt.color(color);
        return Qt.rgba(c.r, c.g, c.b, dark ? eventTintDark : eventTint);
    }
    function ink(color, dark) {
        const c = Qt.color(color);
        return dark ? Qt.lighter(c, 1.35) : Qt.darker(c, 1.55);
    }
}
