import QtQuick
import QtQuick.Window

// Unified GPU Liquid Glass surface for WaveOS.
// Renders G2-continuous squircle geometry, curved bevel refraction, subtle chromatic
// dispersion, backdrop vibrancy, normal-driven specular rim glint, inner bevel shading,
// and analytical GPU drop/contact shadows — zero CPU QPainter or QImage blur hacks.
Item {
    id: root

    // Material tier: "clear" | "floating" | "sidebar" | "control" | "solid"
    property string tier: "floating"
    property real radius: KitTokens.radiusPopover
    property real smoothing: KitTokens.squircleSmoothing

    // Optional live scene item underneath this glass (enables in-window GPU refraction).
    // When null, renders as a compositor-ready glass face overlay (for waveos-kwin-glass).
    property Item backdropSource: null

    // Optional visual overrides
    property color customTint: "transparent"
    property bool shadowEnabled: tier !== "clear"
    property real refractionMultiplier: 1.0
    property real dispersionMultiplier: 1.0
    property real blurMultiplier: 1.0
    property real specularMultiplier: 1.0

    // Cutefish glass lens parameters (superellipse refraction, dispersion, rim, AO).
    property real lensDepth: 16
    property real lensIor: 1.7
    property real lensProfile: 2.5
    property real lightAngle: 50
    property real lensShininess: 42
    property real lensSheen: 0
    property real lensAmbient: 0
    property real lensAmbientRadius: 4
    property real lensRim: 0.8
    property bool lensReflects: false

    // Touch KitTokens.dark explicitly so the material spec re-evaluates on theme changes
    // (tints and shadows differ between Light and Dark).
    readonly property var _spec: {
        const _themeDependency = KitTokens.dark;
        return KitTokens.glassTier(tier);
    }
    readonly property bool _useSolid: KitTokens.reducedTransparency || tier === "solid"
    // The backdrop capture layer stays enabled for as long as a backdrop source
    // exists, even while the solid accessibility fallback is active. Toggling
    // layer.enabled off and back on loses the layer texture permanently, so the
    // fallback is applied purely in the shader via hasBackdrop.
    readonly property bool _liveBackdrop: backdropSource !== null && width > 0 && height > 0
    readonly property bool _showBackdrop: _liveBackdrop && !_useSolid

    readonly property real _effectiveRadius: Math.min(radius, Math.min(width, height) * 0.5)
    readonly property real _blurPx: Math.min(96, Math.max(0, _spec.blurMax * blurMultiplier * KitTokens.glassBlurScale))
    readonly property real _shadowPad: shadowEnabled ? Math.ceil(_spec.shadowBlur * 1.5 + Math.abs(_spec.shadowOffsetY)) + 4 : 0

    readonly property color _resolvedTint: {
        if (customTint.a > 0.001) {
            return customTint;
        }
        return _spec.tint;
    }

    // Track position relative to backdropSource whenever ancestors move/resize
    property rect _mappedRect: Qt.rect(0, 0, Math.max(1, width), Math.max(1, height))

    function syncBackdropRect() {
        if (!backdropSource || width <= 0 || height <= 0) {
            return;
        }
        const pt = root.mapToItem(backdropSource, 0, 0);
        _mappedRect = Qt.rect(pt.x, pt.y, root.width, root.height);
    }

    onXChanged: syncBackdropRect()
    onYChanged: syncBackdropRect()
    onWidthChanged: syncBackdropRect()
    onHeightChanged: syncBackdropRect()
    onVisibleChanged: syncBackdropRect()
    onBackdropSourceChanged: syncBackdropRect()
    Component.onCompleted: Qt.callLater(syncBackdropRect)

    Connections {
        target: root.parent
        ignoreUnknownSignals: true
        function onXChanged() { root.syncBackdropRect(); }
        function onYChanged() { root.syncBackdropRect(); }
        function onWidthChanged() { root.syncBackdropRect(); }
        function onHeightChanged() { root.syncBackdropRect(); }
    }

    // Analytical GPU drop + contact shadow (cut out beneath translucent glass)
    ShaderEffect {
        id: shadowPass
        visible: root.shadowEnabled && root.width > 0 && root.height > 0
        x: -root._shadowPad
        y: -root._shadowPad
        width: root.width + root._shadowPad * 2
        height: root.height + root._shadowPad * 2
        z: -1

        readonly property vector2d itemSize: Qt.vector2d(width, height)
        readonly property vector2d panelSize: Qt.vector2d(root.width, root.height)
        readonly property real radius: root._effectiveRadius
        readonly property real smoothing: root.smoothing
        readonly property real blurRadius: root._spec.shadowBlur
        readonly property real offsetY: root._spec.shadowOffsetY
        readonly property real contactBlur: 4.0
        readonly property real contactY: 1.5
        readonly property color ambientColor: Qt.rgba(0, 0, 0, root._spec.shadowAlpha)
        readonly property color contactColor: Qt.rgba(0, 0, 0, root._spec.shadowAlpha * 0.65)

        fragmentShader: "qrc:/qt/qml/WaveOS/Kit/shaders/glass_shadow.frag.qsb"
    }

    // Offscreen GPU backdrop capture (raw, live). The frosted blur is performed
    // inside liquid_glass.frag itself; layer.effect / MultiEffect are not used
    // because Qt renders this offscreen capture without applying a layer effect.
    Item {
        id: backdropCapture
        visible: false
        width: Math.max(1, Math.ceil(root.width))
        height: Math.max(1, Math.ceil(root.height))
        layer.enabled: root._liveBackdrop
        layer.smooth: true

        ShaderEffectSource {
            anchors.fill: parent
            sourceItem: root._liveBackdrop ? root.backdropSource : null
            sourceRect: root._mappedRect
            live: root._liveBackdrop
            smooth: true
            hideSource: false
        }
    }

    // Main optical Liquid Glass pass (refraction + dispersion + vibrancy + specular rim)
    ShaderEffect {
        id: glassPass
        anchors.fill: parent
        visible: root.width > 0 && root.height > 0

        readonly property variant backdropTex: backdropCapture
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property real radius: root._effectiveRadius
        readonly property real smoothing: root.smoothing
        readonly property real bevelHeight: root._spec.bevelHeight
        readonly property real refraction: root._spec.refraction * root.refractionMultiplier * KitTokens.glassRefractionScale
        readonly property real dispersion: root._spec.dispersion * root.dispersionMultiplier * KitTokens.glassDispersionScale
        readonly property real saturation: root._spec.saturation
        readonly property real contrast: root._spec.contrast
        readonly property real specularStrength: root._spec.specular * root.specularMultiplier * KitTokens.glassSpecularScale
        readonly property real rimWidth: root._spec.rimWidth
        readonly property real innerShadow: root._spec.innerShadow
        readonly property real darkMode: KitTokens.dark ? 1.0 : 0.0
        readonly property real hasBackdrop: root._showBackdrop ? 1.0 : 0.0
        readonly property real reducedTransp: root._useSolid ? 1.0 : 0.0
        readonly property color tintColor: root._resolvedTint
        readonly property color solidFallback: root._spec.solid
        readonly property color hairlineColor: KitTokens.borderHairline
        readonly property vector2d lightDir: Qt.vector2d(-0.7071, -0.7071)
        readonly property real frost: root._spec.frost
        readonly property real grain: root._spec.grain
        readonly property real pixelRatio: Screen.devicePixelRatio
        readonly property real blurRadius: root._blurPx
        readonly property real lensDepth: root.lensDepth
        readonly property real lensIor: root.lensIor
        readonly property real lensProfile: root.lensProfile
        readonly property real lensChroma: Math.min(0.08, Math.max(0.0, root._spec.dispersion * 0.04))
        readonly property real lensShininess: root.lensShininess
        readonly property real lensSheen: root.lensSheen
        readonly property real lensAmbient: root.lensAmbient
        readonly property real lensAmbientRadius: root.lensAmbientRadius
        readonly property real lensRim: root.lensRim
        readonly property real lensRimReflects: root.lensReflects ? 1.0 : 0.0
        readonly property vector2d lensLight: Qt.vector2d(Math.cos(root.lightAngle * Math.PI / 180),
                                                          Math.sin(root.lightAngle * Math.PI / 180))

        fragmentShader: "qrc:/qt/qml/WaveOS/Kit/shaders/liquid_glass.frag.qsb"
    }
}
