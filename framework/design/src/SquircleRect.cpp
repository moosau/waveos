#include "SquircleRect.h"
#include "Squircle.h"

#include <QList>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGVertexColorMaterial>

#include <algorithm>
#include <cmath>

namespace
{
// One outline: the shape grown by `offset` (shrunk where it is negative), its corners as much,
// then every point of it moved `shift` straight out (in where negative), and its colour
// there. Between two outlines the colour runs from one to the other. The edges fade across
// outlines shifted half a pixel either side of an edge: shifted, not grown, so that the fade
// is centred on the edge all along it.
struct Contour {
    qreal offset;
    qreal shift;
    QColor colour;
    // The fill, which may run to another colour at the bottom.
    bool fill = false;
    // Shrunk, the corners keep their radius (as far as the room left allows) rather than
    // shrinking with it: a shadow's fade inside its edge then stays round at the corners
    // instead of turning square, which would show as a crease along each diagonal.
    bool round = false;
};

QColor over(const QColor &top, const QColor &bottom)
{
    const qreal a = top.alphaF() + bottom.alphaF() * (1 - top.alphaF());
    if (a <= 0) {
        return Qt::transparent;
    }
    const auto mix = [&](qreal t, qreal b) {
        return (t * top.alphaF() + b * bottom.alphaF() * (1 - top.alphaF())) / a;
    };
    return QColor::fromRgbF(mix(top.redF(), bottom.redF()), mix(top.greenF(), bottom.greenF()), mix(top.blueF(), bottom.blueF()), a);
}

QColor mixed(const QColor &from, const QColor &to, qreal t)
{
    return QColor::fromRgbF(from.redF() + (to.redF() - from.redF()) * t, from.greenF() + (to.greenF() - from.greenF()) * t,
                            from.blueF() + (to.blueF() - from.blueF()) * t, from.alphaF() + (to.alphaF() - from.alphaF()) * t);
}

QColor faded(QColor colour, qreal share)
{
    colour.setAlphaF(std::clamp(colour.alphaF() * share, 0.0, 1.0));
    return colour;
}

void setVertex(QSGGeometry::ColoredPoint2D &v, QPointF at, const QColor &c)
{
    // Premultiplied, as the material wants it.
    const qreal a = c.alphaF();
    v.set(float(at.x()), float(at.y()), uchar(qRound(c.redF() * a * 255)), uchar(qRound(c.greenF() * a * 255)),
          uchar(qRound(c.blueF() * a * 255)), uchar(qRound(a * 255)));
}

// The triangles: the innermost outline filled in its colour, then a band from each outline to
// the next. Every outline has the same number of points, so a band joins them point to point.
void build(QSGGeometryNode *node, const QRectF &rect, qreal radius, const QList<Contour> &contours, const QColor &bottom, qreal ratio)
{
    // A fill of two colours, top to bottom, is the same at every point of a row, so giving
    // each point its row's colour draws it exactly.
    const auto colourAt = [&](const Contour &c, QPointF at) {
        if (!c.fill || !bottom.isValid()) {
            return c.colour;
        }
        return mixed(c.colour, bottom, std::clamp((at.y() - rect.top()) / rect.height(), 0.0, 1.0));
    };
    const qreal widest = radius + std::max<qreal>(0, contours.last().offset + contours.last().shift);
    const int steps = Squircle::steps(widest, ratio);
    const int n = 4 * (3 * steps + 1);
    const int rings = contours.size();
    const int vertices = rings * n + 1;
    const int indices = 3 * n + 6 * n * (rings - 1);

    QSGGeometry *g = node->geometry();
    if (!g || g->vertexCount() != vertices || g->indexCount() != indices) {
        g = new QSGGeometry(QSGGeometry::defaultAttributes_ColoredPoint2D(), vertices, indices, QSGGeometry::UnsignedIntType);
        g->setDrawingMode(QSGGeometry::DrawTriangles);
        node->setGeometry(g);
        node->setFlag(QSGNode::OwnsGeometry);
    }
    QSGGeometry::ColoredPoint2D *v = g->vertexDataAsColoredPoint2D();
    quint32 *index = g->indexDataAsUInt();

    QList<QPointF> points;
    QList<QPointF> normals;
    points.reserve(n);
    normals.reserve(n);
    for (int ring = 0; ring < rings; ++ring) {
        const Contour &c = contours[ring];
        points.clear();
        normals.clear();
        const qreal r = c.round && c.offset < 0 ? radius : std::max<qreal>(0, radius + c.offset);
        Squircle::outline(points, Squircle::grown(rect, c.offset), r, steps, &normals);
        for (int i = 0; i < n; ++i) {
            const QPointF at = points[i] + normals[i] * c.shift;
            setVertex(v[ring * n + i], at, colourAt(c, at));
        }
    }
    setVertex(v[rings * n], rect.center(), colourAt(contours.first(), rect.center()));

    // The shape is convex: the innermost outline is filled as a fan round the middle.
    const quint32 centre = rings * n;
    for (int i = 0; i < n; ++i) {
        *index++ = centre;
        *index++ = i;
        *index++ = (i + 1) % n;
    }
    for (int ring = 0; ring + 1 < rings; ++ring) {
        const quint32 in = ring * n;
        const quint32 out = (ring + 1) * n;
        for (int i = 0; i < n; ++i) {
            const quint32 j = (i + 1) % n;
            *index++ = in + i;
            *index++ = out + i;
            *index++ = out + j;
            *index++ = in + i;
            *index++ = out + j;
            *index++ = in + j;
        }
    }
    node->markDirty(QSGNode::DirtyGeometry);
}
}

