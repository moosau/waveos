#include "PictureEditor.h"
#include "Annotations.h"

#include <QClipboard>
#include <QFileInfo>
#include <QGuiApplication>
#include <QHash>
#include <QImageReader>
#include <QImageWriter>
#include <QMutex>
#include <QPageSize>
#include <QPainter>
#include <QPdfWriter>
#include <QUuid>

#include <cmath>
#include <vector>

namespace
{
// Every editor by its name, for the image provider (which asks from its own thread).
QMutex registryLock;
QHash<QString, PictureEditor *> registry;

// Adjust Color's preview is drawn on a copy at most this many pixels across.
constexpr int previewSide = 1600;
// Instant Alpha chooses on a copy at most this many pixels across while dragging.
constexpr int chooseSide = 1200;

float smoothstep(float a, float b, float x)
{
    const float t = std::clamp((x - a) / (b - a), 0.0f, 1.0f);
    return t * t * (3 - 2 * t);
}

// Adjust Color's sliders, on a picture.
QImage adjusted(const QImage &source, const QVariantMap &a)
{
    const float exposure = std::pow(2.0f, a.value(QStringLiteral("exposure")).toFloat());
    const float contrast = a.value(QStringLiteral("contrast")).toFloat();
    const float highlights = a.value(QStringLiteral("highlights")).toFloat();
    const float shadows = a.value(QStringLiteral("shadows")).toFloat();
    const float saturation = a.value(QStringLiteral("saturation"), 1).toFloat();
    const float temperature = a.value(QStringLiteral("temperature")).toFloat();
    const float tint = a.value(QStringLiteral("tint")).toFloat();
    const float sepia = a.value(QStringLiteral("sepia")).toFloat();
    const float sharpness = a.value(QStringLiteral("sharpness")).toFloat();

    QImage image = source.convertToFormat(QImage::Format_ARGB32);
    for (int y = 0; y < image.height(); ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            float r = qRed(line[x]) / 255.0f, g = qGreen(line[x]) / 255.0f, b = qBlue(line[x]) / 255.0f;
            r *= exposure;
            g *= exposure;
            b *= exposure;
            // Warmer is redder and less blue; a magenta tint takes green away.
            r *= 1 + 0.2f * temperature;
            b *= 1 - 0.2f * temperature;
            g *= 1 - 0.15f * tint;
            const float lum = 0.2126f * r + 0.7152f * g + 0.0722f * b;
            const float lift = highlights * 0.3f * smoothstep(0.5f, 1.0f, lum) + shadows * 0.3f * (1 - smoothstep(0.0f, 0.5f, lum));
            r += lift;
            g += lift;
            b += lift;
            r = (r - 0.5f) * (1 + contrast) + 0.5f;
            g = (g - 0.5f) * (1 + contrast) + 0.5f;
            b = (b - 0.5f) * (1 + contrast) + 0.5f;
            const float grey = 0.2126f * r + 0.7152f * g + 0.0722f * b;
            r = grey + (r - grey) * saturation;
            g = grey + (g - grey) * saturation;
            b = grey + (b - grey) * saturation;
            if (sepia > 0) {
                const float sr = 0.393f * r + 0.769f * g + 0.189f * b;
                const float sg = 0.349f * r + 0.686f * g + 0.168f * b;
                const float sb = 0.272f * r + 0.534f * g + 0.131f * b;
                r += (sr - r) * sepia;
                g += (sg - g) * sepia;
                b += (sb - b) * sepia;
            }
            line[x] = qRgba(std::clamp(int(r * 255 + 0.5f), 0, 255), std::clamp(int(g * 255 + 0.5f), 0, 255),
                            std::clamp(int(b * 255 + 0.5f), 0, 255), qAlpha(line[x]));
        }
    }
    if (sharpness > 0 && image.width() > 2 && image.height() > 2) {
        // An unsharp mask: each pixel pushed away from the mean of the eight round it.
        const QImage before = image;
        const float amount = sharpness * 1.5f;
        for (int y = 1; y < image.height() - 1; ++y) {
            QRgb *line = reinterpret_cast<QRgb *>(image.scanLine(y));
            const QRgb *rows[3] = {reinterpret_cast<const QRgb *>(before.constScanLine(y - 1)),
                                   reinterpret_cast<const QRgb *>(before.constScanLine(y)),
                                   reinterpret_cast<const QRgb *>(before.constScanLine(y + 1))};
            for (int x = 1; x < image.width() - 1; ++x) {
                int sum[3] = {0, 0, 0};
                for (const QRgb *row : rows) {
                    for (int dx = -1; dx <= 1; ++dx) {
                        sum[0] += qRed(row[x + dx]);
                        sum[1] += qGreen(row[x + dx]);
                        sum[2] += qBlue(row[x + dx]);
                    }
                }
                const QRgb c = rows[1][x];
                const auto sharpen = [amount](int value, int total) {
                    return std::clamp(int(value + amount * (value - total / 9.0f) + 0.5f), 0, 255);
                };
                line[x] = qRgba(sharpen(qRed(c), sum[0]), sharpen(qGreen(c), sum[1]), sharpen(qBlue(c), sum[2]), qAlpha(c));
            }
        }
    }
    return image;
}

