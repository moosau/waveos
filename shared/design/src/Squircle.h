#pragma once

#include <QList>
#include <QPainterPath>
#include <QPointF>
#include <QRectF>

#include <algorithm>
#include <cmath>

// The shape of every rounded rectangle WaveOS draws: its continuous corner, in place of a
// quarter circle. The curve leaves the straight side well before a circular corner would and
// bends into it gradually, with no jump in curvature where it meets the side.
//
// Measured (rounded glass with a cornerRadius of 16 points, over black and white, at 2x;
// menus and Control Center tiles to check): the edge is the corner Figma draws with
// "corner smoothing", made of a curve, a circular arc of the radius asked for, and a curve
// again (as Figma's own construction, "Desperately seeking squircles", and the
// figma-squircle library have it), with a smoothing of 0.73. It fits each pixel row of the
// measured edge to within 0.06 pixels on average (0.25 at worst), where a circle of the same
// radius is 1 pixel off on average and 6 at worst. The same captures' corners of plain
// layers, which are circular, fit a circle to 0.03 pixels, so the method itself is that good.
//
// A radius means what it always has: the arc in the middle of the corner has that radius,
// and the corner reaches (1 + smoothing) times as far along each side. Where the sides are
// too short for that, the smoothing gives way first (as Figma's does): a capsule's ends are
// half circles.
//
// One copy of this is used by everything drawn with the CPU or with triangles: the design
// system's glass (its face, rim, hairline and shadow, and the region it asks KWin to blur),
// its SquircleRect, and the glass effect in windows/glass, which finds the radius again from
// that region. The effect's shader has the same shape as a distance (squircleDistance in
// windows/glass/shaders/glass_core.frag).
namespace Squircle
{

// How much of each corner is the gradual curve rather than the arc: Figma's corner smoothing,
// as a share. Measured (0.733 over black, four captures within 0.005 of it).
inline constexpr double kSmoothing = 0.73;

// One corner, worked out for a radius and the room there is. The lengths are those of
// figma-squircle (MIT): along the side from where the corner starts, `a` and `b` to the curve's
// first two control points, then `c` along and `d` in to where the arc starts.
struct Corner {
    double radius = 0;
    double smoothing = 0;
    // How far along each side the corner reaches.
    double extent = 0;
    double a = 0;
    double b = 0;
    double c = 0;
    double d = 0;
    // The angle the arc turns through, in radians.
    double arc = 0;
};

inline Corner corner(double radius, double width, double height)
{
    const double room = std::max(0.0, std::min(width, height) / 2);
    Corner k;
    k.radius = std::clamp(radius, 0.0, room);
    if (k.radius <= 0) {
        return k;
    }
    constexpr double quarter = M_PI / 2;
    k.smoothing = std::clamp(room / k.radius - 1, 0.0, kSmoothing);
    k.extent = (1 + k.smoothing) * k.radius;
    k.arc = quarter * (1 - k.smoothing);
    const double chord = std::sin(k.arc / 2) * k.radius * std::sqrt(2.0);
    const double alpha = (quarter - k.arc) / 2;
    const double beta = quarter / 2 * k.smoothing;
    k.c = k.radius * std::tan(alpha / 2) * std::cos(beta);
    k.d = k.c * std::tan(beta);
    k.b = (k.extent - chord - k.c - k.d) / 3;
    k.a = 2 * k.b;
    return k;
}

// The top left corner's edge, in from the left side by u and down from the top by v, from
// the left side round to the top: the first curve (t from 0 to 1), the arc, then the second
// curve, which is the first mirrored across the diagonal.
inline QPointF firstCurve(const Corner &k, double t)
{
    const double s = 1 - t;
    const double e = k.extent;
    // Control points (0, e), (0, e - a), (0, e - a - b), (d, e - a - b - c).
    const double v = s * s * s * e + 3 * s * s * t * (e - k.a) + 3 * s * t * t * (e - k.a - k.b) + t * t * t * (e - k.a - k.b - k.c);
    return QPointF(t * t * t * k.d, v);
}

inline QPointF arcPoint(const Corner &k, double t)
{
    // Round the centre (r, r), through the diagonal at its middle.
    const double angle = 1.25 * M_PI + (t - 0.5) * k.arc;
    return QPointF(k.radius + k.radius * std::cos(angle), k.radius + k.radius * std::sin(angle));
}

// How far in from the left side the edge is at depth v below the top (0 below the corner).
inline double inset(const Corner &k, double v)
{
    if (k.radius <= 0 || v >= k.extent) {
        return 0;
    }
    // The edge is the same across the diagonal; v on the far side of it is u on this one.
    const QPointF arcStart = firstCurve(k, 1);
    if (v >= arcStart.y()) {
        // On the first curve, where v falls as t grows.
        double lo = 0;
        double hi = 1;
        for (int i = 0; i < 40; ++i) {
            const double mid = (lo + hi) / 2;
            (firstCurve(k, mid).y() > v ? lo : hi) = mid;
        }
        return firstCurve(k, (lo + hi) / 2).x();
    }
    if (v >= arcStart.x()) {
        // On the arc.
        const double up = k.radius - v;
        return k.radius - std::sqrt(std::max(0.0, k.radius * k.radius - up * up));
    }
    // On the second curve: the first one's point whose u is v, mirrored.
    double lo = 0;
    double hi = 1;
    for (int i = 0; i < 40; ++i) {
        const double mid = (lo + hi) / 2;
        (firstCurve(k, mid).x() < v ? lo : hi) = mid;
    }
    return firstCurve(k, (lo + hi) / 2).y();
}

// The four corners in order round the rectangle, clockwise from the top left: where each
// starts, and the directions its own u (in from the side it comes from) and v (in from the
// side it goes to) run.
struct Frame {
    QPointF origin;
    QPointF u;
    QPointF v;
};

inline void frames(const QRectF &r, Frame out[4])
{
    out[0] = {r.topLeft(), {1, 0}, {0, 1}};
    // The top right: comes along the top, goes down the right side.
    out[1] = {r.topRight(), {0, 1}, {-1, 0}};
    out[2] = {r.bottomRight(), {-1, 0}, {0, -1}};
    out[3] = {r.bottomLeft(), {0, -1}, {1, 0}};
}

inline QPointF place(const Frame &f, QPointF p)
{
    return f.origin + f.u * p.x() + f.v * p.y();
}

// The shape as a path, its curves as curves.
inline QPainterPath path(const QRectF &rect, double radius)
{
    QPainterPath path;
    const Corner k = corner(radius, rect.width(), rect.height());
    if (k.radius <= 0) {
        path.addRect(rect);
        return path;
    }
    Frame f[4];
    frames(rect, f);
    const double e = k.extent;
    // A circular arc of up to a quarter turn as one cubic: its handles are this long.
    const double handle = 4.0 / 3.0 * std::tan(k.arc / 4) * k.radius;
    for (int i = 0; i < 4; ++i) {
        const QPointF start = place(f[i], {0, e});
        if (i == 0) {
            path.moveTo(start);
        } else {
            path.lineTo(start);
        }
        const QPointF arcFrom(k.d, e - k.a - k.b - k.c);
        path.cubicTo(place(f[i], {0, e - k.a}), place(f[i], {0, e - k.a - k.b}), place(f[i], arcFrom));
        if (k.arc > 1e-6) {
            const double a0 = 1.25 * M_PI - k.arc / 2;
            const double a1 = 1.25 * M_PI + k.arc / 2;
            const QPointF from = arcFrom;
            const QPointF to(e - k.a - k.b - k.c, k.d);
            const QPointF h0(-std::sin(a0), std::cos(a0));
            const QPointF h1(-std::sin(a1), std::cos(a1));
            path.cubicTo(place(f[i], from + h0 * handle), place(f[i], to - h1 * handle), place(f[i], to));
        }
        path.cubicTo(place(f[i], {e - k.a - k.b, 0}), place(f[i], {e - k.a, 0}), place(f[i], {e, 0}));
    }
    path.closeSubpath();
    return path;
}

// How many points outline() puts on each of a corner's three parts, for a corner of this
// radius drawn this many pixels to the unit: enough that no chord is a twentieth of a pixel
// from the curve.
inline int steps(double radius, double pixelRatio)
{
    const double pixels = radius * pixelRatio;
    return std::clamp(int(std::ceil(std::sqrt(std::max(pixels, 0.0)) * 0.9)), 2, 24);
}

// The way out of the shape at a point of the top left corner's first curve, in the corner's
// own terms (toward smaller u and v).
inline QPointF firstCurveNormal(const Corner &k, double t)
{
    const double s = 1 - t;
    const QPointF along(3 * t * t * k.d, -3 * s * s * k.a - 6 * s * t * k.b - 3 * t * t * k.c);
    const double length = std::hypot(along.x(), along.y());
    if (length < 1e-9) {
        // A corner with no curve (no smoothing) is all arc, which starts facing the side.
        return QPointF(-1, 0);
    }
    return QPointF(along.y(), -along.x()) / length;
}

// The edge as points, clockwise from where the top left corner leaves the left side: each
// corner `3 * steps + 1` points (the same number whatever the radius, so that outlines of
// one shape grown or shrunk can be joined point to point), and the straight sides between.
// With `normals`, the way out of the shape at each point too, of unit length; at a square
// corner it is the diagonal, as long as moving both sides out by one moves the corner.
inline void outline(QList<QPointF> &points, const QRectF &rect, double radius, int steps, QList<QPointF> *normals = nullptr)
{
    const Corner k = corner(radius, rect.width(), rect.height());
    const bool square = k.radius <= 0;
    Frame f[4];
    frames(rect, f);
    const auto add = [&](const Frame &frame, QPointF p, QPointF n) {
        points.append(place(frame, p));
        if (normals) {
            normals->append(frame.u * n.x() + frame.v * n.y());
        }
    };
    for (int i = 0; i < 4; ++i) {
        for (int j = 0; j < steps; ++j) {
            const double t = double(j) / steps;
            add(f[i], firstCurve(k, t), square ? QPointF(-1, -1) : firstCurveNormal(k, t));
        }
        for (int j = 0; j < steps; ++j) {
            const double angle = 1.25 * M_PI + (double(j) / steps - 0.5) * k.arc;
            add(f[i], arcPoint(k, double(j) / steps), square ? QPointF(-1, -1) : QPointF(std::cos(angle), std::sin(angle)));
        }
        for (int j = 0; j <= steps; ++j) {
            const double t = 1.0 - double(j) / steps;
            const QPointF p = firstCurve(k, t);
            const QPointF n = square ? QPointF(-1, -1) : firstCurveNormal(k, t);
            add(f[i], QPointF(p.y(), p.x()), QPointF(n.y(), n.x()));
        }
    }
}

// The shape grown by `by` on every side (shrunk where it is negative), its corners' radius
// growing as much: as the kit spreads a shape for a ring round it or a shadow. Growing and
// then shrinking by the same amount gives the shape back exactly.
inline QRectF grown(const QRectF &rect, double by)
{
    const double most = -std::min(rect.width(), rect.height()) / 2;
    by = std::max(by, most);
    return rect.adjusted(-by, -by, by, by);
}

} // namespace Squircle
