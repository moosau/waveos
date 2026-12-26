import QtQuick
import WaveOS.Design

// A row of a TextEdit menu: the design system's MenuItem, which can be left out of the menu
// it is in (`shown`), taking no room, as a context menu leaves out what does not apply.
MenuItem {
    property bool shown: true

    visible: shown
    height: shown ? implicitHeight : 0
}
