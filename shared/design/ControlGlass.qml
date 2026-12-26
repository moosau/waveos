import QtQuick
import WaveOS.Design

// The glass a window's toolbar controls sit on (pop-up and pull-down buttons, the search
// field, the segmented control): LiquidWave's Small material, the same glass as a
// ToolbarButton's, as a capsule. Pressed, a control fill is drawn over it, given here as
// `pressedColor` and `pressedOpacity`.
LiquidWave {
    id: glass

    property color pressedColor: Tokens.colors.controlFill
    property real pressedOpacity: 0

    size: LiquidWave.Small
    radius: height / 2

    SquircleRect {
        anchors.fill: parent
        radius: glass.radius
        color: glass.pressedColor
        opacity: glass.pressedOpacity

        Behavior on opacity {
            NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic }
        }
    }
}
