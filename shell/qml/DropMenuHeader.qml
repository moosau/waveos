import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The name over a group of entries in a shell menu: the design system's MenuHeader, set
// where the design has it. It starts where the entries' names do (the
// design's sets it 18 further in), its letters are 11 high, and its row is as tall as an
// entry's with the baseline 18 from its top.
D.MenuHeader {
    id: header

    // Not set, the name is left out of its menu and takes no room in it.
    property bool present: true
    // Its menu has ticks, so the names start after the room for one.
    property bool ticks: false

    visible: present
    height: present ? implicitHeight : 0

    FontMetrics {
        id: type
        font: header.font
    }

    leftPadding: ticks ? Look.menuTickNameEdge - D.Tokens.menuLooks.padding[3] : 0
    topPadding: Look.menuHeaderBaseline - type.ascent
    bottomPadding: 0
    implicitHeight: Look.menuHeaderHeight
    font.pixelSize: Look.menuHeaderSize
}