// How far apart two colours are, from 0 to about 441.
inline float distance(QRgb a, QRgb b)
{
    const int dr = qRed(a) - qRed(b), dg = qGreen(a) - qGreen(b), db = qBlue(a) - qBlue(b);
    return std::sqrt(float(dr * dr + dg * dg + db * db));
}

// Instant Alpha's choice: the pixels joined to `seed` whose colours are within `limit` of
// its colour (see-through ones too, so a second click carries on round them).
std::vector<uint8_t> chosen(const QImage &image, QPoint seed, float limit)
{
    const int w = image.width(), h = image.height();
    std::vector<uint8_t> marks(size_t(w) * h, 0);
    if (!QRect(0, 0, w, h).contains(seed)) {
        return marks;
    }
    const QRgb key = image.pixel(seed);
    std::vector<int> queue{seed.y() * w + seed.x()};
    marks[size_t(queue[0])] = 1;
    while (!queue.empty()) {
        const int at = queue.back();
        queue.pop_back();
        const int x = at % w, y = at / w;
        const int next[4][2] = {{x - 1, y}, {x + 1, y}, {x, y - 1}, {x, y + 1}};
        for (const auto &n : next) {
            if (n[0] < 0 || n[1] < 0 || n[0] >= w || n[1] >= h) {
                continue;
            }
            const int index = n[1] * w + n[0];
            if (marks[size_t(index)]) {
                continue;
            }
            const QRgb c = reinterpret_cast<const QRgb *>(image.constScanLine(n[1]))[n[0]];
            if (qAlpha(c) == 0 || distance(c, key) <= limit) {
                marks[size_t(index)] = 1;
                queue.push_back(index);
            }
        }
    }
    return marks;
}

float limitFor(qreal tolerance)
{
    return float(std::clamp(tolerance, 0.0, 100.0) * 2.2);
}
}

PictureEditor::PictureEditor(QObject *parent)
    : QObject(parent)
    , m_id(QUuid::createUuid().toString(QUuid::Id128))
{
    QMutexLocker lock(&registryLock);
    registry.insert(m_id, this);
}

PictureEditor::~PictureEditor()
{
    QMutexLocker lock(&registryLock);
    registry.remove(m_id);
}

void PictureEditor::setSource(const QUrl &source)
{
    if (source == m_source) {
        return;
    }
    {
        QMutexLocker lock(&registryLock);
        m_source = source;
        m_image = QImage();
        m_preview = QImage();
        m_mask = QImage();
        m_small = QImage();
        m_history.clear();
        m_loaded = false;
        m_edited = false;
    }
    Q_EMIT sourceChanged();
    Q_EMIT changed();
    Q_EMIT maskChanged();
}

