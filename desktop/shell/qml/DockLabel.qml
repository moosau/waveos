import QtQuick
import QtQuick.Shapes
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The name of the icon the pointer is on, as the design's Dock shows it. Measured in a screen
// the design: a capsule of glass 26 high with corners of 12, the name 13 in from
// either end at 14, a point 7 deep under its middle whose tip is 7 over the largest icon;
// there in the first frame and gone in the frame the pointer leaves, never sliding from one
// icon to the next. Beside a Dock on the left or right it has no point and lies next to the
// icon.
//
// A window of its own, along the Dock's edge as the Dock's is, because its glass keeps the
// colour behind it where the Dock's does not, and a window has one kind of glass. It never
// takes the pointer.
Window {
    id: label

    required property var dock
    property string text
    // The icon's middle along the screen's edge.
    property real at: 0

    readonly property real unit: dock.unit
    readonly property real tail: dock.vertical ? 0 : 7 * unit
    readonly property real tip: dock.iconOffset + dock.tile * dock.maxZoom + 7 * unit

    width: dock.vertical ? Math.ceil(tip + 420) : Screen.width
    height: dock.vertical ? dock.height : Math.ceil(tip + tail + 26 * unit + 8)
    visible: text !== ""
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    title: "Dock Label"

    LayerShell.Window.scope: "tooltip"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: dock.sides
    LayerShell.Window.exclusionZone: 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    Item {
        id: capsule

        readonly property real corner: 12 * label.unit
        readonly property real along: Math.max(2 * corner + 22 * label.unit + 2, Math.round(name.implicitWidth + 26 * label.unit))

        width: along
        height: Math.round(26 * label.unit)
        x: label.dock.edge === "left" ? Math.round(label.tip)
         : label.dock.edge === "right" ? Math.round(label.width - label.tip - width)
         : Math.round(Math.max(4, Math.min(label.width - width - 4, label.at - width / 2)))
        y: label.dock.vertical ? Math.round(label.at - height / 2) : Math.round(label.height - label.tip - label.tail - height)

        D.GlassBackdrop {
            anchors.fill: parent
            radius: capsule.corner
            saturation: 1.5
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: label.dock.dark ? Qt.rgba(0.14, 0.14, 0.15, 0.62) : Qt.rgba(1, 1, 1, 0.60)
                strokeColor: label.dock.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.30)
                strokeWidth: 1

                PathSvg {
                    path: {
                        const u = label.unit, r = capsule.corner - 0.5;
                        const w = capsule.width - 0.5, b = capsule.height - 0.5;
                        const arc = " A " + r + " " + r + " 0 0 1 ";
                        const p = Math.max(capsule.corner + 11 * u, Math.min(capsule.width - capsule.corner - 11 * u, label.at - capsule.x));
                        const point = label.tail <= 0 ? "" : " H " + (p + 11 * u)
                            + " Q " + (p + 7 * u) + " " + b + " " + (p + 5.2 * u) + " " + (b + 1.8 * u)
                            + " L " + (p + u) + " " + (b + 6 * u) + " Q " + p + " " + (b + 7 * u) + " " + (p - u) + " " + (b + 6 * u)
                            + " L " + (p - 5.2 * u) + " " + (b + 1.8 * u) + " Q " + (p - 7 * u) + " " + b + " " + (p - 11 * u) + " " + b;
                        return "M " + (0.5 + r) + " 0.5 H " + (w - r) + arc + w + " " + (0.5 + r) + " V " + (b - r) + arc + (w - r) + " " + b
                            + point + " H " + (0.5 + r) + arc + "0.5 " + (b - r) + " V " + (0.5 + r) + arc + (0.5 + r) + " 0.5 Z";
                    }
                }
            }
        }
        Text {
            id: name
            x: Math.round((capsule.width - width) / 2)
            y: Math.round((capsule.height - height) / 2 + 0.5 * label.unit)
            text: label.text
            textFormat: Text.PlainText
            font.pixelSize: Math.round(14 * label.unit)
            color: label.dock.dark ? Qt.rgba(1, 1, 1, 0.90) : Qt.rgba(0, 0, 0, 0.85)
        }
    }
}
