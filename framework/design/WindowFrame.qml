import QtQuick
import QtQuick.Effects
import WaveOS.Design

// The mask covers all content, including the sidebar and scrolled content.
// A maximized or fullscreen window needs neither offscreen texture.
Item {
    id: frame

    readonly property alias surfaceItem: surface
    default property alias childrenData: surface.data
    readonly property real radius: WindowMetrics.radiusFor(frame.Window.window)

    Rectangle {
        id: shape
        anchors.fill: parent
        visible: false
        radius: frame.radius
        layer.enabled: frame.radius > 0
    }
    Item {
        id: surface
        anchors.fill: parent
        layer.enabled: frame.radius > 0
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: frame.radius
        color: "transparent"
        border.width: 1
        border.color: Tokens.colors.windowRim
    }
}
