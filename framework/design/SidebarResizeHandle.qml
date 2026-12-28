import QtQuick
import WaveOS.Design

// Measure in the parent's coordinates so a moving divider never adds its
// own displacement to the next pointer delta.
MouseArea {
    id: handle
    required property real edge
    required property real currentWidth
    required property real minimum
    required property real maximum
    signal resizeRequested(real newWidth)

    x: edge - width / 2
    width: WindowMetrics.gap
    height: parent.height - y
    cursorShape: Qt.SplitHCursor
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Sidebar width")
    property real origin
    property real initialWidth
    function resize(value) {
        resizeRequested(Math.max(minimum, Math.min(maximum, value)));
    }
    onPressed: mouse => {
        origin = mapToItem(parent, mouse.x, 0).x;
        initialWidth = currentWidth;
    }
    onPositionChanged: mouse => {
        if (pressed) resize(initialWidth + mapToItem(parent, mouse.x, 0).x - origin);
    }
    Keys.onLeftPressed: resize(currentWidth - WindowMetrics.gap)
    Keys.onRightPressed: resize(currentWidth + WindowMetrics.gap)
    Accessible.onIncreaseAction: resize(currentWidth + WindowMetrics.gap)
    Accessible.onDecreaseAction: resize(currentWidth - WindowMetrics.gap)
    Rectangle {
        anchors.centerIn: parent
        height: parent.height
        width: 2
        visible: handle.activeFocus
        color: Tokens.colors.accent
    }
}
