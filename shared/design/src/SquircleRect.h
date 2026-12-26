#pragma once

#include <QColor>
#include <QObject>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

// The border of a SquircleRect, as Rectangle's: drawn inside the edge, this wide.
class DesignSquircleBorder : public QObject
{
    Q_OBJECT
    QML_ANONYMOUS
    Q_PROPERTY(qreal width MEMBER m_width NOTIFY changed)
    Q_PROPERTY(QColor color MEMBER m_color NOTIFY changed)

public:
    using QObject::QObject;
    qreal width() const { return m_width; }
    QColor color() const { return m_color; }

Q_SIGNALS:
    void changed();

private:
    qreal m_width = 0;
    QColor m_color = Qt::black;
};

// A Rectangle with WaveOS's continuous corners (Squircle.h) in place of circular ones: the
// same `color`, `radius` and `border`, the radius meaning what it does for Rectangle, so that
// one can stand in for the other. A ring round a shape is one as large as the shape and its
// ring, its radius larger by the ring's width and its border the ring: the inside of the ring
// is then the shape's own edge exactly.
//
// With `bottomColor` set, the fill runs from `color` at the top to it at the bottom, as a
// Rectangle's vertical gradient of two stops.
//
// With `blur`, it is a shadow instead, blurred as RectangularShadow blurs one with the same
// figure (it stands in for it in KitShadow): the edge fades out over about that far either
// side of it.
//
// Drawn as triangles, their edges faded across a pixel, and made again only when the size,
// the radius or a colour changes.
class DesignSquircleRect : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(SquircleRect)
    Q_PROPERTY(QColor color MEMBER m_color NOTIFY changed)
    Q_PROPERTY(QColor bottomColor MEMBER m_bottomColor NOTIFY changed)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    Q_PROPERTY(DesignSquircleBorder *border READ border CONSTANT)
    Q_PROPERTY(qreal blur MEMBER m_blur NOTIFY changed)

public:
    explicit DesignSquircleRect(QQuickItem *parent = nullptr);
    DesignSquircleBorder *border() { return &m_border; }

Q_SIGNALS:
    void changed();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;

private:
    QColor m_color = Qt::white;
    QColor m_bottomColor;
    qreal m_radius = 0;
    qreal m_blur = 0;
    DesignSquircleBorder m_border;
};
