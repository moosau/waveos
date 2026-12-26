pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import WaveOS.Design

// The kit's symbols, which WaveOS draws itself as strokes and small shapes at the
// size and weight the kit sets each in: every control and container that carries one
// draws it with this.
//
//     Glyph { name: "chevronLeft"; size: 17; weight: Font.DemiBold; color: Tokens.colors.accentLabel }
//
// Names:
//   chevronLeft, chevronRight, chevronUp, chevronDown, chevronUpDown   (pop-ups, steppers,
//       disclosures, submenus, sort order, Back)
//   magnifier, clear, help                       (search field, help button)
//   check, dash                                  (menu items)
//   close, minimize, zoom                        (the traffic lights' marks)
//   info, more                                   (a form row's trailing marks)
//   command, shift, option, control              (a menu item's shortcut: ⌘ ⇧ ⌥ ⌃)
//   sidebarLeft, sidebarRight                    (a window's sidebar toggle, as SF Symbols'
//       sidebar.left / sidebar.right: a rounded window with its sidebar column, a divider
//       and three short rows; `sidebar` is sidebarLeft. The ...Filled names fill the
//       sidebar column solid, for a toggle that marks the sidebar as shown)
//
// The chevrons, magnifier, clear and help are in the symbols' own proportions, as fractions
// of the point size, and the item is as big as the ink. The others are drawn in a square:
// the item's own if it is given a size (the smaller of its width and height), else one of
// the point size.
Item {
    id: glyph

    property string name
    // `name` under the name the containers' glyph (KitGlyph, now this) gave it.
    property alias kind: glyph.name
    // The point size and weight the kit sets the symbol in.
    property real size: 13
    property int weight: Font.Bold
    property color color: Tokens.colors.labelsPrimary
    // What shows through the cut-outs of a filled symbol (the cross in the clear button):
    // the colour of what the glyph sits on.
    property color knockout: "white"

    // How it is drawn: Tokens.glyphGeometry (GLYPH_GEOMETRY in build.py, which tokens.h
    // has too), as fractions of the point size.
    readonly property var geometry: Tokens.glyphGeometry
    // How thick a symbol's strokes are at its weight.
    readonly property real stroke: size * geometry.stroke.find(w => weight >= w[0])[1]
    // The sidebar toggle's symbol (SF Symbols' sidebar.left / sidebar.right), drawn in the
    // square with the proportions and weight of macOS's toolbar symbol, not the text's.
    readonly property bool sidebarGlyph: name === "sidebar" || name === "sidebarLeft" || name === "sidebarRight"
                                         || name === "sidebarLeftFilled" || name === "sidebarRightFilled"
    readonly property bool sidebarOnRight: name === "sidebarRight" || name === "sidebarRightFilled"
    readonly property bool sidebarFilled: name === "sidebarLeftFilled" || name === "sidebarRightFilled"
    // Symbols drawn through points in a square (0 to 1), rather than in their own box.
    readonly property bool squared: squareStrokes[name] !== undefined || squareFills[name] !== undefined
                                    || keyPaths[name] !== undefined || sidebarGlyph
    // The modifier keys of a shortcut, as WaveOS draws them in a menu: outlines through the
    // unit square, in a stroke of keyStroke of it. The system's fonts have these characters
    // only small and thin, or not at all.
    readonly property var keyPaths: ({
        // Four loops round a square.
        "command": "M 0.36 0.36 L 0.36 0.22 A 0.14 0.14 0 1 0 0.22 0.36 L 0.78 0.36"
                   + " A 0.14 0.14 0 1 0 0.64 0.22 L 0.64 0.78 A 0.14 0.14 0 1 0 0.78 0.64"
                   + " L 0.22 0.64 A 0.14 0.14 0 1 0 0.36 0.78 Z",
        // An arrow up, outlined.
        "shift": "M 0.5 0.1 L 0.93 0.53 L 0.71 0.53 L 0.71 0.88 L 0.29 0.88 L 0.29 0.53 L 0.07 0.53 Z",
        // The switch: a line that drops from the top to the bottom, and the open top.
        "option": "M 0.06 0.24 L 0.34 0.24 L 0.66 0.78 L 0.94 0.78 M 0.6 0.24 L 0.94 0.24",
        // A caret.
        "control": "M 0.2 0.58 L 0.5 0.26 L 0.8 0.58"
    })
    readonly property real keyStroke: weight >= Font.DemiBold ? 0.11 : weight >= Font.Medium ? 0.095 : 0.08
    // The box a symbol's centre line runs in: wide and low for a chevron down or up, the
    // two of chevronUpDown narrower and stacked, left and right on their side.
    readonly property size box: {
        const b = geometry.box[name] || geometry.box.help;
        return Qt.size(size * b[0], size * b[1]);
    }
    readonly property bool inked: name !== "clear" && name !== "help"
    // The square the squared symbols are drawn in.
    readonly property real square: width > 0 && height > 0 ? Math.min(width, height) : size

    implicitWidth: squared ? size : box.width + (inked ? stroke : 0)
    implicitHeight: squared ? size : box.height + (inked ? stroke : 0)

    // The sidebar toggle, as macOS 27 draws it (measured from Apple's Notes screenshots):
    // a landscape rounded window (about 1.3 wide to 1 high), a vertical divider about a
    // third of the way in, and three short rows in the sidebar column, stacked a little
    // above its middle. The stroke is a medium weight (about 0.094 of the square) whatever
    // the label's weight.
    readonly property real sidebarLine: Math.max(1.2, square * 0.094)
    readonly property var sidebarMetrics: {
        const side = glyph.square, line = glyph.sidebarLine;
        const x0 = side * 0.02 + line / 2, x1 = side * 0.98 - line / 2;
        const y0 = side * 0.13 + line / 2, y1 = side * 0.87 - line / 2;
        // The divider's centre line: 34% of the window in from its 0.02 edge.
        const divider = glyph.sidebarOnRight ? x1 - 0.34 * (x1 - x0) : x0 + 0.34 * (x1 - x0);
        return { side: side, line: line, x0: x0, x1: x1, y0: y0, y1: y1, divider: divider,
                 radius: side * 0.10 };
    }
    readonly property string sidebarPath: {
        const m = sidebarMetrics;
        const s = m.side, l = m.line, r = m.radius;
        // The window outline, its divider, and the three rows of the sidebar column.
        let path = `M ${m.x0 + r} ${m.y0} L ${m.x1 - r} ${m.y0} A ${r} ${r} 0 0 1 ${m.x1} ${m.y0 + r}`
                 + ` L ${m.x1} ${m.y1 - r} A ${r} ${r} 0 0 1 ${m.x1 - r} ${m.y1}`
                 + ` L ${m.x0 + r} ${m.y1} A ${r} ${r} 0 0 1 ${m.x0} ${m.y1 - r}`
                 + ` L ${m.x0} ${m.y0 + r} A ${r} ${r} 0 0 1 ${m.x0 + r} ${m.y0} Z`
                 + ` M ${m.divider} ${m.y0} L ${m.divider} ${m.y1}`;
        const rows = [s * 0.296, s * 0.432, s * 0.568];
        let from, to;
        if (glyph.sidebarOnRight) {
            from = m.divider + l / 2 + s * 0.035;
            to = m.x1 - l / 2 - s * 0.025;
        } else {
            from = m.x0 + l / 2 + s * 0.025;
            to = m.divider - l / 2 - s * 0.035;
        }
        for (const y of rows)
            path += ` M ${from} ${y} L ${to} ${y}`;
        return path;
    }
    // The window's sidebar column filled solid (the ...Filled variants): the left (or
    // right) column inside the outline, its outer corners rounded.
    readonly property string sidebarFillPath: {
        const m = sidebarMetrics, r = m.radius;
        if (glyph.sidebarOnRight) {
            return `M ${m.divider} ${m.y0} L ${m.x1 - r} ${m.y0} A ${r} ${r} 0 0 1 ${m.x1} ${m.y0 + r}`
                 + ` L ${m.x1} ${m.y1 - r} A ${r} ${r} 0 0 1 ${m.x1 - r} ${m.y1} L ${m.divider} ${m.y1} Z`;
        }
        return `M ${m.divider} ${m.y0} L ${m.x0 + r} ${m.y0} A ${r} ${r} 0 0 1 ${m.x0} ${m.y0 + r}`
             + ` L ${m.x0} ${m.y1 - r} A ${r} ${r} 0 0 1 ${m.x0 + r} ${m.y1} L ${m.divider} ${m.y1} Z`;
    }

    // The squared symbols: their lines, and their filled shapes and dots (as polygons).
    readonly property var squareStrokes: geometry.markLines
    readonly property var squareFills: {
        const out = {};
        for (const k in geometry.markShapes)
            out[k] = geometry.markShapes[k];
        for (const k in geometry.markDots)
            out[k] = (out[k] || []).concat(...geometry.markDots[k].map(d => glyph.dot(d[0], d[1], d[2])));
        return out;
    }
    // The squared symbols' strokes: the same rule as the chevrons', for the square's side,
    // at geometry.markStroke of it.
    readonly property real squareStroke: Math.max(1, stroke * square / Math.max(1, size) * geometry.markStroke)

    // A small round dot as a polygon, centred at x, y.
    function dot(x, y, r) {
        const points = [];
        for (let i = 0; i < 12; ++i) {
            const a = i * Math.PI / 6;
            points.push([x + r * Math.cos(a), y + r * Math.sin(a)]);
        }
        return [points];
    }

    function scaled(lists) {
        return (lists || []).map(points => points.map(p => Qt.point(p[0] * glyph.square, p[1] * glyph.square)));
    }

    // The chevrons and the magnifying glass: open strokes with round ends.
    Shape {
        visible: !glyph.squared && glyph.inked
        anchors.centerIn: parent
        width: glyph.box.width
        height: glyph.box.height
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: glyph.color
            strokeWidth: glyph.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: {
                    const w = glyph.box.width, h = glyph.box.height;
                    switch (glyph.name) {
                    case "chevronDown":
                        return `M 0 0 L ${w / 2} ${h} L ${w} 0`;
                    case "chevronUp":
                        return `M 0 ${h} L ${w / 2} 0 L ${w} ${h}`;
                    case "chevronRight":
                        return `M 0 0 L ${w} ${h / 2} L 0 ${h}`;
                    case "chevronLeft":
                        return `M ${w} 0 L 0 ${h / 2} L ${w} ${h}`;
                    case "chevronUpDown": {
                        // Two chevrons of a little over a third of the height each.
                        const c = h * glyph.geometry.upDownArm;
                        return `M 0 ${c} L ${w / 2} 0 L ${w} ${c} M 0 ${h - c} L ${w / 2} ${h} L ${w} ${h - c}`;
                    }
                    case "magnifier": {
                        // A ring of three quarters of the box and its handle to the corner.
                        const r = w * glyph.geometry.magnifierRadius, cx = r + glyph.stroke / 2, k = cx + r * 0.7071;
                        return `M ${cx + r} ${cx} A ${r} ${r} 0 1 1 ${cx - r} ${cx} A ${r} ${r} 0 1 1 ${cx + r} ${cx}`
                             + ` M ${k} ${k} L ${w - glyph.stroke / 2} ${h - glyph.stroke / 2}`;
                    }
                    }
                    return "";
                }
            }
        }
    }

    // The squared symbols.
    Shape {
        visible: glyph.squared && !glyph.sidebarGlyph
        anchors.centerIn: parent
        width: glyph.square
        height: glyph.square
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: glyph.squareStrokes[glyph.name] ? glyph.color : "transparent"
            strokeWidth: glyph.squareStroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathMultiline {
                paths: glyph.scaled(glyph.squareStrokes[glyph.name])
            }
        }

        ShapePath {
            strokeColor: "transparent"
            fillColor: glyph.squareFills[glyph.name] ? glyph.color : "transparent"

            PathMultiline {
                paths: glyph.scaled(glyph.squareFills[glyph.name])
            }
        }
    }

    // The sidebar toggle's symbol: a rounded window, an inset divider and three short
    // rows in its sidebar column (see sidebarPath above).
    Shape {
        visible: glyph.sidebarGlyph
        anchors.centerIn: parent
        width: glyph.square
        height: glyph.square
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillColor: glyph.sidebarFilled ? glyph.color : "transparent"

            PathSvg {
                path: glyph.sidebarFillPath
            }
        }

        ShapePath {
            strokeColor: glyph.color
            strokeWidth: glyph.sidebarLine
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathSvg {
                path: glyph.sidebarPath
            }
        }
    }

    // The modifier keys, drawn in the unit square and scaled to the glyph's square.
    Shape {
        visible: glyph.keyPaths[glyph.name] !== undefined
        anchors.centerIn: parent
        width: 1
        height: 1
        scale: glyph.square
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: glyph.color
            strokeWidth: glyph.keyStroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.keyPaths[glyph.name] || "" }
        }
    }

    // The info mark's ring.
    Rectangle {
        visible: glyph.name === "info"
        anchors.centerIn: parent
        width: glyph.square * glyph.geometry.infoRing
        height: width
        radius: width / 2
        color: "transparent"
        border.width: glyph.squareStroke * glyph.geometry.infoRingStroke
        border.color: glyph.color
    }

    // The clear button: a filled disc with a cross cut out of it.
    Rectangle {
        visible: glyph.name === "clear"
        anchors.centerIn: parent
        width: glyph.box.width
        height: width
        radius: width / 2
        color: glyph.color

        Shape {
            anchors.centerIn: parent
            width: parent.width * glyph.geometry.clearCross
            height: width
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: glyph.knockout
                strokeWidth: glyph.size * glyph.geometry.clearStroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathSvg {
                    path: {
                        const s = glyph.box.width * glyph.geometry.clearCross;
                        return `M 0 0 L ${s} ${s} M ${s} 0 L 0 ${s}`;
                    }
                }
            }
        }
    }

    // The help button's question mark: the character, in the system's font.
    Text {
        visible: glyph.name === "help"
        anchors.centerIn: parent
        text: "?"
        color: glyph.color
        font.pixelSize: glyph.size
        font.weight: glyph.weight
    }
}
