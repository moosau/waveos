#include "iconprovider.h"

#include <QDir>
#include <QFileInfo>
#include <QIcon>
#include <QLinearGradient>
#include <QPainter>
#include <QPainterPath>
#include <QPixmap>

namespace {

QPixmap makeWaveOSIcon(int px, bool gallery)
{
    QPixmap pm(px, px);
    pm.fill(Qt::transparent);
    QPainter p(&pm);
    p.setRenderHint(QPainter::Antialiasing, true);
    const qreal pad = px * 0.06;
    const qreal w = px - pad * 2;
    QPainterPath bg;
    bg.addRoundedRect(QRectF(pad, pad, w, w), w * 0.24, w * 0.24);
    QLinearGradient g(pad, pad, px - pad, px - pad);
    if (gallery) {
        g.setColorAt(0.0, QColor(52, 162, 255));
        g.setColorAt(0.5, QColor(10, 132, 255));
        g.setColorAt(1.0, QColor(123, 92, 255));
    } else {
        g.setColorAt(0.0, QColor(72, 180, 255));
        g.setColorAt(1.0, QColor(88, 86, 214));
    }
    p.fillPath(bg, g);

    // Subtle inner highlight rim
    QPen rim(QColor(255, 255, 255, 70));
    rim.setWidthF(qMax(1.0, px * 0.012));
    p.setPen(rim);
    p.setBrush(Qt::NoBrush);
    p.drawPath(bg);

    // Prism / lens mark
    const QPointF c(px / 2.0, px / 2.0);
    QPainterPath diamond;
    diamond.moveTo(c.x(), px * 0.24);
    diamond.lineTo(px * 0.74, c.y());
    diamond.lineTo(c.x(), px * 0.76);
    diamond.lineTo(px * 0.26, c.y());
    diamond.closeSubpath();
    p.setPen(Qt::NoPen);
    p.setBrush(QColor(255, 255, 255, 235));
    p.drawPath(diamond);

    QPainterPath core;
    core.addEllipse(c, px * 0.095, px * 0.095);
    p.setBrush(QColor(10, 132, 255));
    p.drawPath(core);

    if (gallery) {
        p.setPen(QPen(QColor(255, 255, 255, 180), qMax(1.0, px * 0.02), Qt::SolidLine, Qt::RoundCap));
        p.setBrush(Qt::NoBrush);
        p.drawArc(QRectF(px * 0.2, px * 0.2, px * 0.6, px * 0.6), 30 * 16, 120 * 16);
    }
    p.end();
    return pm;
}

QPixmap makeLetterIcon(const QString &id, int px)
{
    QPixmap pm(px, px);
    pm.fill(Qt::transparent);
    QPainter p(&pm);
    p.setRenderHint(QPainter::Antialiasing, true);
    const qreal pad = px * 0.06;
    const qreal w = px - pad * 2;
    QPainterPath bg;
    bg.addRoundedRect(QRectF(pad, pad, w, w), w * 0.24, w * 0.24);
    QLinearGradient g(pad, pad, px - pad, px - pad);
    g.setColorAt(0.0, QColor(142, 142, 147));
    g.setColorAt(1.0, QColor(99, 99, 102));
    p.fillPath(bg, g);

    QString letter = id.section(QLatin1Char('.'), -1).section(QLatin1Char('-'), 0, 0);
    if (letter.isEmpty())
        letter = QStringLiteral("?");
    QFont f(QStringLiteral("Inter"));
    f.setPixelSize(int(px * 0.42));
    f.setBold(true);
    p.setFont(f);
    p.setPen(Qt::white);
    p.drawText(QRectF(pad, pad, w, w), Qt::AlignCenter, letter.left(1).toUpper());
    p.end();
    return pm;
}

} // namespace

IconProvider::IconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap IconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    int px = 128;
    if (requestedSize.isValid() && requestedSize.width() > 0)
        px = qMax(requestedSize.width(), requestedSize.height());
    px = qBound(16, px, 512);

    if (id == QLatin1String("waveos-logo") || id == QLatin1String("waveos")) {
        QPixmap pm = makeWaveOSIcon(px, false);
        if (size) *size = pm.size();
        return pm;
    }
    if (id.startsWith(QLatin1String("waveos-"))) {
        const QString fileName = id + QStringLiteral(".png");
        const QStringList candidates = {
            QStringLiteral(":/qt/qml/WaveOS/FallbackShell/assets/icons/") + fileName,
            QStringLiteral("/usr/local/share/waveos-fallback/icons/") + fileName,
            QDir::homePath() + QStringLiteral("/waveos/packages/waveos-fallback-shell/assets/icons/") + fileName
        };
        for (const QString &c : candidates) {
            if (!QFileInfo::exists(c))
                continue;
            QPixmap src(c);
            if (src.isNull())
                continue;
            QPixmap pm = src.scaled(px, px, Qt::KeepAspectRatio, Qt::SmoothTransformation);
            if (size) *size = pm.size();
            return pm;
        }
    }
    if (id == QLatin1String("waveos-gallery")) {
        QPixmap pm = makeWaveOSIcon(px, true);
        if (size) *size = pm.size();
        return pm;
    }

    QPixmap pm;
    if (id.startsWith(QLatin1Char('/')) && QFileInfo::exists(id)) {
        pm = QPixmap(id);
        if (!pm.isNull())
            pm = pm.scaled(px, px, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    if (pm.isNull()) {
        QIcon icon = QIcon::fromTheme(id);
        if (icon.isNull())
            icon = QIcon::fromTheme(QStringLiteral("application-x-executable"));
        if (!icon.isNull())
            pm = icon.pixmap(px, px);
    }
    if (pm.isNull())
        pm = makeLetterIcon(id, px);

    if (size)
        *size = pm.size();
    return pm;
}
