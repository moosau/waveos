import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The line between two groups of entries in a shell menu: the design system's
// MenuSeparator, stopping as far short of the panel's edges as the design
// has it (Look.menuSeparatorEdge), where the design's runs across the whole row.
D.MenuSeparator {
    // Not set, the line is left out of its menu and takes no room in it.
    property bool present: true
    visible: present
    height: present ? implicitHeight : 0

    leftPadding: Look.menuSeparatorEdge - D.Tokens.menuLooks.padding[3]
    rightPadding: Look.menuSeparatorEdge - D.Tokens.menuLooks.padding[1]
}