QUrl PictureEditor::imageUrl() const
{
    if (!m_edited && m_preview.isNull()) {
        return m_source;
    }
    return QUrl(QStringLiteral("image://previewpicture/%1/%2").arg(m_id).arg(m_revision));
}

QUrl PictureEditor::maskUrl() const
{
    if (m_mask.isNull()) {
        return {};
    }
    return QUrl(QStringLiteral("image://previewpicture/%1/mask/%2").arg(m_id).arg(m_revision));
}

QSize PictureEditor::size() const
{
    if (m_loaded) {
        return m_image.size();
    }
    QImageReader reader(m_source.toLocalFile());
    reader.setAutoTransform(true);
    QSize size = reader.size();
    if (size.isValid() && reader.transformation().testFlag(QImageIOHandler::TransformationRotate90)) {
        size.transpose();
    }
    return size;
}

void PictureEditor::load()
{
    if (m_loaded) {
        return;
    }
    QImageReader reader(m_source.toLocalFile());
    reader.setAutoTransform(true);
    QImage image = reader.read();
    QMutexLocker lock(&registryLock);
    m_image = image.convertToFormat(image.hasAlphaChannel() ? QImage::Format_ARGB32 : QImage::Format_RGB32);
    m_history = {m_image};
    m_loaded = true;
}

QImage PictureEditor::current() const
{
    return m_image;
}

void PictureEditor::commit(const QImage &image)
{
    {
        QMutexLocker lock(&registryLock);
        m_image = image;
        m_preview = QImage();
        m_mask = QImage();
        m_small = QImage();
        m_history.append(image);
        m_edited = true;
        ++m_revision;
    }
    Q_EMIT changed();
    Q_EMIT maskChanged();
}

