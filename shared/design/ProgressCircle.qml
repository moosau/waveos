import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import WaveOS.Design

// A circular progress indicator: the kit's Progress Circular, a faint ring with an arc of
// the accent round it from the top, clockwise, as far as the value; small (for Mini and
// Small controls) or large. Built on ProgressBar, so `value`, `from`, `to` are Qt's.
// Indeterminate, a quarter of the ring turns round it: the kit draws no spinner, so this
// is the kit's arc set turning, at WaveOS's speed.
T.ProgressBar {
    id: control

    property int controlSize: Design.Medium
    property bool dark: Tokens.dark
    property bool windowActive: Tokens.alwaysActive || Window.active

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.progressLooks.circle
    readonly property bool small: controlSize <= Design.Small
    readonly property real diameter: small ? Tokens.progressCircleSmall : Tokens.progressCircleLarge
    readonly property real ringWidth: small ? Tokens.progressCircleSmallRingWidth : Tokens.progressCircleLargeRingWidth

    implicitWidth: diameter
    implicitHeight: diameter

    background: Shape {
        implicitWidth: control.diameter
        implicitHeight: control.diameter
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: control.colors[control.look.track]
            strokeWidth: control.ringWidth
            fillColor: "transparent"

            PathAngleArc {
                centerX: control.diameter / 2
                centerY: control.diameter / 2
                radiusX: (control.diameter - control.ringWidth) / 2
                radiusY: radiusX
                startAngle: 0
                sweepAngle: 360
            }
        }
    }

    contentItem: Shape {
        id: arc

        implicitWidth: control.diameter
        implicitHeight: control.diameter
        preferredRendererType: Shape.CurveRenderer

        RotationAnimation on rotation {
            running: control.indeterminate && control.visible && !Motion.reduced
            from: 0
            to: 360
            duration: Tokens.progressSpinDuration
            loops: Animation.Infinite
        }

        ShapePath {
            strokeColor: control.colors[control.look.arc]
            strokeWidth: control.ringWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: control.diameter / 2
                centerY: control.diameter / 2
                radiusX: (control.diameter - control.ringWidth) / 2
                radiusY: radiusX
                // From the top, clockwise.
                startAngle: -90
                sweepAngle: control.indeterminate ? 90 : 360 * control.position
            }
        }
    }
}
