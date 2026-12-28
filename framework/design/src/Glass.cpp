#include "Glass.h"
#include "Squircle.h"

#include <KWindowEffects>

#include <QList>
#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QtMath>

#include <algorithm>
#include <cmath>
#include <functional>
#include <utility>
#include <vector>

// One for every window that has glass in it, and the window's own, so it goes when the
// window does. It adds up the shapes of the glass shown in the window and tells the
// window manager when the sum changes. It looks before every frame the window draws,
// which is the only time an item can have moved.
class DesignGlassHost : public QObject
{
    Q_OBJECT

public:
    explicit DesignGlassHost(QQuickWindow *window)
        : QObject(window)
        , m_window(window)
    {
        connect(window, &QQuickWindow::afterAnimating, this, &DesignGlassHost::refresh);
        connect(window, &QWindow::visibleChanged, this, &DesignGlassHost::refresh);
        // And once more after each frame is shown: the last step of an animation is not
        // always followed by afterAnimating, and a panel that grew into place (the shell's
        // alerts, from 1.09 of their size) kept the blur of a step before, a few pixels
        // larger, which showed as square patches past its bottom corners. Queued, as the
        // frame may be shown from the render thread.
        connect(window, &QQuickWindow::frameSwapped, this, &DesignGlassHost::refresh, Qt::QueuedConnection);
    }

    static DesignGlassHost *of(QQuickWindow *window)
    {
        if (DesignGlassHost *host = window->findChild<DesignGlassHost *>(QString(), Qt::FindDirectChildrenOnly)) {
            return host;
        }
        return new DesignGlassHost(window);
    }

    void add(DesignGlassBackdrop *item)
    {
        m_items.append(item);
        refresh();
    }

    void remove(DesignGlassBackdrop *item)
    {
        m_items.removeAll(item);
        // A window that is not shown has nothing asked for it, and may be on its way out.
        if (m_window->isVisible()) {
            refresh();
        }
    }

    void refresh()
    {
        const bool available = KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
        QRegion blur;
        QRegion mask;
        bool masked = false;
        qreal contrast = 1;
        qreal intensity = 1;
        qreal saturation = 1;
        bool first = true;
        for (DesignGlassBackdrop *item : std::as_const(m_items)) {
            item->setAvailable(available);
            if (!m_window->isVisible() || !item->shown()) {
                continue;
            }
            blur += item->shape();
            if (item->masksInput()) {
                masked = true;
                mask += item->box();
            }
            // The first glass shown that asks for figures of its own sets them for the
            // window: a window's sidebar asks, its toolbar's buttons (which lie on the
            // window's opaque background, where the blur does not show) do not.
            const bool plain = qFuzzyCompare(item->contrast(), 1.0) && qFuzzyCompare(item->intensity(), 1.0)
                && qFuzzyCompare(item->saturation(), 1.0);
            if (first && !plain) {
                first = false;
                contrast = item->contrast();
                intensity = item->intensity();
                saturation = item->saturation();
            }
        }

        if (blur != m_blur) {
            m_blur = blur;
            KWindowEffects::enableBlurBehind(m_window, !blur.isEmpty(), blur);
        }
        const bool tuned = !blur.isEmpty()
            && !(qFuzzyCompare(contrast, 1.0) && qFuzzyCompare(intensity, 1.0) && qFuzzyCompare(saturation, 1.0));
        if (tuned != m_tuned || (tuned && (blur != m_tunedShape || contrast != m_contrast || intensity != m_intensity || saturation != m_saturation))) {
            m_tuned = tuned;
            m_tunedShape = blur;
            m_contrast = contrast;
            m_intensity = intensity;
            m_saturation = saturation;
            KWindowEffects::enableBackgroundContrast(m_window, tuned, contrast, intensity, saturation, blur);
        }
        // An empty mask is the whole window, which is right when no glass asks for one.
        if (!masked) {
            mask = QRegion();
        }
        if (masked != m_masked || mask != m_mask) {
            m_masked = masked;
            m_mask = mask;
            m_window->setMask(mask);
        }
    }

private:
    QQuickWindow *m_window;
    QList<DesignGlassBackdrop *> m_items;
    QRegion m_blur;
    QRegion m_tunedShape;
    QRegion m_mask;
    qreal m_contrast = 1;
    qreal m_intensity = 1;
    qreal m_saturation = 1;
    bool m_tuned = false;
    bool m_masked = false;
};

DesignGlassBackdrop::DesignGlassBackdrop(QQuickItem *parent)
    : QQuickItem(parent)
{
    connect(this, &DesignGlassBackdrop::changed, this, [this] {
        if (m_host) {
            m_host->refresh();
        }
    });
}

