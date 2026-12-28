pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import WaveOS.Design

// A colour well: the kit's Color Well, a disc of the chosen `color` inside a ring of the
// spectrum, that opens a colour picker. While its picker is open (`checked`, the kit's
// "Color Selected") the whole disc is the spectrum, lit from the middle. The spectrum and
// the light are the kit's gradients, from Tokens.colorWellGradients.
T.AbstractButton {
    id: control

    property color color: "red"
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active
    property bool focusRingVisible: visualFocus

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property real size: Tokens.colorWellSize

    checkable: true
    focusPolicy: Qt.TabFocus
    implicitWidth: size
    implicitHeight: size
    padding: 0
    opacity: enabled ? 1 : 0.5

    // The kit's angular gradient starts at the top and runs clockwise; Qt's conical one
    // starts at three o'clock and runs anticlockwise, so it is turned and its stops
    // reversed.
    component Spectrum: ConicalGradient {
        centerX: control.size / 2
        centerY: control.size / 2
        angle: 90
        GradientStop { position: 1 - Tokens.colorWellGradients.spectrum[0][0]; color: Tokens.colorWellGradients.spectrum[0][1] }
        GradientStop { position: 1 - Tokens.colorWellGradients.spectrum[1][0]; color: Tokens.colorWellGradients.spectrum[1][1] }
        GradientStop { position: 1 - Tokens.colorWellGradients.spectrum[2][0]; color: Tokens.colorWellGradients.spectrum[2][1] }
        GradientStop { position: 1 - Tokens.colorWellGradients.spectrum[3][0]; color: Tokens.colorWellGradients.spectrum[3][1] }
        GradientStop { position: 1 - Tokens.colorWellGradients.spectrum[4][0]; color: Tokens.colorWellGradients.spectrum[4][1] }
        GradientStop { position: 1 - Tokens.colorWellGradients.spectrum[5][0]; color: Tokens.colorWellGradients.spectrum[5][1] }
    }

    background: Item {
        implicitWidth: control.size
        implicitHeight: control.size

        // Not open: the ring, as wide as the kit's stroke, inside the disc's edge.
        Shape {
            visible: !control.checked
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillGradient: Spectrum {}
                strokeColor: "transparent"
                fillRule: ShapePath.OddEvenFill
                PathSvg {
                    path: {
                        const s = control.size, r = s / 2, q = r - Tokens.colorWellRing;
                        return `M ${s} ${r} A ${r} ${r} 0 1 1 0 ${r} A ${r} ${r} 0 1 1 ${s} ${r} Z`
                             + ` M ${r + q} ${r} A ${q} ${q} 0 1 1 ${r - q} ${r} A ${q} ${q} 0 1 1 ${r + q} ${r} Z`;
                    }
                }
            }
        }

        Rectangle {
            visible: !control.checked
            x: Tokens.colorWellSwatchInset
            y: Tokens.colorWellSwatchInset
            width: Tokens.colorWellSwatch
            height: width
            radius: width / 2
            color: control.color
        }

        // Open: the spectrum over the whole disc, and the kit's white light from its middle.
        Shape {
            visible: control.checked
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillGradient: Spectrum {}
                strokeColor: "transparent"
                PathAngleArc {
                    centerX: control.size / 2
                    centerY: control.size / 2
                    radiusX: control.size / 2
                    radiusY: radiusX
                    sweepAngle: 360
                }
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: control.size / 2
                    centerY: control.size / 2
                    centerRadius: control.size / 2
                    focalX: centerX
                    focalY: centerY
                    GradientStop { position: Tokens.colorWellGradients.highlight[0][0]; color: Tokens.colorWellGradients.highlight[0][1] }
                    GradientStop { position: Tokens.colorWellGradients.highlight[1][0]; color: Tokens.colorWellGradients.highlight[1][1] }
                    GradientStop { position: Tokens.colorWellGradients.highlight[2][0]; color: Tokens.colorWellGradients.highlight[2][1] }
                    GradientStop { position: Tokens.colorWellGradients.highlight[3][0]; color: Tokens.colorWellGradients.highlight[3][1] }
                }
                PathAngleArc {
                    centerX: control.size / 2
                    centerY: control.size / 2
                    radiusX: control.size / 2
                    radiusY: radiusX
                    sweepAngle: 360
                }
            }
        }

        FocusRing {
            anchors.fill: parent
            visible: control.focusRingVisible
            radius: width / 2
            color: control.colors.accent
        }
    }
}
