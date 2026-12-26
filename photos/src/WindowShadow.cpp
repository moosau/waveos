#include "WindowShadow.h"

#include <KWindowShadow>

#include <QImage>
#include <QPainter>
#include <QPen>
#include <QtMath>

#include <cmath>
#include <vector>

namespace
{
// One pass of a box blur along the rows of a square of coverage values. Three passes each
// way come close to the Gaussian blur that a shadow in a design tool is.
void blurRows(std::vector<float> &values, int side, int reach)
{
    std::vector<float> row(side);
    for (int y = 0; y < side; ++y) {
        float *line = values.data() + y * side;
        float sum = 0;
        for (int x = -reach; x <= reach; ++x) {
            sum += line[qBound(0, x, side - 1)];
        }
        for (int x = 0; x < side; ++x) {
            row[x] = sum / (2 * reach + 1);
            sum += line[qMin(x + reach + 1, side - 1)] - line[qMax(x - reach, 0)];
        }
        std::copy(row.begin(), row.end(), line);
    }
}

void transpose(std::vector<float> &values, int side)
{
    for (int y = 0; y < side; ++y) {
        for (int x = y + 1; x < side; ++x) {
            std::swap(values[y * side + x], values[x * side + y]);
        }
    }
}

// The shadow of a stand-in window just large enough to have corners and a middle, with
// `padding` of room around it. The window manager stretches the middle to the real size.
QImage shadowPicture(qreal radius, qreal blur, qreal offset, qreal strength, qreal edge, int padding, int corner)
{
    const int side = 2 * corner;
    const QRectF window(padding, padding, side - 2 * padding, side - 2 * padding);

    QImage shape(side, side, QImage::Format_Alpha8);
    shape.fill(0);
    {
        QPainter painter(&shape);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setPen(Qt::NoPen);
        painter.setBrush(Qt::white);
        painter.drawRoundedRect(window.translated(0, offset), radius, radius);
    }

    std::vector<float> coverage(side * side);
    for (int y = 0; y < side; ++y) {
        const uchar *line = shape.constScanLine(y);
        for (int x = 0; x < side; ++x) {
            coverage[y * side + x] = line[x] / 255.0f;
        }
    }
    // A blur of b in a design tool is a Gaussian of deviation b/2. Three passes of a box
    // that reaches r pixels each way have a deviation of sqrt(r * (r + 1)), so this is
    // the reach that gives b/2.
    const qreal deviation = blur / 2;
    const int reach = qMax(1, qRound((std::sqrt(1 + 4 * deviation * deviation) - 1) / 2));
    for (int direction = 0; direction < 2; ++direction) {
        for (int pass = 0; pass < 3; ++pass) {
            blurRows(coverage, side, reach);
        }
        transpose(coverage, side);
    }

    QImage picture(side, side, QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < side; ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(picture.scanLine(y));
        for (int x = 0; x < side; ++x) {
            line[x] = qRgba(0, 0, 0, qRound(coverage[y * side + x] * strength * 255));
        }
    }
    // The dark hairline around a window, just outside it, over the shadow.
    if (edge > 0) {
        QPainter painter(&picture);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setPen(QPen(QColor(0, 0, 0, qRound(qBound(0.0, edge, 1.0) * 255)), 1));
        painter.setBrush(Qt::NoBrush);
        painter.drawRoundedRect(window.adjusted(-0.5, -0.5, 0.5, 0.5), radius + 0.5, radius + 0.5);
    }
    // Nothing under the window itself: where the window is see-through (Settings' glass
    // sidebar), the shadow's corner pieces would show through it as grey squares.
    {
        QPainter painter(&picture);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setCompositionMode(QPainter::CompositionMode_Clear);
        painter.setPen(Qt::NoPen);
        painter.setBrush(Qt::black);
        painter.drawRoundedRect(window.adjusted(0.5, 0.5, -0.5, -0.5), radius, radius);
    }
    return picture;
}

KWindowShadowTile::Ptr tile(const QImage &picture, const QRect &part)
{
    auto made = KWindowShadowTile::Ptr::create();
    made->setImage(picture.copy(part));
    made->create();
    return made;
}
}

WindowShadow::WindowShadow(QObject *parent)
    : QObject(parent)
{
    connect(this, &WindowShadow::changed, this, &WindowShadow::rebuild);
}

void WindowShadow::rebuild()
{
    if (m_watched != m_window) {
        if (m_watched) {
            disconnect(m_watched, nullptr, this, nullptr);
        }
        m_watched = m_window;
        if (m_watched) {
            // The shadow belongs to the window's surface, which exists once it is shown.
            connect(m_watched, &QWindow::visibleChanged, this, &WindowShadow::rebuild);
        }
    }

    delete m_shadow;
    m_shadow = nullptr;
    if (!m_window || !m_window->isVisible() || !m_shown || m_blur <= 0) {
        return;
    }

    // Room for the shadow as far as it can be seen: three deviations of the blur, below
    // the window.
    const int padding = qCeil(1.5 * m_blur + m_offset);
    const int corner = padding + qCeil(m_radius + m_blur);
    const int side = 2 * corner;
    const QImage picture = shadowPicture(m_radius, m_blur, m_offset, m_strength, m_edge, padding, corner);

    m_shadow = new KWindowShadow(this);
    m_shadow->setTopLeftTile(tile(picture, QRect(0, 0, corner, corner)));
    m_shadow->setTopRightTile(tile(picture, QRect(corner, 0, corner, corner)));
    m_shadow->setBottomLeftTile(tile(picture, QRect(0, corner, corner, corner)));
    m_shadow->setBottomRightTile(tile(picture, QRect(corner, corner, corner, corner)));
    m_shadow->setTopTile(tile(picture, QRect(corner, 0, 1, padding)));
    m_shadow->setBottomTile(tile(picture, QRect(corner, side - padding, 1, padding)));
    m_shadow->setLeftTile(tile(picture, QRect(0, corner, padding, 1)));
    m_shadow->setRightTile(tile(picture, QRect(side - padding, corner, padding, 1)));
    m_shadow->setPadding(QMargins(padding, padding, padding, padding));
    m_shadow->setWindow(m_window);
    m_shadow->create();
}
