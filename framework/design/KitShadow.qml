pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design

// A shadow as the kit lists one (Tokens: a list of {x, y, blur, spread, color, inner}),
// cast by a rectangle the size of this item with WaveOS's continuous corners
// (SquircleRect). Inner shadows are left out. For a solid surface: under glass, which can be
// seen through, a shadow would darken the glass, and LiquidWave casts its own that stops at
// its edge.
Item {
    id: shadow

    property var shadows: []
    property real radius: 0

    Repeater {
        model: (shadow.shadows || []).filter(s => !s.inner)

        // The shape spread on every side, its corners as much, and moved.
        SquircleRect {
            required property var modelData

            x: modelData.x - modelData.spread
            y: modelData.y - modelData.spread
            width: shadow.width + 2 * modelData.spread
            height: shadow.height + 2 * modelData.spread
            radius: shadow.radius + modelData.spread
            blur: modelData.blur
            color: modelData.color
        }
    }
}
