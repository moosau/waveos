pragma Singleton
import QtQuick

// Console's layout, measured from the design: a window of 1000 by 653 points; the sidebar's
// glass 8 in from the edges and 180 wide; the title 208 in; the toolbar's buttons on round
// glass, centred 26 down with their names under them at 54, about 48 apart; the second row (the sidebar
// button and the two lists) centred 84 down, over a hairline that ends at 102; the
// headings to a hairline that ends at 130; rows 24 apart straight under it, in 11-point; the detail pane under the list from 380.5. Every colour
// and font comes from WaveOS.Design.
QtObject {
    readonly property real windowWidth: 1000
    readonly property real windowHeight: 653
    readonly property real windowMinimumWidth: 700
    readonly property real windowMinimumHeight: 420
    readonly property real resizeEdge: 5

    readonly property real sidebarWidth: 196
    readonly property real controlsX: 19
    readonly property real controlsY: 26
    // The sidebar's rows: the Devices heading 75.5 down, the device 101, Reports 139.5, the
    // reports from 166.5, 32 apart.
    readonly property real devicesHeaderY: 75.5
    readonly property real deviceY: 101
    readonly property real reportsHeaderY: 139.5
    readonly property real firstReportY: 166.5
    readonly property real sidebarRow: 32

    readonly property real titleX: 208
    readonly property real toolbarCentre: 26
    readonly property real buttonLabelY: 54
    readonly property real buttonSpacing: 48
    readonly property real toolbarEnd: 4
    readonly property real searchWidth: 194
    readonly property real searchEnd: 7
    readonly property real secondRowY: 84
    readonly property real ruleY: 102
    readonly property real secondRowHeight: 36
    readonly property real headerHeight: 28
    readonly property real rowHeight: 24
    readonly property real rowInset: 2
    readonly property real rowEnd: 10
    readonly property real rowRadius: 7
    readonly property real fontSize: 11
    // The columns: Type at 206 from the window's edge, Time 273, Process 460, Message
    // 537 (from the content's left: 10, 77, 264, 341), each after a line 11 before it; the
    // rows' words start 2 further in than their headings.
    readonly property var columnX: [10, 77, 264, 341]
    readonly property real columnLine: 11
    readonly property real cellInset: 2
    // The sidebar's symbols are centred 27 into the glass's panel and the names start 42 in.
    readonly property real symbolCentre: 27
    readonly property real nameInset: 42

    readonly property real detailTop: 380.5
    readonly property real detailX: 12
    readonly property real detailTitleY: 29
    readonly property real detailLineY: 50
    readonly property real detailRuleY: 75
    readonly property real detailTextY: 100
    readonly property real detailTitleSize: 13

    // The types' marks: Fault red, Error yellow, Debug grey.
    readonly property color faultColor: "#ff3b30"
    readonly property color errorColor: "#ffcc00"
    readonly property color debugColor: "#8e8e93"
}
