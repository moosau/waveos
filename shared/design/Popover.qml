import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import WaveOS.Design

// A popover: the kit's Popover, a rounded panel with an arrow on one side pointing at
// what it came from, in any of the kit's twelve arrow directions. Its corners, the
// arrow's width, depth and place at a side's ends, its fill and its shadow are the kit's,
// read from the outline it draws for each direction (Tokens.popoverLooks).
//
// Give it a `target` and it places itself against it, the arrow's tip on the middle of
// the target's nearest edge: below it for the North directions (the arrow on top), left of
// it for East, above it for South, right of it for West. The content brings its own
// margins; the kit's popover has none.
//
//     Popover {
//         target: button
//         arrowDirection: Popover.NorthCenter
//         Column { padding: 16; ... }
//     }
T.Popup {
    id: control

    // The kit's directions: the side the arrow is on (North is the top), then where
    // along it.
    enum ArrowDirection {
        NorthLeft,
        NorthCenter,
        NorthRight,
        EastTop,
        EastMiddle,
        EastBottom,
        SouthRight,
        SouthCenter,
        SouthLeft,
        WestTop,
        WestMiddle,
        WestBottom
    }

    property int arrowDirection: Popover.NorthCenter
    // What the arrow points at. Unset, the popover is placed by its x and y.
    property Item target: null
    property bool dark: Tokens.dark

    readonly property Palette colors: dark ? Tokens.darkColors : Tokens.lightColors
    readonly property var look: Tokens.popoverLooks
    // The side the arrow is on: 0 top, 1 right, 2 bottom, 3 left; and where along it: 0 at
    // the side's start (left or top), 1 in the middle, 2 at its end.
    readonly property int side: Math.floor(arrowDirection / 3)
    readonly property int along: {
        const i = arrowDirection % 3;
        // The kit lists South's right to left.
        return side === 2 ? 2 - i : i;
    }
    // The panel without its arrow, in the popup's own coordinates.
    readonly property rect body: Qt.rect(side === 3 ? look.arrowDepth : 0, side === 0 ? look.arrowDepth : 0,
                                         width - (side % 2 === 1 ? look.arrowDepth : 0),
                                         height - (side % 2 === 0 ? look.arrowDepth : 0))
    // Where the arrow's tip is along its side, from the side's start.
    readonly property real tipAlong: {
        const length = side % 2 === 0 ? body.width : body.height;
        return along === 0 ? look.arrowInset : along === 2 ? length - look.arrowInset : length / 2;
    }

    // Places the popover against its target.
    function place() {
        if (!target || !parent) {
            return;
        }
        const edges = [Qt.point(target.width / 2, target.height), Qt.point(0, target.height / 2),
                       Qt.point(target.width / 2, 0), Qt.point(target.width, target.height / 2)];
        const p = parent.mapFromItem(target, edges[side].x, edges[side].y);
        if (side === 0) {
            x = p.x - body.x - tipAlong;
            y = p.y;
        } else if (side === 1) {
            x = p.x - width;
            y = p.y - body.y - tipAlong;
        } else if (side === 2) {
            x = p.x - body.x - tipAlong;
            y = p.y - height;
        } else {
            x = p.x;
            y = p.y - body.y - tipAlong;
        }
    }

    // The outline: the panel's rounded rectangle with the arrow standing out of one side,
    // its tip rounded, as an SVG path.
    function outline() {
        const r = Math.min(look.radius, body.width / 2, body.height / 2);
        const d = look.arrowDepth;
        const w = look.arrowWidth;
        const L = body.x, T0 = body.y, R = body.x + body.width, B = body.y + body.height;
        // The arrow along an edge from a to b (unit direction u, outward normal n), its
        // tip at `t` from a.
        function arrow(ax, ay, ux, uy, nx, ny, t) {
            const p = (s, out) => `${ax + ux * s + nx * out} ${ay + uy * s + ny * out}`;
            return ` L ${p(t - w / 2, 0)}`
                 + ` C ${p(t - w / 4, 0)} ${p(t - w / 8, d)} ${p(t, d)}`
                 + ` C ${p(t + w / 8, d)} ${p(t + w / 4, 0)} ${p(t + w / 2, 0)}`;
        }
        let path = `M ${L + r} ${T0}`;
        if (side === 0) path += arrow(L, T0, 1, 0, 0, -1, tipAlong);
        path += ` L ${R - r} ${T0} A ${r} ${r} 0 0 1 ${R} ${T0 + r}`;
        if (side === 1) path += arrow(R, T0, 0, 1, 1, 0, tipAlong);
        path += ` L ${R} ${B - r} A ${r} ${r} 0 0 1 ${R - r} ${B}`;
        if (side === 2) path += arrow(R, B, -1, 0, 0, 1, body.width - tipAlong);
        path += ` L ${L + r} ${B} A ${r} ${r} 0 0 1 ${L} ${B - r}`;
        if (side === 3) path += arrow(L, B, 0, -1, -1, 0, body.height - tipAlong);
        path += ` L ${L} ${T0 + r} A ${r} ${r} 0 0 1 ${L + r} ${T0} Z`;
        return path;
    }

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)
    padding: 0
    topPadding: side === 0 ? look.arrowDepth : 0
    rightPadding: side === 1 ? look.arrowDepth : 0
    bottomPadding: side === 2 ? look.arrowDepth : 0
    leftPadding: side === 3 ? look.arrowDepth : 0

    onAboutToShow: place()
    onWidthChanged: if (opened) place()
    onHeightChanged: if (opened) place()

    // WaveOS motion: a short, decelerating fade and a barely-there settle (no overshoot).
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.control; easing.type: Motion.outCubic }
            NumberAnimation { property: "scale"; from: 0.98; to: 1; duration: Motion.control; easing.type: Motion.outCubic }
        }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Motion.instant; easing.type: Motion.outCubic }
    }

    background: Item {
        implicitWidth: 2 * control.look.radius + control.look.arrowWidth
        implicitHeight: 2 * control.look.radius + control.look.arrowDepth

        // The panel's shadow, and the window manager's blur behind it (the panel only:
        // the arrow is too small to be worth a region of its own).
        GlassShadow {
            readonly property var wide: control.look.shadow[0]
            readonly property var tight: control.look.shadow[1]
            readonly property real reach: Math.ceil(1.5 * wide.blur + Math.abs(wide.y)) + 1

            x: control.body.x - reach
            y: control.body.y - reach
            width: control.body.width + 2 * reach
            height: control.body.height + 2 * reach
            leftMargin: reach
            rightMargin: reach
            topMargin: reach
            bottomMargin: reach
            radius: control.look.radius
            color: wide.color
            offset: wide.y
            blur: wide.blur
            contactColor: tight.color
            contactOffset: tight.y
            contactBlur: tight.blur
        }
        GlassBackdrop {
            x: control.body.x
            y: control.body.y
            width: control.body.width
            height: control.body.height
            radius: control.look.radius
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: control.colors.borderHairline
                strokeWidth: 1
                fillColor: control.colors[control.look.fill[0]]

                PathSvg {
                    path: control.outline()
                }
            }
        }
    }
}
