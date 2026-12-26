#include "shadow.h"

#include <KDecoration3/DecorationShadow>

#include <QImage>
#include <QPainter>
#include <QtMath>

#include <cmath>
#include <vector>

namespace WaveOS
{
// One pass of a box blur along the rows of a square of coverage values. Three passes each
// way come close to the Gaussian blur that a shadow in a design tool is.
static void blurRows(std::vector<float> &values, int side, int reach)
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

static void transpose(std::vector<float> &values, int side)
{
    for (int y = 0; y < side; ++y) {
        for (int x = y + 1; x < side; ++x) {
            std::swap(values[y * side + x], values[x * side + y]);
        }
    }
}

std::shared_ptr<KDecoration3::DecorationShadow> makeShadow(const Look::Shadow &shadow)
{
    const int blur = qCeil(shadow.blur);
    const int offset = qCeil(shadow.offset);
    // Room around the window for the shadow, as far as it can be seen (three deviations
    // of the blur, below the window), and a stand-in window just large enough to have
    // corners and a middle; KWin stretches the picture to the size of the real one.
    const int padding = qCeil(1.5 * shadow.blur) + offset;
    const int box = 2 * (int(Look::cornerRadius) + blur);
    const int side = box + 2 * padding;
    const QRectF window(padding, padding, box, box);

    QImage shape(side, side, QImage::Format_Alpha8);
    shape.fill(0);
    {
        QPainter painter(&shape);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setPen(Qt::NoPen);
        painter.setBrush(Qt::white);
        painter.drawRoundedRect(window.translated(0, offset), Look::cornerRadius, Look::cornerRadius);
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
    const qreal deviation = shadow.blur / 2;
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
            line[x] = qRgba(0, 0, 0, qRound(coverage[y * side + x] * shadow.opacity * 255));
        }
    }
    // Nothing under the window itself, or a window that can be seen through would be
    // darkened by its own shadow. A pixel is left under the edge, so that no gap can show
    // between the two.
    {
        QPainter painter(&picture);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setCompositionMode(QPainter::CompositionMode_DestinationOut);
        painter.setPen(Qt::NoPen);
        painter.setBrush(Qt::black);
        painter.drawRoundedRect(window.adjusted(1, 1, -1, -1), Look::cornerRadius - 1, Look::cornerRadius - 1);
    }

    auto result = std::make_shared<KDecoration3::DecorationShadow>();
    result->setShadow(picture);
    result->setPadding(QMarginsF(padding, padding, padding, padding));
    result->setInnerShadowRect(QRectF(window.center(), QSizeF(1, 1)));
    return result;
}
}
