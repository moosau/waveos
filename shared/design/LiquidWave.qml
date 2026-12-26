import QtQuick
import QtQuick.Effects
import WaveOS.Design

// Liquid Wave: the kit's three glass materials (Materials / Liquid Wave - Large, Medium,
// Small), what menus, alerts, notifications, sidebars and toolbar buttons are made of. Put
// one behind a panel's content, the size of the panel.
//
// What is behind the window is blurred there by the window manager (GlassBackdrop: KWin's
// blur behind, in the glass's rounded shape), and over it this draws the material's fill,
// the light on its rim and, outside it, its shadow. The kit's glass effect also bends and
// splits the light behind it (refraction, dispersion); no window manager WaveOS runs on can,
// so those are not drawn. Where nothing blurs (no KWin, or an X11 session without its
// blur), the fill alone is drawn, over whatever is behind.
//
// The shadow is drawn past the item's edges; a window holding only glass has to leave room
// for it round the glass, or it is cut off.
Item {
    id: glass

    // The kit's three materials. Large and Medium are for panels (Large for the biggest,
    // the Dock and sheets of glass; Medium for menus, alerts, sidebars, notifications),
    // Small for controls on glass: toolbar buttons and their groups.
    enum Size {
        Large,
        Medium,
        Small
    }

    property int size: LiquidWave.Medium
    // The Small glass's Primary state: tinted with the accent, for the one button on glass
    // that does the main thing.
    property bool primary: false
    property bool dark: Tokens.dark
    // The glass's corners: the kit's for the material unless set (a capsule for Small).
    property real radius: Math.min(look.radius, Math.min(width, height) / 2)
    // Off, and what is behind is not blurred: for glass on glass, which is blurred already.
    property bool blur: true
    // The shadow: the material's own unless set (a list as Tokens gives them; the first is
    // the wide one, the second, if any, the tight one under the edge). Empty for none.
    property var shadows: look.shadow
    // Set on the one glass that is a window's whole content: the clear room round it, where
    // the shadow is, then lets clicks through to what is under the window.
    property bool maskInput: false
    // What is behind the glass, besides blurred, made stronger or weaker: 1 leaves it as it
    // is. The kit gives none of these; the shell sets its own.
    property real saturation: 1
    property real contrast: 1
    property real intensity: 1
    // Set for glass that lies over its own window's content, as a popup inside the window
    // does (an app's alerts and menus). The window manager blurs only what is behind the
    // window, so there the window's text and controls would show sharp through the fill;
    // in Dark, whose glass is the clearer, as clearly as what is on the glass. So the
    // window's background goes under the glass, at 85%: what is under it is then left at
    // about a twentieth in Light and a tenth in Dark, faint as under the blurred glass.
    // And what of the window is under the glass is blurred here, as the window manager
    // blurs what is behind a window: faint but sharp, a switch or a line of text still
    // read through a menu, which WaveOS's never lets.
    property bool overWindow: false
    // How far the window's content under the glass is spread (MultiEffect's blurMax, in
    // pixels; about a sigma of a third of it). WaveOS's menu leaves nothing under it legible.
    property int windowBlur: 48

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.liquidGlassLooks[
        ["large", "medium", primary ? "smallPrimary" : "small"][size]]
    // Whether the window manager is blurring behind this glass. WaveOS's Reduce
    // Transparency preference turns the glass into a calm opaque tint instead of blurring.
    readonly property bool reduced: Design.reducedTransparency
    readonly property bool blurred: blur && backdrop.available && !reduced
    // The material's fill: WaveOS's frosted tint for the size unless set (a window's
    // sidebar sets its own, SidebarPanel).
    property color fill: {
        const c = colors[look.fill[0]];
        if (reduced) {
            const w = colors.windowBackground;
            return Qt.rgba(w.r, w.g, w.b, 0.94);
        }
        return Qt.rgba(c.r, c.g, c.b, c.a * look.fill[1]);
    }

    // How far the shadow reaches past the glass: three sigmas of its blur (the blur as
    // Figma gives it is twice the sigma) and its offset.
    readonly property var wide: shadows.length > 0 ? shadows[0] : null
    readonly property var tight: shadows.length > 1 ? shadows[1] : null
    readonly property real reach: Math.ceil(Math.max(wide ? 1.5 * wide.blur + Math.abs(wide.y) : 0,
                                                     tight ? 1.5 * tight.blur + Math.abs(tight.y) : 0)) + 1

    GlassShadow {
        visible: glass.wide !== null
        anchors.fill: parent
        anchors.margins: -glass.reach
        leftMargin: glass.reach
        rightMargin: glass.reach
        topMargin: glass.reach
        bottomMargin: glass.reach
        radius: glass.radius
        color: glass.wide ? glass.wide.color : "transparent"
        offset: glass.wide ? glass.wide.y : 0
        blur: glass.wide ? glass.wide.blur : 0
        contactColor: glass.tight ? glass.tight.color : "transparent"
        contactOffset: glass.tight ? glass.tight.y : 0
        contactBlur: glass.tight ? glass.tight.blur : 0
    }

    // The window's content under the glass, blurred: a picture of each of the window's
    // top-level items, but not the one the glass is in (a popup's overlay, which would
    // picture the glass itself), taken over the glass and a margin round it so that the
    // blur has something at its edges, blurred, then cut to the glass's shape. Only for
    // glass in the window it lies over: a popup in a window of its own has nothing of it
    // here, and the window manager blurs what is behind it.
    Item {
        id: cut

        visible: under.layers.length > 0
        anchors.fill: parent
        // A layer is as big as its item: the margin is cut off here, and the corners by
        // the glass's shape.
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
        }

        Item {
            id: under

            readonly property real margin: glass.windowBlur
            // The items pictured, and where the glass is on each, found when it shows.
            property var layers: []

            function find() {
                const root = glass.Window.contentItem;
                if (!glass.overWindow || !glass.visible || !root) {
                    layers = [];
                    return;
                }
                const mine = [];
                for (let p = glass; p; p = p.parent) {
                    mine.push(p);
                }
                const found = [];
                for (const child of root.children) {
                    if (child.visible && mine.indexOf(child) < 0) {
                        found.push({ "item": child,
                                     "rect": glass.mapToItem(child, -margin, -margin,
                                                             glass.width + 2 * margin, glass.height + 2 * margin) });
                    }
                }
                layers = found;
            }

            x: -margin
            y: -margin
            width: glass.width + 2 * margin
            height: glass.height + 2 * margin
            layer.enabled: cut.visible
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1
                blurMax: glass.windowBlur
            }

            Repeater {
                model: under.layers

                ShaderEffectSource {
                    required property var modelData

                    anchors.fill: parent
                    sourceItem: modelData.item
                    sourceRect: modelData.rect
                    live: true
                }
            }

            // Found again once a popup has been put in place and has finished coming in.
            Timer {
                id: settle
                interval: 250
                onTriggered: under.find()
            }
            Connections {
                target: glass
                function onVisibleChanged() {
                    under.find();
                    Qt.callLater(under.find);
                    settle.restart();
                }
                function onWidthChanged() { under.find(); }
                function onHeightChanged() { under.find(); }
                function onOverWindowChanged() { under.find(); }
            }
            Component.onCompleted: find()
        }
    }
    // The glass's shape, to cut the picture above to.
    SquircleRect {
        id: shape

        visible: false
        anchors.fill: parent
        radius: glass.radius
        color: "white"
        layer.enabled: cut.visible
    }

    SquircleRect {
        visible: glass.overWindow
        anchors.fill: parent
        radius: glass.radius
        color: Qt.rgba(glass.colors.windowBackground.r, glass.colors.windowBackground.g,
                       glass.colors.windowBackground.b, 0.85)
    }

    GlassBackdrop {
        id: backdrop

        anchors.fill: parent
        radius: glass.radius
        active: glass.blur && !glass.reduced
        saturation: glass.saturation
        contrast: glass.contrast
        intensity: glass.intensity
        maskInput: glass.maskInput
    }

    // The fill and the specular rim, as WaveOS draws them: bright at the top left and the
    // bottom right and half there between. No dark hairline or extra sheen: in Light they
    // turned glass buttons and sidebars grey.
    GlassShaderFace {
        anchors.fill: parent
        anchors.margins: -1
        outset: 1
        radius: glass.radius
        fill: glass.fill
        rimWidth: glass.look.bevel
        rimBright: !glass.dark ? Qt.rgba(1, 1, 1, glass.look.specular)
                   : glass.size === LiquidWave.Small && !glass.primary ? "transparent" : glass.colors.edge
        rimDim: !glass.dark ? Qt.rgba(1, 1, 1, glass.look.specular / 2)
                : glass.size === LiquidWave.Small && !glass.primary ? "transparent" : glass.colors.edge
        hairline: "transparent"
        innerWidth: 0
    }
}
