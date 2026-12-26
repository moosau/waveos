import QtQuick
import WaveOS.Design
import WaveOSNotes

// A button of Notes' toolbar: one of its symbols (symbols/) on the design system's toolbar
// button, 36 high; on its own a circle of glass, in a ToolbarGroup one of
// the group's. Its name shows as a tool tip.
ToolbarButton {
    id: button

    property string symbol
    property string tip

    controlSize: Design.Large
    icon.source: Look.sym(symbol)
    focusPolicy: Qt.NoFocus

    ToolTip {
        visible: button.hovered && button.tip !== ""
        text: button.tip
    }
}
