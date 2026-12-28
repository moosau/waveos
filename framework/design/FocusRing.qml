import QtQuick
import WaveOS.Design

// The ring around a control that has the keyboard, as the kit draws it on a focused
// field: outside the control's shape, a wide faint band of the accent and, over its
// inner edge, a narrow one, so the ring is strongest where it meets the control. Fill
// it to the control's shape and give it the shape's corners. Its corners are WaveOS's
// continuous ones (SquircleRect), and the inside of each band is the control's own edge.
Item {
    id: ring

    property real radius: 0
    property color color: Tokens.colors.accent

    SquircleRect {
        anchors.fill: parent
        anchors.margins: -Tokens.focusRingWidth
        // The kit spreads the shape: its corners grow by as much as its sides.
        radius: ring.radius + Tokens.focusRingWidth
        color: "transparent"
        border.width: Tokens.focusRingWidth
        border.color: Qt.rgba(ring.color.r, ring.color.g, ring.color.b, Tokens.focusRingOpacity)
    }

    SquircleRect {
        anchors.fill: parent
        anchors.margins: -Tokens.focusRingInnerWidth
        radius: ring.radius + Tokens.focusRingInnerWidth
        color: "transparent"
        border.width: Tokens.focusRingInnerWidth
        border.color: Qt.rgba(ring.color.r, ring.color.g, ring.color.b, Tokens.focusRingInnerOpacity)
    }
}
