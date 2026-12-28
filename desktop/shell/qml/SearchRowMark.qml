import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The highlight behind a marked row: shaded, or the accent once picked by hand.
D.SquircleRect {
    property bool bright: false
    anchors {
        fill: parent
        leftMargin: Look.searchRowInset
        rightMargin: Look.searchRowInset
    }
    radius: Look.searchRowRadius
    color: bright ? D.Tokens.colors.accent : Look.searchQuiet
}
