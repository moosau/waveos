import QtQuick
import WaveOSShell

// A status sign at the end of the menu bar, drawn in the bar's text colour.
BarItem {
    id: status

    // The name of a symbolic icon in the system's icon set, or a shape the shell draws
    // itself (see Sign).
    property string icon: ""
    property string shape: ""
    // For the Wi-Fi sign: how many of its arcs are lit, and that Wi-Fi is off.
    property int bars: 3
    property bool off: false

    padding: Look.statusPadding

    Sign {
        anchors.verticalCenter: parent.verticalCenter
        icon: status.icon
        shape: status.shape
        bars: status.bars
        off: status.off
        ink: Look.barText
    }
}
