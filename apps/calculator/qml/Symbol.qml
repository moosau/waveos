import QtQuick
import QtQuick.Shapes
import WaveOS.Design

// The symbols the calculator shows, drawn as strokes in a square `size` across: "delete"
// (the ⌫ key), "calculator" (the mode key).
Item {
    id: symbol

    property string kind: "delete"
    property color color: Tokens.colors.labelsPrimary
    property real size: 24
    // As heavy as the regular weight of the other symbols at this size.
    readonly property real lineWidth: Math.max(1.2, size * 0.075)

    implicitWidth: size
    implicitHeight: size

    // The strokes of each kind, as lists of points in the square, 0 to 1; a closed outline
    // repeats its first point.
    readonly property var strokes: ({
        "delete": [
            [[0.36, 0.24], [0.9, 0.24], [0.9, 0.76], [0.36, 0.76], [0.1, 0.5], [0.36, 0.24]],
            [[0.5, 0.38], [0.74, 0.62]],
            [[0.74, 0.38], [0.5, 0.62]]
        ],
        "calculator": [
            [[0.34, 0.3], [0.66, 0.3]]
        ]
    })

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // The calculator body.
        ShapePath {
            strokeColor: symbol.kind === "calculator" ? symbol.color : "transparent"
            strokeWidth: symbol.lineWidth
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin

            PathRectangle {
                x: symbol.size * 0.22
                y: symbol.size * 0.1
                width: symbol.size * 0.56
                height: symbol.size * 0.8
                radius: symbol.size * 0.12
            }
        }

        ShapePath {
            strokeColor: symbol.color
            strokeWidth: symbol.lineWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathMultiline {
                paths: (symbol.strokes[symbol.kind] || []).map(
                    line => line.map(p => Qt.point(p[0] * symbol.size, p[1] * symbol.size)))
            }
        }
    }

    // The calculator's keys: a grid of dots under its display.
    Grid {
        visible: symbol.kind === "calculator"
        x: symbol.size * 0.31
        y: symbol.size * 0.45
        columns: 3
        spacing: symbol.size * 0.08

        Repeater {
            model: 9

            Rectangle {
                width: symbol.size * 0.073
                height: width
                radius: width / 2
                color: symbol.color
            }
        }
    }
}