DesignGlassBackdrop::~DesignGlassBackdrop()
{
    leave();
}

bool DesignGlassBackdrop::available() const
{
    return m_available;
}

void DesignGlassBackdrop::setAvailable(bool available)
{
    if (m_available != available) {
        m_available = available;
        Q_EMIT availableChanged();
    }
}

bool DesignGlassBackdrop::shown() const
{
    if (!m_active || !isVisible() || width() < 1 || height() < 1) {
        return false;
    }
    qreal opacity = 1;
    for (const QQuickItem *item = this; item; item = item->parentItem()) {
        opacity *= item->opacity();
    }
    return opacity >= m_floor;
}

QRect DesignGlassBackdrop::box() const
{
    return mapRectToScene(QRectF(0, 0, width(), height())).toAlignedRect();
}

QRegion DesignGlassBackdrop::shape() const
{
    const QRectF area = mapRectToScene(QRectF(0, 0, width(), height()));
    const QRect box = area.toRect();
    if (box.isEmpty()) {
        return QRegion();
    }
    // The corners grow and shrink with the item when it is scaled.
    const qreal scale = width() > 0 ? area.width() / width() : 1;
    const int radius = qMin(qRound(m_radius * scale), qMin(box.width(), box.height()) / 2);
    if (radius < 1) {
        return QRegion(box);
    }
    // Sidebar glass has circular outer corners and meets the content flush.
    if (m_leftCornersOnly) {
        QRegion region(box.adjusted(0, radius, 0, -radius));
        for (int y = 0; y < radius; ++y) {
            const qreal dy = radius - y - 0.5;
            const int inset = qRound(radius - qSqrt(radius * radius - dy * dy));
            region += QRect(box.left() + inset, box.top() + y, box.width() - inset, 1);
            region += QRect(box.left() + inset, box.bottom() - y, box.width() - inset, 1);
        }
        return region;
    }
    // The straight middle, then one strip for each row of the corners, which reach further
    // than the radius along the sides (Squircle.h). The glass effect finds the radius again
    // from these rows (windows/glass/glass.cpp), so they are the same sum there.
    const Squircle::Corner corner = Squircle::corner(radius, box.width(), box.height());
    const int reach = qCeil(corner.extent);
    QRegion shape(box.adjusted(0, reach, 0, -reach));
    for (int row = 0; row < reach; ++row) {
        const int inset = qRound(Squircle::inset(corner, row + 0.5));
        const int width = box.width() - 2 * inset;
        if (width <= 0) {
            continue;
        }
        shape += QRect(box.left() + inset, box.top() + row, width, 1);
        shape += QRect(box.left() + inset, box.bottom() - row, width, 1);
    }
    return shape;
}

void DesignGlassBackdrop::itemChange(ItemChange change, const ItemChangeData &data)
{
    if (change == ItemSceneChange) {
        leave();
        if (data.window) {
            join(data.window);
        }
    } else if (change == ItemVisibleHasChanged && m_host) {
        m_host->refresh();
    }
    QQuickItem::itemChange(change, data);
}

void DesignGlassBackdrop::join(QQuickWindow *window)
{
    m_host = DesignGlassHost::of(window);
    m_host->add(this);
}

void DesignGlassBackdrop::leave()
{
    if (m_host) {
        m_host->remove(this);
        m_host = nullptr;
    }
}

DesignGlassFace::DesignGlassFace(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    connect(this, &DesignGlassFace::changed, this, [this] {
        update();
    });
}

