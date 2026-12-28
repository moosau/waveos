pragma Singleton
import QtQuick
import WaveOS.Design as Kit

// Activity Monitor's layout, measured from the design: the window 960 by 640 points, the
// toolbar's controls centred 26 from the top, the column headings' row under it to a
// hairline 79.5 down, rows 24 apart with every other one grey, and the footer under a
// hairline, 116.5 tall, its box of figures in the middle. Every colour and font comes from
// WaveOS.Design.
QtObject {
    readonly property real windowWidth: 960
    readonly property real windowHeight: 770
    readonly property real windowMinimumWidth: 640
    readonly property real windowMinimumHeight: 420
    readonly property real resizeEdge: 5

    // The toolbar: the traffic lights' first centre 26 in, the title at 108, Stop and
    // Info's capsule from 258, the action menu's from 340, the tabs from 401 to 785, the
    // search button 36 across, 8 in from the right.
    readonly property real toolbarHeight: Kit.WindowMetrics.toolbarHeight
    readonly property real controlsX: Kit.WindowMetrics.firstLight
    readonly property real titleX: 108
    readonly property real buttonsX: 258
    readonly property real tabsWidth: 384
    readonly property real tabsHeight: 36
    readonly property real searchSize: 36
    readonly property real searchEnd: 8
    readonly property real searchFieldWidth: 200

    // The table: its headings 27.5 tall to their hairline, the first row 5.5 below that.
    readonly property real headerHeight: 27.5
    readonly property real rowHeight: 24
    readonly property real rowsTop: 5.5
    // 11-point throughout ("Activity Monitor" in a row is 82.5 across, "Process Name" 74);
    // an app's icon 13.5 across from 28.5.
    readonly property real fontSize: Kit.WindowMetrics.caption
    readonly property real iconSize: 14
    readonly property real iconX: 28
    readonly property real nameX: 54
    readonly property real headingX: 29
    // What is in a column ends 11 before the next one's line and its heading 13, or 27
    // where the order's chevron, 7 across, stands 8.5 before the line.
    readonly property real cellPadding: 11
    readonly property real headingEnd: 13
    readonly property real sortedHeadingEnd: 27
    readonly property real chevronEnd: 8.5
    // Each level of View > All Processes, Hierarchically sets a row in by this.
    readonly property real indent: 16

    // The footer: 116.5 tall under its hairline; the box 580 by 89.5, 12.5 below the
    // hairline, in three parts 197.5, 185 and 197.5 wide, with corners of 4.
    readonly property real footerHeight: 116.5
    readonly property real boxTop: 11.5
    readonly property real boxWidth: 580
    readonly property real boxHeight: 89.5
    readonly property real boxRadius: 4
    readonly property real sideWidth: 197.5
    readonly property real figureRow: 20
    readonly property real figureInset: 11.5
    readonly property real figureFontSize: Kit.WindowMetrics.caption
    // The footer's lines are darker than the table's: 198 on white, to its 229.
    readonly property color footerLineLight: Qt.rgba(0, 0, 0, 0.224)
    readonly property color footerLineDark: Qt.rgba(1, 1, 1, 0.224)
    // The graph's heading (CPU LOAD), in small capitals, and the line under it.
    readonly property real graphTitleSize: 10
    readonly property real graphTitleY: 11.5
    readonly property real graphRuleY: 22.5
    readonly property real graphInset: 12

    // The figures' colours as Activity Monitor draws them: System red, User blue; in the
    // disk and network graphs what comes in (reads, received) blue and what goes out red.
    readonly property color systemColor: "#e5383b"
    readonly property color userColor: "#3ea7dd"
    readonly property color inColor: "#3ea7dd"
    readonly property color outColor: "#e5383b"
    // Memory Pressure's three levels.
    readonly property var pressureColors: ["#5ac251", "#f2c230", "#e5383b"]
}