void PictureEditor::preview(const QVariantMap &adjustments)
{
    load();
    QImage small = m_image;
    if (qMax(small.width(), small.height()) > previewSide) {
        small = small.scaled(previewSide, previewSide, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    const QImage shown = adjusted(small, adjustments);
    {
        QMutexLocker lock(&registryLock);
        m_preview = shown;
        ++m_revision;
    }
    Q_EMIT changed();
}

void PictureEditor::applyAdjustments(const QVariantMap &adjustments)
{
    load();
    const QImage image = adjusted(m_image, adjustments);
    if (image == m_image) {
        QMutexLocker lock(&registryLock);
        m_preview = QImage();
        ++m_revision;
    } else {
        commit(image);
        return;
    }
    Q_EMIT changed();
}

void PictureEditor::resize(int width, int height)
{
    load();
    if (width < 1 || height < 1 || QSize(width, height) == m_image.size()) {
        return;
    }
    commit(m_image.scaled(width, height, Qt::IgnoreAspectRatio, Qt::SmoothTransformation));
}

void PictureEditor::crop(const QRect &area)
{
    load();
    const QRect inside = area.intersected(m_image.rect());
    if (inside.isEmpty() || inside == m_image.rect()) {
        return;
    }
    commit(m_image.copy(inside));
}

void PictureEditor::bake(const QVariantList &annotations)
{
    load();
    if (!annotations.isEmpty()) {
        commit(flattened(annotations));
    }
}

void PictureEditor::turn(int degrees)
{
    load();
    const int steps = ((degrees / 90) % 4 + 4) % 4;
    if (steps == 0) {
        return;
    }
    commit(m_image.transformed(QTransform().rotate(steps * 90)));
}

void PictureEditor::choose(const QPoint &point, qreal tolerance)
{
    load();
    if (m_small.isNull()) {
        m_small = m_image;
        m_smallScale = 1;
        if (qMax(m_image.width(), m_image.height()) > chooseSide) {
            m_small = m_image.scaled(chooseSide, chooseSide, Qt::KeepAspectRatio, Qt::FastTransformation);
            m_smallScale = qreal(m_small.width()) / m_image.width();
        }
        m_small = m_small.convertToFormat(QImage::Format_ARGB32);
    }
    m_chosenAt = point;
    m_tolerance = tolerance;
    const QPoint seed(qBound(0, int(point.x() * m_smallScale), m_small.width() - 1), qBound(0, int(point.y() * m_smallScale), m_small.height() - 1));
    const std::vector<uint8_t> marks = chosen(m_small, seed, limitFor(tolerance));
    // What is chosen, tinted, as Preview shows it before it is taken away.
    QImage mask(m_small.size(), QImage::Format_ARGB32_Premultiplied);
    mask.fill(Qt::transparent);
    const QRgb tint = qPremultiply(qRgba(255, 59, 48, 120));
    for (int y = 0; y < mask.height(); ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(mask.scanLine(y));
        for (int x = 0; x < mask.width(); ++x) {
            if (marks[size_t(y) * mask.width() + x]) {
                line[x] = tint;
            }
        }
    }
    {
        QMutexLocker lock(&registryLock);
        m_mask = mask;
        ++m_revision;
    }
    Q_EMIT maskChanged();
}

void PictureEditor::removeChosen()
{
    if (m_mask.isNull()) {
        return;
    }
    QImage image = m_image.convertToFormat(QImage::Format_ARGB32);
    const float limit = limitFor(m_tolerance);
    const std::vector<uint8_t> marks = chosen(image, m_chosenAt, limit);
    const QRgb key = image.pixel(m_chosenAt);
    const int w = image.width(), h = image.height();
    // The edge is softened: a pixel next to what goes, a little further from its colour,
    // goes in part.
    std::vector<uint8_t> edge(marks.size(), 0);
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            const size_t i = size_t(y) * w + x;
            if (marks[i]) {
                continue;
            }
            const bool touches = (x > 0 && marks[i - 1]) || (x < w - 1 && marks[i + 1]) || (y > 0 && marks[i - w]) || (y < h - 1 && marks[i + w]);
            edge[i] = touches;
        }
    }
    for (int y = 0; y < h; ++y) {
        QRgb *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < w; ++x) {
            const size_t i = size_t(y) * w + x;
            if (marks[i]) {
                line[x] = qRgba(qRed(line[x]), qGreen(line[x]), qBlue(line[x]), 0);
            } else if (edge[i]) {
                const float d = distance(line[x], key);
                const float keep = std::clamp((d - limit) / qMax(1.0f, limit * 0.5f), 0.0f, 1.0f);
                line[x] = qRgba(qRed(line[x]), qGreen(line[x]), qBlue(line[x]), int(qAlpha(line[x]) * (0.5f + 0.5f * keep)));
            }
        }
    }
    commit(image);
}

void PictureEditor::clearChosen()
{
    {
        QMutexLocker lock(&registryLock);
        m_mask = QImage();
    }
    Q_EMIT maskChanged();
}

int PictureEditor::snapshot()
{
    load();
    // The picture as it is now is the history's last.
    if (m_history.isEmpty() || m_history.last() != m_image) {
        m_history.append(m_image);
    }
    return int(m_history.size()) - 1;
}

void PictureEditor::restore(int index)
{
    if (index < 0 || index >= m_history.size()) {
        return;
    }
    {
        QMutexLocker lock(&registryLock);
        m_image = m_history.at(index);
        m_preview = QImage();
        m_mask = QImage();
        m_small = QImage();
        m_edited = index != 0;
        ++m_revision;
    }
    Q_EMIT changed();
    Q_EMIT maskChanged();
}

bool PictureEditor::needsConversion() const
{
    if (!m_loaded || !m_image.hasAlphaChannel()) {
        return false;
    }
    const QString suffix = QFileInfo(m_source.toLocalFile()).suffix().toLower();
    if (suffix != QLatin1String("jpg") && suffix != QLatin1String("jpeg") && suffix != QLatin1String("bmp")) {
        return false;
    }
    // Only if something in it is see-through.
    for (int y = 0; y < m_image.height(); ++y) {
        const QRgb *line = reinterpret_cast<const QRgb *>(m_image.constScanLine(y));
        for (int x = 0; x < m_image.width(); ++x) {
            if (qAlpha(line[x]) < 255) {
                return true;
            }
        }
    }
    return false;
}

