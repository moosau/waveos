import QtQuick
import QtQuick.Shapes

// WaveOS's mark, "Wave": a ring, and inside it the water rising to a wave. The same shape as
// shared/brand/waveosmark.py draws for the start-up screen, the splash and the installer;
// the figures are its own (as shares of the mark's side and of the ring's inside).
//
// One shape, as there: the disc of the ring's outside with the air, the part of the inside
// above the wave, cut out of it. A ring and the water drawn apart met along the bottom of
// the inside, and each edge's soft half-pixel left a faint line between them.
Shape {
    id: mark

    property color color: "white"
    // How thick the ring's line is, as a share of the side; a little more when the mark is
    // small, so that it holds at the size of the menu bar.
    property real line: 0.12
    readonly property real waterLevel: 0.15
    readonly property real waveHeight: 0.2
    readonly property int steps: 48

    implicitWidth: 16
    implicitHeight: 16
    preferredRendererType: Shape.CurveRenderer

    readonly property real side: Math.min(width, height)
    readonly property real thickness: side * line
    readonly property real inside: side / 2 - thickness

    // The outline of the air: along the wave left to right, then back over the top of the
    // inside of the ring.
    readonly property var air: {
        const c = side / 2;
        const level = c + waterLevel * inside;
        const height = waveHeight * inside;
        const half = Math.sqrt(Math.max(0, inside * inside - (level - c) * (level - c)));
        const left = c - half;
        const right = c + half;
        const points = [];
        for (let i = 0; i <= steps; ++i) {
            points.push(Qt.point(left + (right - left) * i / steps, level - height * Math.sin(2 * Math.PI * i / steps)));
        }
        const start = Math.atan2(level - c, right - c);
        const end = Math.atan2(level - c, left - c) - 2 * Math.PI;
        for (let i = 1; i < 2 * steps; ++i) {
            const angle = start + (end - start) * i / (2 * steps);
            points.push(Qt.point(c + inside * Math.cos(angle), c + inside * Math.sin(angle)));
        }
        points.push(points[0]);
        return points;
    }

    ShapePath {
        strokeColor: "transparent"
        strokeWidth: 0
        fillColor: mark.color
        fillRule: ShapePath.OddEvenFill
        startX: mark.side
        startY: mark.side / 2
        PathAngleArc {
            centerX: mark.side / 2
            centerY: mark.side / 2
            radiusX: mark.side / 2
            radiusY: radiusX
            startAngle: 0
            sweepAngle: 360
            moveToStart: false
        }
        PathPolyline { path: mark.air }
    }
}
