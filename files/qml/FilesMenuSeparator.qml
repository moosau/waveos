import QtQuick
import WaveOS.Design

// A line between a Files menu's groups, which can be left out with them (`shown`).
MenuSeparator {
    property bool shown: true

    visible: shown
    height: shown ? implicitHeight : 0
}
