import QtQuick
import WaveOS.Design

// What a menu is drawn on: the kit's _Menu BG, which is its Medium Liquid Wave (the
// same fills, layer for layer) with a menu's own corners and shadow. Menu uses it as its
// background; it can hold rows of MenuItems on its own too, as the gallery does.
//
// The corners and the shadow are a real menu's rather than the kit's (radius 13, a wide
// shadow all round and a tight one): measured the corners are round with a radius of 12 and the
// shadow is one soft one, its blur 16 and moved 5 down, a quarter black in Light and 0.3
// in Dark, with a faint line right round the edge.
LiquidWave {
    id: background

    size: LiquidWave.Medium
    radius: 12
    shadows: [
        { "x": 0, "y": 8, "blur": 20, "spread": 0, "color": background.dark ? "#59000000" : "#29000000", "inner": false },
        { "x": 0, "y": 1, "blur": 3, "spread": 0, "color": background.dark ? "#4d000000" : "#1a000000", "inner": false }
    ]
    implicitWidth: Tokens.menuLooks.padding[1] + Tokens.menuLooks.padding[3]
    implicitHeight: Tokens.menuLooks.padding[0] + Tokens.menuLooks.padding[2]
}
