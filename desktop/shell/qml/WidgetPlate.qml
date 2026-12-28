import QtQuick
import WaveOS.Design
import WaveOSShell

// What a widget on the desktop lies on: the wallpaper behind it blurred by the window
// manager and darkened a little, with a faint light rim, as the Clock's on the design; or,
// with `card`, a white card, as the Calendar's. Both cast the same broad, soft shadow.
// Made of the design system's three parts of glass, with the widgets' own figures (Look).
//
// The buttons under the widgets and the gallery lie on it too, with a fill of their own,
// rather than on the shell's Glass: the window manager blurs a whole window with one
// strength of colour, the first its glass asks for, and the widgets' is plainer than a
// panel's.
Item {
    id: plate

    property bool card: false
    property real radius: WidgetMetrics.widgetRadius
    // In place of the plate's or the card's fill.
    property var fill: undefined
    property real rimWidth: card ? 0 : 1
    property color hairline: "transparent"
    property bool shadow: true
    // Set while the desktop is not being edited: only the widgets then take the pointer,
    // and everything else on the screen goes through to the desktop under them.
    property bool maskInput: true
    // Off for the gallery's pictures, which lie on the gallery's own glass: a picture
    // scrolled out of the gallery's sight would still leave its blur on the screen.
    property bool blurred: true
    // How strong the colours behind stay; the widgets' pale look in front of a window
    // takes most of them away (WidgetMetrics.widgetDimSaturation).
    property real saturation: WidgetMetrics.widgetPlateSaturation

    GlassShadow {
        visible: plate.shadow
        anchors.fill: parent
        anchors.margins: -WidgetMetrics.widgetShadowRoom
        leftMargin: WidgetMetrics.widgetShadowRoom
        rightMargin: WidgetMetrics.widgetShadowRoom
        topMargin: WidgetMetrics.widgetShadowRoom
        bottomMargin: WidgetMetrics.widgetShadowRoom
        radius: plate.radius
        color: WidgetMetrics.widgetShadow
        offset: WidgetMetrics.widgetShadowOffset
        blur: WidgetMetrics.widgetShadowBlur
        contactColor: "transparent"
    }

    GlassBackdrop {
        anchors.fill: parent
        radius: plate.radius
        // A white card hides what is behind it; it is blurred only for the pointer's sake,
        // since the blur's region is also where the window takes the pointer.
        active: plate.blurred
        saturation: plate.saturation
        maskInput: plate.maskInput
    }

    GlassShaderFace {
        anchors.fill: parent
        anchors.margins: -1
        outset: 1
        radius: plate.radius
        fill: plate.fill !== undefined ? plate.fill : plate.card ? WidgetMetrics.widgetCard : WidgetMetrics.widgetPlateFill
        sheen: "transparent"
        rimWidth: plate.rimWidth
        rimBright: WidgetMetrics.widgetRimBright
        rimDim: WidgetMetrics.widgetRimDim
        innerWidth: 0
        hairline: plate.hairline
    }
}