DesignSquircleRect::DesignSquircleRect(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
    connect(this, &DesignSquircleRect::changed, this, &QQuickItem::update);
    connect(&m_border, &DesignSquircleBorder::changed, this, &QQuickItem::update);
}

void DesignSquircleRect::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size()) {
        update();
    }
}

QSGNode *DesignSquircleRect::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    const QRectF rect = boundingRect();
    const qreal borderWidth = std::max<qreal>(0, m_border.width());
    const QColor borderColour = borderWidth > 0 ? m_border.color() : QColor(Qt::transparent);
    if (rect.width() <= 0 || rect.height() <= 0
        || (m_color.alpha() == 0 && borderColour.alpha() == 0 && !(m_bottomColor.isValid() && m_bottomColor.alpha() > 0))) {
        delete old;
        return nullptr;
    }

    auto *node = static_cast<QSGGeometryNode *>(old);
    if (!node) {
        node = new QSGGeometryNode;
        node->setMaterial(new QSGVertexColorMaterial);
        node->setFlag(QSGNode::OwnsMaterial);
    }

    const qreal ratio = window() ? window()->effectiveDevicePixelRatio() : 1.0;
    // Half a pixel either side of the edge, over which it fades.
    const qreal e = 0.5 / ratio;
    const qreal radius = std::clamp<qreal>(m_radius, 0, std::min(rect.width(), rect.height()) / 2);
    const QColor none = Qt::transparent;
    QList<Contour> contours;
    if (m_blur > 0) {
        // RectangularShadow's falloff, which this stands in for: measured (Qt 6.10, blur 4 to
        // 40, at 1x), a Gaussian across the edge of sigma 0.4 blur + 0.2, centred 0.03 blur +
        // 0.7 inside it, to within 3.7 % of full everywhere. Out to three sigmas either side.
        const qreal sigma = 0.4 * m_blur + 0.2;
        const qreal centre = -0.03 * m_blur - 0.7;
        const int count = std::clamp(int(std::ceil(6 * sigma / std::max(e * 2, sigma / 3))), 4, 24);
        for (int i = 0; i <= count; ++i) {
            const qreal offset = centre - 3 * sigma + 6 * sigma * i / count;
            const qreal share = 0.5 * std::erfc((offset - centre) / (sigma * std::sqrt(2.0)));
            contours.append({offset, 0, faded(m_color, share), false, true});
        }
    } else if (borderWidth <= 0) {
        contours = {{0, -e, m_color, true}, {0, e, none}};
    } else if (borderWidth >= 2 * e) {
        contours = {{-borderWidth, -e, m_color, true}, {-borderWidth, e, borderColour}, {0, -e, borderColour}, {0, e, none}};
    } else {
        // Thinner than a pixel: one pixel of it, as faint as it is thin.
        contours = {{-borderWidth, -e, m_color, true}, {0, -e, over(faded(borderColour, borderWidth / (2 * e)), m_color)}, {0, e, none}};
    }
    build(node, rect, radius, contours, m_blur > 0 ? QColor() : m_bottomColor, ratio);
    return node;
}
