import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A radio button: the kit's Radio Button, a circle and its label, at any of the five
// sizes. Off, on and mixed; idle, held and disabled; in the window in use or another:
// each is the kit's variant, from Tokens.radioButtonLooks. Radio buttons with the same
// parent are exclusive, as Qt's are.
T.RadioButton {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus
    // The kit's third state, a dash in the circle: for a choice that holds for some of
    // what is selected and not for the rest.
    property bool mixed: false

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: {
        const selection = mixed ? "mixed" : checked ? "on" : "off";
        const kitState = !enabled ? "disabled" : down ? "clicked" : "idle";
        return Tokens.radioButtonLooks[[selection, kitState, windowActive ? "active" : "inactive"].join(".")];
    }
    // The grey of the radio button: black, or white in Dark, at 9.9%; 18.8% while held; 14.1% when
    // checked in a window not in use (where the accent goes grey); disabled, the look's half
    // of that: measured. The kit has 5% and 15%.
    readonly property real fillOpacity: down ? (Tokens.dark ? 0.16 : 0.14)
                                        : (checked || mixed) && !windowActive ? (Tokens.dark ? 0.13 : 0.10)
                                        : (Tokens.dark ? 0.085 : 0.055)
    // Its label, and its mark in a window not in use, are in the plain label colours
    // (labelColor, 85%; tertiaryLabelColor, 25%), not the kit's vibrant greys: measured as above.
    readonly property var plainColor: ({ "labelsVibrantPrimary": "labelsPrimary", "labelsVibrantTertiary": "labelsTertiary",
                                         "glyphsNeutralIdle": "labelsPrimary", "glyphsNeutralDisabled": "labelsTertiary" })

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding,
                             implicitIndicatorHeight + topPadding + bottomPadding)
    padding: 0
    // WaveOS's gap between circle and label is 3 points wider than the kit's, 6 at the
    // regular size: measured.
    spacing: metrics.radioButtonSpacing + 3

    font.weight: Tokens.controlLabel.weight
    font.letterSpacing: Tokens.controlLabel.letterSpacing
    font.pixelSize: metrics.globalFontSize

    indicator: Item {
        id: circle

        readonly property color ink: control.look.glyph ? control.colors[control.plainColor[control.look.glyphColor] ?? control.look.glyphColor] : "transparent"

        implicitWidth: control.metrics.radioButtonWidth
        implicitHeight: control.metrics.radioButtonWidth
        x: control.mirrored ? control.width - width - control.rightPadding : control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2

        Bezel {
            anchors.fill: parent
            radius: width / 2
            layers: control.look.bezel
            fillOpacity: control.fillOpacity
            opacity: control.look.bezelOpacity
            colors: control.colors
        }

        Rectangle {
            visible: control.look.glyph === "dot"
            anchors.centerIn: parent
            width: control.metrics.radioButtonWidthDot
            height: width
            radius: width / 2
            color: circle.ink
            opacity: control.look.glyphOpacity
        }

        Rectangle {
            visible: control.look.glyph === "dash"
            anchors.centerIn: parent
            width: control.metrics.radioButtonWidthDash
            height: control.metrics.radioButtonHeightDash
            radius: height / 2
            color: circle.ink
            opacity: control.look.glyphOpacity
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: width / 2
            color: control.colors.accent
        }
    }

    contentItem: Text {
        readonly property real room: control.indicator.width + (control.text ? control.spacing : 0)

        leftPadding: control.mirrored ? 0 : room
        rightPadding: control.mirrored ? room : 0
        text: control.text
        font: control.font
        color: control.colors[control.plainColor[control.look.label] ?? control.look.label]
        opacity: control.look.labelOpacity
        lineHeight: Tokens.lineHeight(control.font.pixelSize)
        lineHeightMode: Text.FixedHeight
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
