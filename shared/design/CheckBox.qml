import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import WaveOS.Design

// A checkbox: the kit's Checkboxes, a rounded box and its label, at any of the five
// sizes. Off, on, and mixed (Qt.PartiallyChecked, with tristate set); idle, held and
// disabled; in the window in use or another: each is the kit's variant, from
// Tokens.checkBoxLooks.
T.CheckBox {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property Metrics metrics: Tokens.metrics(controlSize)
    readonly property var look: {
        const selection = checkState === Qt.PartiallyChecked ? "mixed" : checkState === Qt.Checked ? "on" : "off";
        const kitState = !enabled ? "disabled" : down ? "clicked" : "idle";
        return Tokens.checkBoxLooks[[selection, kitState, windowActive ? "active" : "inactive"].join(".")];
    }
    // The grey of the checkbox: black, or white in Dark, at 9.9%; 18.8% while held; 14.1% when
    // checked in a window not in use (where the accent goes grey); disabled, the look's half
    // of that: measured. The kit has 5% and 15%.
    readonly property real fillOpacity: down ? (Tokens.dark ? 0.16 : 0.14)
                                        : checkState !== Qt.Unchecked && !windowActive ? (Tokens.dark ? 0.13 : 0.10)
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
    // The kit ties the gap between box and label to the radio button's. WaveOS's is 3
    // points wider than the kit's, 6 at the regular size: measured.
    spacing: metrics.radioButtonSpacing + 3

    font.weight: Tokens.controlLabel.weight
    font.letterSpacing: Tokens.controlLabel.letterSpacing
    font.pixelSize: metrics.globalFontSize

    indicator: Item {
        id: box

        readonly property color ink: control.look.glyph ? control.colors[control.plainColor[control.look.glyphColor] ?? control.look.glyphColor] : "transparent"

        implicitWidth: control.metrics.checkboxesWidth
        implicitHeight: control.metrics.checkboxesWidth
        x: control.mirrored ? control.width - width - control.rightPadding : control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2

        Bezel {
            anchors.fill: parent
            radius: control.metrics.checkboxesRadius
            layers: control.look.bezel
            fillOpacity: control.fillOpacity
            opacity: control.look.bezelOpacity
            colors: control.colors
        }

        // The check: a stroke drawn here through the points of the kit's checkmark (its
        // ends and its corner, as fractions of the checkmark's box), as thick as the
        // kit's is (0.19 of the box's width), so that it is the kit's shape at every size
        // without its outline being copied.
        Shape {
            id: check

            visible: control.look.glyph === "check"
            anchors.centerIn: parent
            width: control.metrics.checkboxesWidthCheckmark
            height: control.metrics.checkboxesHeightCheckmark
            opacity: control.look.glyphOpacity
            preferredRendererType: Shape.CurveRenderer
            Behavior on opacity { NumberAnimation { duration: Motion.instant; easing.type: Motion.outCubic } }

            ShapePath {
                strokeColor: box.ink
                strokeWidth: check.width * 0.19
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: check.width * 0.097
                startY: check.height * 0.534

                PathLine {
                    x: check.width * 0.393
                    y: check.height * 0.89
                }
                PathLine {
                    x: check.width * 0.903
                    y: check.height * 0.101
                }
            }
        }

        Rectangle {
            visible: control.look.glyph === "dash"
            anchors.centerIn: parent
            width: control.metrics.radioButtonWidthDash
            height: control.metrics.radioButtonHeightDash
            radius: height / 2
            color: box.ink
            opacity: control.look.glyphOpacity
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: control.metrics.checkboxesRadius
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
