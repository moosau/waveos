import QtQuick
import QtQuick.Shapes

// The power sign: a ring open at the top, with a stroke standing in the opening.
Shape {
    id: sign

    property color color: "white"
    readonly property real line: width * 0.11

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: sign.color
        strokeWidth: sign.line
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: sign.width / 2
            centerY: sign.height * 0.54
            radiusX: sign.width * 0.4
            radiusY: radiusX
            startAngle: -55
            sweepAngle: 290
        }
    }
    ShapePath {
        strokeColor: sign.color
        strokeWidth: sign.line
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        startX: sign.width / 2
        startY: sign.height * 0.07
        PathLine {
            x: sign.width / 2
            y: sign.height * 0.48
        }
    }
}
