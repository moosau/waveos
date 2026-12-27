import QtQuick
import QtQuick.Window

// The GPU Liquid Glass face: the same glass tint, top sheen, directional specular rim and
// inner bevel as WaveOS.Design's glass, drawn entirely by the fragment shader
// (shaders/liquid_glass.frag) instead of QPainter. Every LiquidWave panel, popup, sidebar,
// alert and shell glass draws through this, so the whole desktop runs on the shader kit.
//
// Behind a window the window manager still blurs the wallpaper (GlassBackdrop). This face
// renders the optical skin over it in overlay mode; when a backdrop item is given, the
// same shader runs its live frosted/refracting path instead.
Item {
    id: root

    // Glass outline and the room kept round it for the hairline.
    property real radius: 0
    property real outset: 1
    property real smoothing: 0.73

    // Fill and the light that runs down from the top.
    property color fill: "transparent"
    property color sheen: "transparent"
    property real sheenReach: 0.5

    // Rim: light from the top left and bottom right (or the top left alone), then a
    // fainter band just inside it.
    property real rimWidth: 1
    property color rimBright: "transparent"
    property color rimDim: "transparent"
    property bool rimOneSided: false
    property real innerWidth: 1
    property color innerBright: "transparent"
    property color innerDim: "transparent"
    property color hairline: "transparent"

    // Inside the rim: the shadow its top casts, and the light caught along the bottom and sides.
    property color innerShadow: "transparent"
    property real innerShadowDepth: 0
    property color innerGlow: "transparent"
    property real innerGlowDepth: 0

    // Cutefish glass lens (ported from cutefish-toolkit / cutefish-compositor).
    // The defaults are the shell panel material; popup glass uses blur 4, displacement
    // 36, chroma 0.03, saturation 2.0 and tint alpha 0.6; tooltips use bevel 8, depth 9
    // and displacement 12.
    property real bevelHeight: 14
    property real refraction: 36
    property real dispersion: 0.6
    property real saturation: 1
    property real contrast: 1
    property real specularStrength: 0
    property real innerShadowStrength: 0
    property real frost: 0.30
    property real grain: 0.012
    property real lensDepth: 16
    property real lensIor: 1.7
    property real lensProfile: 2.5
    property real chroma: 0.05
    property real lightAngle: 50
    property real shininess: 42
    property real sheenStrength: 0
    property real ambientOcclusion: 0
    property real ambientOcclusionRadius: 4
    property real rimIntensity: 0
    property bool rimReflects: false

    // When set, the shader also blurs/refracts this live item beneath the glass.
    property Item backdropSource: null
    property real blurRadius: 24
    property color backdropTint: fill

    readonly property real glassX: outset
    readonly property real glassY: outset
    readonly property real glassWidth: Math.max(0, width - outset * 2)
    readonly property real glassHeight: Math.max(0, height - outset * 2)
    readonly property bool live: backdropSource !== null && backdropSource.width > 0

    // The shader declares a backdrop sampler for its live mode; give it a valid (empty)
    // texture even when the face runs in overlay mode over the window manager's blur.
    Item {
        id: backdropCapture
        visible: false
        width: 1
        height: 1
        layer.enabled: root.live
        layer.smooth: true

        ShaderEffectSource {
            anchors.fill: parent
            sourceItem: root.live ? root.backdropSource : null
            live: root.live
            smooth: true
            hideSource: false
        }
    }

    ShaderEffect {
        id: pass
        x: root.glassX
        y: root.glassY
        width: root.glassWidth
        height: root.glassHeight
        visible: width > 0 && height > 0

        readonly property variant backdropTex: backdropCapture
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property real radius: Math.min(root.radius, Math.min(width, height) / 2)
        readonly property real smoothing: root.smoothing
        readonly property real bevelHeight: root.bevelHeight
        readonly property real refraction: root.live ? root.refraction : 0.0
        readonly property real dispersion: root.dispersion
        readonly property real saturation: root.saturation
        readonly property real contrast: root.contrast
        readonly property real specularStrength: root.specularStrength
        readonly property real rimWidth: root.rimWidth
        readonly property real innerShadow: root.innerShadowStrength
        readonly property real darkMode: 0.0
        readonly property real hasBackdrop: root.live ? 1.0 : 0.0
        readonly property real reducedTransp: 0.0
        readonly property color tintColor: root.live ? root.backdropTint : root.fill
        readonly property color solidFallback: root.fill
        readonly property color hairlineColor: root.hairline
        readonly property vector2d lightDir: Qt.vector2d(-0.70710678, -0.70710678)
        readonly property real frost: root.live ? root.frost : 0.0
        readonly property real grain: root.live ? root.grain : 0.0
        readonly property real pixelRatio: Screen.devicePixelRatio
        readonly property real blurRadius: root.blurRadius
        readonly property real lensDepth: root.lensDepth
        readonly property real lensIor: root.lensIor
        readonly property real lensProfile: root.lensProfile
        readonly property real lensChroma: root.chroma
        readonly property real lensShininess: root.shininess
        readonly property real lensSheen: root.sheenStrength
        readonly property real lensAmbient: root.ambientOcclusion
        readonly property real lensAmbientRadius: root.ambientOcclusionRadius
        readonly property real lensRim: root.rimIntensity
        readonly property real lensRimReflects: root.rimReflects ? 1.0 : 0.0
        readonly property vector2d lensLight: Qt.vector2d(Math.cos(root.lightAngle * Math.PI / 180),
                                                          Math.sin(root.lightAngle * Math.PI / 180))

        // Authored GlassFace parameters, used when hasBackdrop == 0.
        readonly property color sheenColor: root.sheen
        readonly property real sheenReach: root.sheenReach
        readonly property color rimBrightColor: root.rimBright
        readonly property color rimDimColor: root.rimDim
        readonly property real rimOneSided: root.rimOneSided ? 1.0 : 0.0
        readonly property real innerWidth: root.innerWidth
        readonly property color innerBrightColor: root.innerBright
        readonly property color innerDimColor: root.innerDim
        readonly property color innerShadowColor: root.innerShadow
        readonly property real innerShadowDepth: root.innerShadowDepth
        readonly property color innerGlowColor: root.innerGlow
        readonly property real innerGlowDepth: root.innerGlowDepth
        readonly property real useAuthoredRim: root.live ? 0.0 : 1.0

        fragmentShader: "qrc:/qt/qml/WaveOS/Design/shaders/liquid_glass.frag.qsb"
    }
}
