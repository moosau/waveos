import QtQuick
import WaveOS.Design
import WaveOSFiles

// The capsule a toolbar control of Files's sits on: the kit's Small Liquid Wave while the
// window is in use; in a window not in use flat grey, with no rim or shadow, as WaveOS
// draws it.
Item {
    id: capsule

    property bool windowActive: Tokens.alwaysActive || Window.active
    // A pressed or chosen control's fill, laid over the glass.
    property color pressedColor: "transparent"
    property real pressedOpacity: 0

    LiquidWave {
        anchors.fill: parent
        visible: capsule.windowActive
        size: LiquidWave.Small
        radius: height / 2
    }
    SquircleRect {
        anchors.fill: parent
        visible: !capsule.windowActive
        radius: height / 2
        color: Look.ink(Look.capsuleInactive)
    }
    SquircleRect {
        anchors.fill: parent
        radius: height / 2
        color: capsule.pressedColor
        opacity: capsule.pressedOpacity
    }
}
