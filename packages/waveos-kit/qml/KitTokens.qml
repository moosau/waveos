pragma Singleton
import QtQuick

QtObject {
    id: tokens

    // Global appearance & accessibility state
    property bool dark: true
    property string accentName: "blue" // blue | purple | pink | red | orange | yellow | green | graphite
    property bool reducedTransparency: false
    property bool reducedMotion: false

    // Live tunable optical multipliers (defaults match docs/design-system.md)
    property real glassRefractionScale: 1.0
    property real glassDispersionScale: 1.0
    property real glassBlurScale: 1.0
    property real glassSpecularScale: 1.0

    // Accent presets (Light / Dark)
    readonly property var accentPresets: ({
        blue:     { light: "#007AFF", dark: "#0A84FF", lightHover: "#0066D6", darkHover: "#2997FF" },
        purple:   { light: "#AF52DE", dark: "#BF5AF2", lightHover: "#963CC7", darkHover: "#CF76F7" },
        pink:     { light: "#FF2D55", dark: "#FF375F", lightHover: "#E01B42", darkHover: "#FF5C7C" },
        red:      { light: "#FF3B30", dark: "#FF453A", lightHover: "#E0281E", darkHover: "#FF6961" },
        orange:   { light: "#FF9500", dark: "#FF9F0A", lightHover: "#DF8200", darkHover: "#FFB340" },
        yellow:   { light: "#FFCC00", dark: "#FFD60A", lightHover: "#E0B400", darkHover: "#FFE14D" },
        green:    { light: "#28CD41", dark: "#30D158", lightHover: "#20B035", darkHover: "#52DF74" },
        graphite: { light: "#8E8E93", dark: "#98989D", lightHover: "#76767B", darkHover: "#AEAEB2" }
    })

    readonly property var _accent: accentPresets[accentName] || accentPresets.blue

    // Semantic surface colors
    readonly property color bgWindow:        dark ? "#1C1D20" : "#F5F5F7"
    readonly property color bgContent:       dark ? "#232428" : "#FFFFFF"
    readonly property color bgGrouped:       dark ? "#18191C" : "#EFEFF2"
    readonly property color bgControl:       dark ? Qt.rgba(1, 1, 1, 0.085) : Qt.rgba(0, 0, 0, 0.055)
    readonly property color bgControlHover:  dark ? Qt.rgba(1, 1, 1, 0.13)  : Qt.rgba(0, 0, 0, 0.09)
    readonly property color bgControlActive: dark ? Qt.rgba(1, 1, 1, 0.18)  : Qt.rgba(0, 0, 0, 0.14)

    // Borders & rims
    readonly property color borderHairline:  dark ? Qt.rgba(1, 1, 1, 0.13)  : Qt.rgba(0, 0, 0, 0.10)
    readonly property color borderSpecular:  dark ? Qt.rgba(1, 1, 1, 0.24)  : Qt.rgba(1, 1, 1, 0.80)
    readonly property color borderFocus:     Qt.rgba(accentPrimary.r, accentPrimary.g, accentPrimary.b, dark ? 0.65 : 0.55)

    // Text hierarchy
    readonly property color textPrimary:     dark ? "#F5F5F7" : "#1D1D1F"
    readonly property color textSecondary:   dark ? Qt.rgba(245/255, 245/255, 247/255, 0.68) : Qt.rgba(29/255, 29/255, 31/255, 0.68)
    readonly property color textTertiary:    dark ? Qt.rgba(245/255, 245/255, 247/255, 0.42) : Qt.rgba(29/255, 29/255, 31/255, 0.42)

    // Accent roles
    readonly property color accentPrimary:   dark ? _accent.dark : _accent.light
    readonly property color accentHover:     dark ? _accent.darkHover : _accent.lightHover
    readonly property color accentOnPrimary: "#FFFFFF"
    readonly property color accentSoft:      Qt.rgba(accentPrimary.r, accentPrimary.g, accentPrimary.b, dark ? 0.22 : 0.14)

    // Status roles
    readonly property color statusSuccess:   dark ? "#30D158" : "#28CD41"
    readonly property color statusWarning:   dark ? "#FF9F0A" : "#FF9500"
    readonly property color statusDanger:    dark ? "#FF453A" : "#FF3B30"

    // Traffic lights
    readonly property color trafficClose:     "#FF5F57"
    readonly property color trafficMinimize:  "#FEBC2E"
    readonly property color trafficZoom:      "#28C840"
    readonly property color trafficUnfocused: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.14)

    // Spacing scale (4px grid)
    readonly property int space1: 4
    readonly property int space2: 8
    readonly property int space3: 12
    readonly property int space4: 16
    readonly property int space5: 20
    readonly property int space6: 24

    // Concentric corner radii (outerRadius = innerRadius + inset)
    readonly property real radiusWindow:   20
    readonly property real radiusSidebar:  12 // 20 - 8 inset
    readonly property real radiusDock:     22
    readonly property real radiusPopover:  18
    readonly property real radiusCard:     12
    readonly property real radiusControl:  8
    readonly property real radiusPill:     999

    // Continuous squircle smoothing factor
    readonly property real squircleSmoothing: 0.73

    // Typography
    readonly property string fontSans: "Inter, SF Pro Display, Segoe UI, sans-serif"
    readonly property string fontMono: "JetBrains Mono, SF Mono, Cascadia Mono, monospace"

    readonly property int typeLargeTitle:   26
    readonly property int typeTitle:        17
    readonly property int typeHeadline:     13
    readonly property int typeBody:         13
    readonly property int typeSubheadline:  11
    readonly property int typeCaption:      10
    readonly property int typeMono:         12

    // Motion durations (ms) — collapsed under reducedMotion
    readonly property int motionInstant:   reducedMotion ? 0 : 100
    readonly property int motionControl:   reducedMotion ? 0 : 180
    readonly property int motionSpatial:   reducedMotion ? 0 : 260
    readonly property int motionWorkspace: reducedMotion ? 0 : 320

    // Optical tier presets for GlassSurface
    function glassTier(tierName) {
        switch (tierName) {
        case "clear":
            return {
                blurMax: 18,
                frost: 0.26,
                grain: 0.010,
                bevelHeight: 14,
                refraction: 28,
                dispersion: 0.6,
                saturation: 1.20,
                contrast: 1.04,
                specular: dark ? 0.34 : 0.45,
                rimWidth: 1.1,
                innerShadow: 0.03,
                tint: dark ? Qt.rgba(22/255, 24/255, 30/255, 0.24) : Qt.rgba(1, 1, 1, 0.22),
                solid: dark ? "#1C1D20" : "#F5F5F7",
                shadowBlur: 18,
                shadowOffsetY: 6,
                shadowAlpha: dark ? 0.28 : 0.12
            };
        case "sidebar":
            return {
                blurMax: 34,
                frost: 0.42,
                grain: 0.018,
                bevelHeight: 18,
                refraction: 44,
                dispersion: 0.85,
                saturation: 1.24,
                contrast: 1.05,
                specular: dark ? 0.36 : 0.54,
                rimWidth: 1.2,
                innerShadow: 0.04,
                tint: dark ? Qt.rgba(30/255, 32/255, 38/255, 0.56) : Qt.rgba(246/255, 247/255, 250/255, 0.62),
                solid: dark ? "#212226" : "#EFEFF3",
                shadowBlur: 16,
                shadowOffsetY: 4,
                shadowAlpha: dark ? 0.26 : 0.10
            };
        case "control":
            return {
                blurMax: 26,
                frost: 0.44,
                grain: 0.018,
                bevelHeight: 14,
                refraction: 38,
                dispersion: 1.1,
                saturation: 1.32,
                contrast: 1.06,
                specular: dark ? 0.46 : 0.68,
                rimWidth: 1.2,
                innerShadow: 0.04,
                tint: dark ? Qt.rgba(52/255, 55/255, 64/255, 0.42) : Qt.rgba(1, 1, 1, 0.54),
                solid: dark ? "#2C2E34" : "#FFFFFF",
                shadowBlur: 14,
                shadowOffsetY: 4,
                shadowAlpha: dark ? 0.30 : 0.12
            };
        case "solid":
            return {
                blurMax: 0,
                frost: 0.0,
                grain: 0.0,
                bevelHeight: 0,
                refraction: 0,
                dispersion: 0,
                saturation: 1.0,
                contrast: 1.0,
                specular: 0.0,
                rimWidth: 1.0,
                innerShadow: 0.0,
                tint: bgContent,
                solid: bgContent,
                shadowBlur: 12,
                shadowOffsetY: 3,
                shadowAlpha: dark ? 0.25 : 0.08
            };
        case "floating":
        default:
            return {
                blurMax: 42,
                frost: 0.50,
                grain: 0.020,
                bevelHeight: 22,
                refraction: 58,
                dispersion: 1.25,
                saturation: 1.35,
                contrast: 1.07,
                specular: dark ? 0.48 : 0.72,
                rimWidth: 1.3,
                innerShadow: 0.045,
                tint: dark ? Qt.rgba(34/255, 36/255, 44/255, 0.44) : Qt.rgba(1, 1, 1, 0.48),
                solid: dark ? "#25262B" : "#F7F7FA",
                shadowBlur: 32,
                shadowOffsetY: 12,
                shadowAlpha: dark ? 0.46 : 0.18
            };
        }
    }
}
