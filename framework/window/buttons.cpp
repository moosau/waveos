#include "buttons.h"

#include <QLineF>
#include <QPaintDevice>
#include <QList>
#include <QPainter>
#include <QPainterPath>
#include <QPainterPathStroker>
#include <QPolygonF>

#include <cmath>
#include <initializer_list>

namespace WaveOS
{
namespace
{
const Look::Button &lookOf(WindowButton button)
{
    switch (button) {
    case WindowButton::Close:
        return Look::closeButton;
    case WindowButton::Minimize:
        return Look::minimizeButton;
    default:
        return Look::zoomButton;
    }
}

// Lines of the signs' width with round ends, as one shape: the ink is see-through, and
// two lines drawn one after the other would be darker where they cross.
QPainterPath lines(std::initializer_list<QLineF> all)
{
    QPainterPath path;
    for (const QLineF &line : all) {
        path.moveTo(line.p1());
        path.lineTo(line.p2());
    }
    QPainterPathStroker stroker;
    stroker.setWidth(Look::glyphLineWidth);
    stroker.setCapStyle(Qt::RoundCap);
    QPainterPath shape = stroker.createStroke(path);
    shape.setFillRule(Qt::WindingFill);
    return shape;
}

// What the button does, shown while the pointer is over the buttons as WaveOS does: a
// cross, a dash, and a square cut in two from corner to corner.
void paintGlyph(QPainter *painter, const QRectF &area, WindowButton button)
{
    const QPointF centre = area.center();
    // The measures are for a button of the usual size.
    const qreal unit = area.width() / Look::buttonSize;
    QPainterPath sign;

    switch (button) {
    case WindowButton::Close: {
        const qreal reach = Look::crossReach;
        sign = lines({QLineF(-reach, -reach, reach, reach), QLineF(-reach, reach, reach, -reach)});
        break;
    }
    case WindowButton::Minimize:
        sign = lines({QLineF(-Look::dashReach, 0, Look::dashReach, 0)});
        break;
    default: {
        // The two halves: one in the top left corner of the square, one in the bottom
        // right, with the cut running between them.
        const qreal reach = Look::zoomSquareReach;
        const qreal side = 2 * reach - Look::zoomCutWidth / std::sqrt(2.0);
        sign.addPolygon(QPolygonF(QList<QPointF>{QPointF(-reach, -reach), QPointF(-reach + side, -reach), QPointF(-reach, -reach + side)}));
        sign.closeSubpath();
        sign.addPolygon(QPolygonF(QList<QPointF>{QPointF(reach, reach), QPointF(reach - side, reach), QPointF(reach, reach - side)}));
        sign.closeSubpath();
    }
    }

    painter->save();
    painter->translate(centre);
    painter->scale(unit, unit);
    painter->fillPath(sign, Look::buttonGlyph);
    painter->restore();
}
}

void paintWindowButton(QPainter *painter, const QRectF &area, WindowButton button, const WindowButtonState &state, const Look::Scheme &scheme)
{
    QColor fill = scheme.idleButton.fill;
    QColor ring = scheme.idleButton.ring;
    if (state.lit) {
        fill = lookOf(button).fill;
        ring = lookOf(button).ring;
        if (state.pressed) {
            fill = fill.darker(Look::pressedButtonDarkness);
            ring = ring.darker(Look::pressedButtonDarkness);
        }
    }

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    painter->setBrush(fill);
    painter->drawEllipse(area);
    // The ring lies on the edge of the fill, inside it. It is never thinner than a pixel
    // of the screen: on a screen of one pixel to the point WaveOS draws it a whole pixel
    // wide.
    const qreal pixel = 1.0 / qMax(1.0, painter->device()->devicePixelRatioF());
    const qreal ringWidth = qMax(Look::buttonBorderWidth, pixel);
    painter->setPen(QPen(ring, ringWidth));
    painter->setBrush(Qt::NoBrush);
    const qreal inset = ringWidth / 2;
    painter->drawEllipse(area.adjusted(inset, inset, -inset, -inset));
    if (state.lit && state.hovered) {
        paintGlyph(painter, area, button);
    }
    painter->restore();
}
}
