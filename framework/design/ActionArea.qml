import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A semantic button over custom content. Drag surfaces and text selection
// keep their own pointer handlers. The parent supplies the artwork.
T.AbstractButton {
    id: action
    required property string label
    property real focusRadius: 6
    Accessible.name: label
    focusPolicy: Qt.TabFocus
    anchors.fill: parent
    padding: 0
    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) action.click(); }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) action.click(); }
    background: FocusRing {
        visible: action.visualFocus
        radius: action.focusRadius
    }
}