void DesignGlassFace::paint(QPainter *painter)
{
    const QRectF glass = boundingRect().adjusted(m_outset, m_outset, -m_outset, -m_outset);
    if (glass.width() <= 0 || glass.height() <= 0) {
        return;
    }
    const qreal radius = qMin(m_radius, qMin(glass.width(), glass.height()) / 2);
    painter->setRenderHint(QPainter::Antialiasing);

    const QPainterPath pane = Squircle::path(glass, radius);
    painter->fillPath(pane, m_fill);
    if (m_sheen.alpha() > 0 && m_sheenReach > 0) {
        QLinearGradient light(glass.topLeft(), QPointF(glass.left(), glass.top() + glass.height() * m_sheenReach));
        light.setColorAt(0, m_sheen);
        QColor none = m_sheen;
        none.setAlpha(0);
        light.setColorAt(1, none);
        painter->fillPath(pane, light);
    }

    painter->setBrush(Qt::NoBrush);
    if (m_hairline.alpha() > 0) {
        painter->setPen(QPen(m_hairline, 1));
        painter->drawPath(Squircle::path(Squircle::grown(glass, 0.5), radius + 0.5));
    }

    // Light falls on the rim by the way each part of it faces, as WaveOS's Liquid Wave:
    // brightest where it faces the top left or the bottom right, dimmest where it
    // faces the other diagonal, as cos² of the angle from the light. Fitted at 2x to a
    // Control Center tile, 36 angles round a round tile:
    // white 0.157 + 0.130 cos²(θ − 45°), θ measured from the right, clockwise.
    const auto lit = [this](const QColor &bright, const QColor &dim, qreal angle) {
        qreal t;
        if (m_rimOneSided) {
            // Facing the top left (225°) brightest, nothing past the sides.
            const qreal c = qMax(0.0, std::cos(qDegreesToRadians(angle - 225.0)));
            t = c * c;
        } else {
            const qreal c = std::cos(qDegreesToRadians(angle - 45.0));
            t = c * c;
        }
        return QColor::fromRgbF(dim.redF() + (bright.redF() - dim.redF()) * t,
                                dim.greenF() + (bright.greenF() - dim.greenF()) * t,
                                dim.blueF() + (bright.blueF() - dim.blueF()) * t,
                                dim.alphaF() + (bright.alphaF() - dim.alphaF()) * t);
    };
    // A band round the glass `inset` in from its edge and `width` wide, each part of it
    // in the colour `colourAt` gives for the way that part faces (degrees, clockwise from
    // the right).
    const auto band = [&](qreal inset, qreal width, const std::function<QColor(qreal)> &colourAt) {
        if (width <= 0) {
            return;
        }
        const qreal middle = inset + width / 2;
        const QRectF line = glass.adjusted(middle, middle, -middle, -middle);
        if (line.width() <= 0 || line.height() <= 0) {
            return;
        }
        // The glass's own outline shrunk by `middle`, its corners as much (Squircle.h).
        const qreal corner = qMax(0.0, radius - middle);
        // Each piece of it in its own colour, by the way it faces: the straight sides one
        // piece each, the corners in short pieces.
        QList<QPointF> points;
        const qreal ratio = window() ? window()->effectiveDevicePixelRatio() : 1.0;
        Squircle::outline(points, line, corner, qMax(6, Squircle::steps(corner, ratio)));
        const int count = points.size();
        for (int i = 0; i < count; ++i) {
            const QPointF from = points[i];
            const QPointF to = points[(i + 1) % count];
            const QPointF along = to - from;
            if (std::hypot(along.x(), along.y()) <= 0.01) {
                continue;
            }
            // The outline runs clockwise, so out of the glass is to the left of it.
            qreal angle = qRadiansToDegrees(std::atan2(-along.x(), along.y()));
            if (angle < 0) {
                angle += 360;
            }
            const QColor colour = colourAt(angle);
            if (colour.alpha() > 0) {
                QPainterPath part(from);
                part.lineTo(to);
                painter->strokePath(part, QPen(colour, width, Qt::SolidLine, Qt::FlatCap));
            }
        }
    };
    const auto ring = [&](qreal inset, qreal width, const QColor &bright, const QColor &dim) {
        if (bright.alpha() == 0 && dim.alpha() == 0) {
            return;
        }
        band(inset, width, [&](qreal angle) { return lit(bright, dim, angle); });
    };
    ring(0, m_rimWidth, m_rimBright, m_rimDim);
    ring(m_rimWidth, m_innerWidth, m_innerBright, m_innerDim);

    // Inside the rim, as on WaveOS's Control Center (measured at 2x): the raised
    // rim shades the glass under its top, and the glass catches light along its bottom and
    // sides. The shadow is deepest a little in from the rim and gone by innerShadowDepth,
    // strongest straight up, as sin²; the glow is brightest at the rim and fades within
    // innerGlowDepth, all round but the top.
    const qreal step = 0.5;
    const auto scaled = [](const QColor &colour, qreal share) {
        QColor c = colour;
        c.setAlphaF(qBound(0.0, colour.alphaF() * share, 1.0));
        return c;
    };
    if (m_innerShadow.alpha() > 0 && m_innerShadowDepth > 0) {
        for (qreal d = 0; d < m_innerShadowDepth; d += step) {
            const qreal deep = std::sin(M_PI * (d + step / 2) / m_innerShadowDepth);
            band(m_rimWidth + d, step, [&](qreal angle) {
                const qreal up = -std::sin(qDegreesToRadians(angle));
                return scaled(m_innerShadow, deep * (up > 0 ? up * up : 0));
            });
        }
    }
    if (m_innerGlow.alpha() > 0 && m_innerGlowDepth > 0) {
        for (qreal d = 0; d < m_innerGlowDepth; d += step) {
            const qreal near = std::exp(-2.0 * (d + step / 2) / m_innerGlowDepth);
            band(m_rimWidth + d, step, [&](qreal angle) {
                const qreal round = qBound(0.0, 0.9 + 0.9 * std::sin(qDegreesToRadians(angle)), 1.0);
                return scaled(m_innerGlow, near * round);
            });
        }
    }
}

