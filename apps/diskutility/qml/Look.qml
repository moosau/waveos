pragma Singleton
import QtQuick
import WaveOS.Design as Kit

// Disk Utility's layout, measured from the design: a window of 1128 by 728 points, its
// sidebar 272 wide; the toolbar's buttons 36 across, centred 26 down with their names under
// them at 54, over a hairline at 65.5; the chosen thing's picture 32 from the sidebar, its
// name 106 and 103 down in 24-point bold, the capacity in a box 120 by 39 at the right; a
// rule at 178; the usage bar 205 to 229 with its legend under it; and the box of its figures
// from 297, five rows of 31 in two columns. Every colour and font comes from WaveOS.Design.
//
// The sidebar's rows and headings are WaveOS.Design's, 32 apart as in the design. A disk's
// disclosure is centred 26 in, its symbol 51, and its name starts at 71; each level is set
// in by 16.
QtObject {
    readonly property real windowWidth: 1099
    readonly property real windowHeight: 600
    readonly property real windowMinimumWidth: 900
    readonly property real windowMinimumHeight: 520
    readonly property real resizeEdge: 5

    readonly property real sidebarWidth: 256
    readonly property real controlsX: Kit.WindowMetrics.firstLight
    readonly property real controlsY: Kit.WindowMetrics.toolbarCenter
    // The top of the first heading's row; its text is centred 23.5 under it.
    readonly property real firstHeaderY: 52
    readonly property real indent: 16
    readonly property real disclosureX: 26
    readonly property real iconX: 51
    readonly property real textX: 71
    // A volume's symbol against its disk's (15 points wide to 19.5).
    readonly property real volumeSymbol: 0.8
    // A disk's symbol fills 16 of its picture's 20: drawn at 24 it is 19.5 wide.
    readonly property real diskSymbol: 24
    readonly property real ejectInset: 17

    readonly property real toolbarHeight: 66
    readonly property real toolbarCentre: Kit.WindowMetrics.toolbarCenter
    readonly property real labelY: 54
    readonly property real buttonWidth: 50

    readonly property real contentX: sidebarWidth + 32
    readonly property real contentEnd: 32
    // The drive itself is 45 by 54 in the design, centred 56 from the sidebar and 122 down.
    readonly property real pictureSize: 68
    readonly property real pictureX: sidebarWidth + 22
    readonly property real pictureY: 88
    readonly property real nameX: sidebarWidth + 106
    readonly property real nameY: 103
    readonly property real nameSize: 24
    readonly property real subtitleY: 125.5
    readonly property real detailY: 140
    readonly property real capacityWidth: 120
    readonly property real capacityHeight: 39
    readonly property real capacityY: 100
    readonly property real captionY: 147
    readonly property real ruleY: 178
    readonly property real barY: 205
    readonly property real barHeight: 24
    readonly property real legendY: 246
    readonly property real legendValueY: 266
    readonly property real legendSpacing: 268
    readonly property real boxY: 297
    readonly property real boxRow: 31

    // The lines of the figures' box and of the bar: 209 on white.
    readonly property color boxLineLight: Qt.rgba(0, 0, 0, 0.18)
    readonly property color boxLineDark: Qt.rgba(1, 1, 1, 0.18)

    // The usage bar's colours: Used the blue it is drawn in, the partitions of a disk
    // in turn, Free white with the bar's border round it.
    readonly property var partColors: ["#4ea7f0", "#8e8e93", "#f2a33a", "#5cc46a", "#b37fe0", "#f06b6b", "#53c6d6"]
}