QUrl PictureEditor::convertedUrl() const
{
    const QFileInfo info(m_source.toLocalFile());
    return QUrl::fromLocalFile(info.absolutePath() + QLatin1Char('/') + info.completeBaseName() + QStringLiteral(".png"));
}

QImage PictureEditor::flattened(const QVariantList &annotations) const
{
    QImage image = m_image;
    if (annotations.isEmpty()) {
        return image;
    }
    image = image.convertToFormat(QImage::Format_ARGB32_Premultiplied);
    QPainter painter(&image);
    for (const QVariant &annotation : annotations) {
        Markup::paint(painter, annotation.toMap(), 1);
    }
    painter.end();
    return image.convertToFormat(m_image.hasAlphaChannel() ? QImage::Format_ARGB32 : QImage::Format_RGB32);
}

QUrl PictureEditor::save(const QVariantList &annotations, const QUrl &target)
{
    load();
    const QUrl where = target.isEmpty() ? m_source : target;
    const QString path = where.toLocalFile();
    const QImage image = flattened(annotations);
    QImageWriter writer(path);
    const QString suffix = QFileInfo(path).suffix().toLower();
    if (suffix == QLatin1String("jpg") || suffix == QLatin1String("jpeg")) {
        writer.setQuality(92);
    }
    if (!writer.write(image)) {
        return {};
    }
    {
        QMutexLocker lock(&registryLock);
        m_image = image;
        m_history = {image};
        m_preview = QImage();
        m_mask = QImage();
        m_small = QImage();
        m_edited = false;
        ++m_revision;
    }
    if (where != m_source) {
        m_source = where;
        Q_EMIT sourceChanged();
    }
    Q_EMIT changed();
    Q_EMIT maskChanged();
    return where;
}

bool PictureEditor::exportPdf(const QVariantList &annotations, const QUrl &target)
{
    load();
    const QImage image = flattened(annotations);
    if (image.isNull()) {
        return false;
    }
    // A page of the picture's size: its dots per inch, or 72 (a pixel a point).
    const qreal dpi = image.dotsPerMeterX() > 0 ? image.dotsPerMeterX() * 0.0254 : 72;
    const QSizeF points(image.width() * 72 / dpi, image.height() * 72 / dpi);
    QPdfWriter writer(target.toLocalFile());
    writer.setCreator(QStringLiteral("Preview"));
    writer.setTitle(QFileInfo(m_source.toLocalFile()).completeBaseName());
    writer.setResolution(72);
    writer.setPageSize(QPageSize(points, QPageSize::Point, QString(), QPageSize::ExactMatch));
    writer.setPageMargins(QMarginsF(0, 0, 0, 0));
    QPainter painter;
    if (!painter.begin(&writer)) {
        return false;
    }
    painter.drawImage(QRectF(QPointF(0, 0), points), image);
    painter.end();
    return true;
}

void PictureEditor::copyArea(const QRect &area)
{
    load();
    const QRect inside = area.intersected(m_image.rect());
    if (!inside.isEmpty()) {
        QGuiApplication::clipboard()->setImage(m_image.copy(inside));
    }
}

QImage PictureEditor::imageFor(const QString &id, bool mask, const QSize &requested)
{
    QMutexLocker lock(&registryLock);
    PictureEditor *editor = registry.value(id);
    if (!editor) {
        return {};
    }
    QImage image = mask ? editor->m_mask : (editor->m_preview.isNull() ? editor->m_image : editor->m_preview);
    lock.unlock();
    if (requested.isValid() && !image.isNull() && (requested.width() < image.width() || requested.height() < image.height())) {
        image = image.scaled(requested, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    return image;
}

PictureProvider::PictureProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

QImage PictureProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    // "<editor>/<revision>" or "<editor>/mask/<revision>".
    const QStringList parts = id.split(QLatin1Char('/'));
    const QImage image = PictureEditor::imageFor(parts.value(0), parts.value(1) == QLatin1String("mask"), requestedSize);
    if (size) {
        *size = image.size();
    }
    return image;
}