namespace
{
// Blurs a picture that is only coverage (one byte a pixel) by averaging every pixel with
// its neighbours `reach` to each side, along rows and then along columns. Past the
// picture's edge there is nothing.
void average(QImage &image, int reach)
{
    if (reach < 1) {
        return;
    }
    const int width = image.width();
    const int height = image.height();
    const int span = 2 * reach + 1;
    std::vector<uchar> line(qMax(width, height));
    for (int y = 0; y < height; ++y) {
        uchar *row = image.scanLine(y);
        int sum = 0;
        for (int x = 0; x < qMin(reach, width); ++x) {
            sum += row[x];
        }
        for (int x = 0; x < width; ++x) {
            if (x + reach < width) {
                sum += row[x + reach];
            }
            line[x] = uchar(sum / span);
            if (x - reach >= 0) {
                sum -= row[x - reach];
            }
        }
        std::copy(line.begin(), line.begin() + width, row);
    }
    const qsizetype stride = image.bytesPerLine();
    uchar *data = image.bits();
    for (int x = 0; x < width; ++x) {
        int sum = 0;
        for (int y = 0; y < qMin(reach, height); ++y) {
            sum += data[y * stride + x];
        }
        for (int y = 0; y < height; ++y) {
            if (y + reach < height) {
                sum += data[(y + reach) * stride + x];
            }
            line[y] = uchar(sum / span);
            if (y - reach >= 0) {
                sum -= data[(y - reach) * stride + x];
            }
        }
        for (int y = 0; y < height; ++y) {
            data[y * stride + x] = line[y];
        }
    }
}

// Paints onto `onto` the shadow of the glass `pane` (Squircle.h's shape), moved down by `offset`
// and blurred by `sigma`, all in the picture's own pixels.
void cast(QImage &onto, const QRectF &pane, qreal radius, qreal offset, qreal sigma, const QColor &color)
{
    if (color.alpha() == 0) {
        return;
    }
    QImage cover(onto.size(), QImage::Format_Alpha8);
    cover.fill(0);
    {
        QPainter painter(&cover);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setPen(Qt::NoPen);
        painter.setBrush(Qt::black);
        painter.drawPath(Squircle::path(pane.translated(0, offset), radius));
    }
    // Three averagings one after another are as good as a Gaussian blur. This is how
    // far each must reach for the three to add up to `sigma`.
    const int reach = qRound((std::sqrt(4 * sigma * sigma + 1) - 1) / 2);
    for (int pass = 0; pass < 3; ++pass) {
        average(cover, reach);
    }
    QImage tinted(onto.size(), QImage::Format_ARGB32_Premultiplied);
    tinted.fill(color);
    {
        QPainter painter(&tinted);
        painter.setCompositionMode(QPainter::CompositionMode_DestinationIn);
        painter.drawImage(0, 0, cover);
    }
    QPainter painter(&onto);
    painter.drawImage(0, 0, tinted);
}
}

DesignGlassShadow::DesignGlassShadow(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    connect(this, &DesignGlassShadow::changed, this, [this] {
        m_tile = QImage();
        m_whole = QImage();
        update();
    });
}

