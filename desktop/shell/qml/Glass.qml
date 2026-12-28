import QtQuick
import WaveOS.Design
import WaveOSShell

// The glass every panel of the shell is made of. Put one behind a panel's content, the
// size of the panel: what is behind the window is blurred there by the window manager,
// and over it this draws the tint, the bright rim and, outside the panel, its shadow.
//
// Its three parts are the design system's (GlassBackdrop, GlassFace and GlassShadow, in
// WaveOS.Design), the same ones its LiquidWave is made of, so a window holding the shell's
// glass and the design's asks the window manager for its blur once. The figures are the
// shell's own (Look.qml), matched to the design over the kit's, which leaves out the hairline,
// the solid fill where nothing blurs, and the clear and dark kinds.
//
// The shadow is drawn past the item's own edges, so the window has to be larger than the
// panel by Look.glassShadowTop, glassShadowSide and glassShadowBottom; where it is not,
// the shadow is cut off. How to use it is in refs/glass/USAGE.md.
Item {
    id: glass

    enum Variant {
        // For anything with text on it.
        Regular,
        // Nearly all of what is behind shows. Only for small things over a picture.
        Clear
    }

    // The panel's corners: a menu's unless set.
    property real radius: Tokens.menuLooks.radius
    property int variant: Glass.Regular
    // A colour of the panel's own, mixed into the glass. None unless set.
    property color material: "transparent"
    property real materialSaturation: glass.variant === Glass.Clear ? Look.glassSaturationClear : Look.glassSaturation
    property color tint: "transparent"
    // The shadow under the panel. Off for glass that lies on other glass.
    property bool shadow: true
    // Off, and what is behind is not blurred: for glass on glass, which is blurred
    // already, and for anything too small to be worth it.
    property bool blur: true
    // Set on the one glass that is a window's whole panel: the clear room round it,
    // where the shadow is, then lets clicks through to what is under the window.
    property bool maskInput: false
    // Set, and the glass is dark glass in the light look too: for small things lying
    // straight on the desktop's picture, which WaveOS keeps dark with white signs.
    property bool dark: false
    // In place of the variant's rim and hairline, for glass with an edge of its own
    // (Search's): the rim's brightest and dimmest, lit from the top left only when
    // rimOneSided, and the hairline. Unset, the variant's.
    property var rimBright: undefined
    property var rimDim: undefined
    property bool rimOneSided: false
    property var hairline: undefined
    // In place of the variant's shadow, for glass whose shadow was measured on its own (a
    // menu's): its colour, and how far down it is moved. Unset, the variant's.
    property var shadowColor: undefined
    property var shadowOffset: undefined

    // The glass takes the dark figures where the look itself does not give them.
    readonly property bool darkened: glass.dark && !Look.dark

    // Whether the window manager is blurring behind this glass. Where it cannot, the
    // glass is drawn nearly solid.
    readonly property bool blurred: glass.blur && backdrop.available

    // The fill: the variant's, or the solid one where nothing is blurred, with the
    // panel's own colour mixed in.
    readonly property color fill: {
        const base = !glass.blurred && glass.blur ? (glass.darkened ? Look.glassFillSolidDark : Look.glassFillSolid)
            : glass.material.a > 0 ? glass.material
            : glass.variant === Glass.Clear ? (glass.darkened ? Look.glassFillClearDark : Look.glassFillClear)
            : (glass.darkened ? Look.glassFillDark : Look.glassFill);
        if (glass.tint.a <= 0) {
            return base;
        }
        const much = Look.glassTintStrength * glass.tint.a;
        return Qt.rgba(base.r + (glass.tint.r - base.r) * much,
                       base.g + (glass.tint.g - base.g) * much,
                       base.b + (glass.tint.b - base.b) * much,
                       base.a);
    }

    // Clear glass casts the design's Control Center shadow: much softer and lighter than a
    // panel's, with nothing tight under its edge (Look.glassShadowClear*).
    readonly property bool clear: glass.variant === Glass.Clear
    readonly property int shadowSide: clear ? Look.glassShadowClearRoom : Look.glassShadowSide
    readonly property int shadowTop: clear ? Look.glassShadowClearRoom : Look.glassShadowTop
    readonly property int shadowBottom: clear ? Look.glassShadowClearRoom : Look.glassShadowBottom

    GlassShadow {
        visible: glass.shadow
        anchors.fill: parent
        anchors.leftMargin: -glass.shadowSide
        anchors.rightMargin: -glass.shadowSide
        anchors.topMargin: -glass.shadowTop
        anchors.bottomMargin: -glass.shadowBottom
        leftMargin: glass.shadowSide
        rightMargin: glass.shadowSide
        topMargin: glass.shadowTop
        bottomMargin: glass.shadowBottom
        radius: glass.radius
        color: glass.shadowColor !== undefined ? glass.shadowColor
            : glass.clear ? Look.glassShadowClear : glass.darkened ? Look.glassShadowDark : Look.glassShadow
        offset: glass.shadowOffset !== undefined ? glass.shadowOffset
            : glass.clear ? Look.glassShadowClearOffset : Look.glassShadowOffset
        blur: glass.clear ? Look.glassShadowClearBlur : Look.glassShadowBlur
        contactColor: glass.clear ? "transparent" : glass.darkened ? Look.glassContactShadowDark : Look.glassContactShadow
        contactOffset: Look.glassContactOffset
        contactBlur: Look.glassContactBlur
    }

    GlassBackdrop {
        id: backdrop
        anchors.fill: parent
        radius: glass.radius
        active: glass.blur
        contrast: glass.darkened ? Look.glassContrastDark : Look.glassContrast
        intensity: glass.darkened ? Look.glassIntensityDark : Look.glassIntensity
        saturation: glass.materialSaturation
        floor: Look.glassBlurFloor
        maskInput: glass.maskInput
    }

    GlassShaderFace {
        // One unit larger all round, for the hairline outside the edge.
        anchors.fill: parent
        anchors.margins: -1
        outset: 1
        radius: glass.radius
        fill: glass.fill
        sheen: glass.darkened ? Look.glassSheenDark : Look.glassSheen
        sheenReach: Look.glassSheenReach
        rimWidth: Look.glassRimWidth
        rimBright: glass.rimBright !== undefined ? glass.rimBright
            : glass.variant === Glass.Clear ? Look.glassRimClearBright : glass.darkened ? Look.glassRimBrightDark : Look.glassRimBright
        rimDim: glass.rimDim !== undefined ? glass.rimDim
            : glass.variant === Glass.Clear ? Look.glassRimClearDim : glass.darkened ? Look.glassRimDimDark : Look.glassRimDim
        innerShadow: glass.clear ? Look.glassInnerShadowClear : "transparent"
        innerShadowDepth: Look.glassInnerShadowClearDepth
        innerGlow: glass.clear ? Look.glassInnerGlowClear : "transparent"
        innerGlowDepth: Look.glassInnerGlowClearDepth
        innerWidth: glass.clear ? 0 : Look.glassInnerWidth
        innerBright: glass.darkened ? Look.glassInnerBrightDark : Look.glassInnerBright
        innerDim: glass.darkened ? Look.glassInnerDimDark : Look.glassInnerDim
        // Clear glass has no dark line round it: on the design's Control Center the pixels
        // just outside a tile are the wallpaper's, and its edge is one point of light
        // (Look.glassRimClear).
        hairline: glass.hairline !== undefined ? glass.hairline
            : glass.variant === Glass.Clear ? "transparent" : glass.darkened ? Look.glassHairlineDark : Look.glassHairline
        rimOneSided: glass.rimOneSided
    }
}
