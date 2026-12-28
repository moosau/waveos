import QtQuick
import QtQuick.Shapes
import WaveOSShell

Shape {
    id: glyph
    property string path
    property color ink: Look.searchDim
    property real size: 24
    property real line: 1.6

    width: 24
    height: 24
    scale: size / 24
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: glyph.ink
        strokeWidth: glyph.line
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg {
            path: glyph.path
        }
    }
}