void DesignGlassShadow::build(qreal scale)
{
    // A Gaussian is as good as gone three sigmas out.
    const qreal sigma = m_blur / 2;
    const qreal contactSigma = m_contactBlur / 2;
    const qreal far = qMax(3 * sigma + qAbs(m_offset), 3 * contactSigma + qAbs(m_contactOffset));
    m_pad = qCeil(far) + 1;
    // The corners reach further along the sides than their radius (Squircle.h); only what
    // is past them is straight, and can be stretched.
    m_cap = qCeil((1 + Squircle::kSmoothing) * m_radius + far) + 1;
    m_tileScale = scale;

    // The small panel is two corners and a strip two units wide between them.
    const int side = 2 * (m_pad + m_cap) + 2;
    const int pixels = qCeil(side * scale);
    m_tile = QImage(pixels, pixels, QImage::Format_ARGB32_Premultiplied);
    m_tile.fill(Qt::transparent);
    const QRectF pane(m_pad * scale, m_pad * scale, (2 * m_cap + 2) * scale, (2 * m_cap + 2) * scale);
    cast(m_tile, pane, m_radius * scale, m_offset * scale, sigma * scale, m_color);
    cast(m_tile, pane, m_radius * scale, m_contactOffset * scale, contactSigma * scale, m_contactColor);

    // Nothing under the glass.
    QPainter painter(&m_tile);
    painter.setRenderHint(QPainter::Antialiasing);
    painter.setCompositionMode(QPainter::CompositionMode_DestinationOut);
    painter.setPen(Qt::NoPen);
    painter.setBrush(Qt::black);
    painter.drawPath(Squircle::path(pane, m_radius * scale));
}

void DesignGlassShadow::paint(QPainter *painter)
{
    const QRectF glass = boundingRect().adjusted(m_left, m_top, -m_right, -m_bottom);
    if (glass.width() <= 0 || glass.height() <= 0) {
        return;
    }
    const qreal scale = painter->device() ? painter->device()->devicePixelRatioF() : 1.0;
    const qreal wanted = qMax(1.0, qMax(scale, window() ? window()->effectiveDevicePixelRatio() : 1.0));
    if (m_tile.isNull() || !qFuzzyCompare(m_tileScale, wanted)) {
        build(wanted);
    }
    painter->setRenderHint(QPainter::SmoothPixmapTransform);

    // Glass too small to hold two of the piece's corners (a capsule, a round button)
    // has its shadow made whole at its own size instead: squeezed corners would leave
    // a clear gap between the glass and its shadow.
    if (glass.width() < 2 * m_cap || glass.height() < 2 * m_cap) {
        const QSizeF room(glass.width() + 2 * m_pad, glass.height() + 2 * m_pad);
        const QSize pixels(qCeil(room.width() * wanted), qCeil(room.height() * wanted));
        if (m_whole.size() != pixels) {
            m_whole = QImage(pixels, QImage::Format_ARGB32_Premultiplied);
            m_whole.fill(Qt::transparent);
            const QRectF pane(m_pad * wanted, m_pad * wanted, glass.width() * wanted, glass.height() * wanted);
            const qreal radius = qMin(m_radius, qMin(glass.width(), glass.height()) / 2) * wanted;
            cast(m_whole, pane, radius, m_offset * wanted, m_blur / 2 * wanted, m_color);
            cast(m_whole, pane, radius, m_contactOffset * wanted, m_contactBlur / 2 * wanted, m_contactColor);
            QPainter cut(&m_whole);
            cut.setRenderHint(QPainter::Antialiasing);
            cut.setCompositionMode(QPainter::CompositionMode_DestinationOut);
            cut.setPen(Qt::NoPen);
            cut.setBrush(Qt::black);
            cut.drawPath(Squircle::path(pane, radius));
        }
        painter->drawImage(QRectF(glass.topLeft() - QPointF(m_pad, m_pad), room), m_whole);
        return;
    }

    // Three columns and three rows of the piece: its corners as they are (made smaller
    // only for a panel too small to hold two of them), its edges and middle stretched.
    const qreal capX = qMin<qreal>(m_cap, glass.width() / 2);
    const qreal capY = qMin<qreal>(m_cap, glass.height() / 2);
    const qreal from[4] = {0, qreal(m_pad + m_cap), qreal(m_pad + m_cap + 2), qreal(2 * (m_pad + m_cap) + 2)};
    const qreal toX[4] = {glass.left() - m_pad, glass.left() + capX, glass.right() - capX, glass.right() + m_pad};
    const qreal toY[4] = {glass.top() - m_pad, glass.top() + capY, glass.bottom() - capY, glass.bottom() + m_pad};
    for (int row = 0; row < 3; ++row) {
        for (int column = 0; column < 3; ++column) {
            // The middle is under the glass and has nothing in it.
            if (row == 1 && column == 1) {
                continue;
            }
            const QRectF target(QPointF(toX[column], toY[row]), QPointF(toX[column + 1], toY[row + 1]));
            if (target.width() <= 0 || target.height() <= 0) {
                continue;
            }
            const QRectF source(QPointF(from[column] * m_tileScale, from[row] * m_tileScale),
                                QPointF(from[column + 1] * m_tileScale, from[row + 1] * m_tileScale));
            painter->drawImage(target, m_tile, source);
        }
    }
}

#include "Glass.moc"
