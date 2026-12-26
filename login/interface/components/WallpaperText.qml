import QtQuick
import QtQuick.Effects

// Text drawn straight on the wallpaper, with the soft shadow that keeps it readable
// whatever is behind it.
Text {
    // Drawn by Qt's own text drawing, which smooths in grey only. Smoothing by the screen's
    // red, green and blue stripes shows as coloured edges through a layer.
    renderType: Text.QtRendering
    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Config.textShadowColor
        shadowBlur: Config.textShadowBlur
        shadowVerticalOffset: Config.textShadowOffset * Config.generalScale
    }
}
