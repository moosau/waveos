#include "Editor.h"
#include "Library.h"
#include "Render.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QTransform>

namespace
{
// The editor works on a copy at most this many pixels across, and the filters' thumbnails on
// one of this.
constexpr int editSide = 1600;
constexpr int filterSide = 200;
}

Editor::Editor(Library *library, QObject *parent)
    : QObject(parent)
    , m_library(library)
{
    m_renderSoon.setSingleShot(true);
    m_renderSoon.setInterval(10);
    connect(&m_renderSoon, &QTimer::timeout, this, &Editor::render);
}

QVariantMap Editor::adjust() const
{
    return m_edits.value(QStringLiteral("adjust")).toObject().toVariantMap();
}

QString Editor::filter() const
{
    return m_edits.value(QStringLiteral("filter")).toString();
}

int Editor::rotation() const
{
    return m_edits.value(QStringLiteral("rotate")).toInt();
}

bool Editor::flipped() const
{
    return m_edits.value(QStringLiteral("flip")).toBool();
}

QVariantList Editor::crop() const
{
    const QJsonArray c = m_edits.value(QStringLiteral("crop")).toArray();
    if (c.size() != 4) {
        return {0.0, 0.0, 1.0, 1.0};
    }
    return c.toVariantList();
}

bool Editor::edited() const
{
    return Render::isEdited(m_edits);
}

bool Editor::changedSinceStart() const
{
    return m_edits != m_startEdits;
}

double Editor::turnedAspect() const
{
    QMutexLocker lock(&m_lock);
    return m_turned.isNull() || m_turned.height() == 0 ? 1.0 : double(m_turned.width()) / m_turned.height();
}

QString Editor::previewUrl() const
{
    return m_path.isEmpty() ? QString() : QStringLiteral("image://edit/view/%1").arg(m_revision);
}

QString Editor::uncroppedUrl() const
{
    return m_path.isEmpty() ? QString() : QStringLiteral("image://edit/uncropped/%1").arg(m_revision);
}

QStringList Editor::filters() const
{
    return Render::filters();
}

QString Editor::filterName(const QString &filter) const
{
    return Render::filterName(filter);
}

QString Editor::filterUrl(const QString &filter) const
{
    // The filters' thumbnails change only when the picture or its adjustments do.
    return QStringLiteral("image://edit/filter/%1/%2/%3")
        .arg(filter.isEmpty() ? QStringLiteral("none") : filter)
        .arg(qHash(QJsonDocument(m_edits.value(QStringLiteral("adjust")).toObject()).toJson()) ^ qHash(m_path))
        .arg(rotation() + (flipped() ? 1000 : 0));
}

void Editor::begin(const QString &path)
{
    m_path = path;
    m_edits = QJsonDocument::fromJson(m_library->edits(path).toUtf8()).object();
    m_startEdits = m_edits;
    m_history.clear();
    {
        QMutexLocker lock(&m_lock);
        m_base = Render::read(path, editSide);
        if (m_base.format() != QImage::Format_ARGB32 && m_base.format() != QImage::Format_RGB32) {
            m_base = m_base.convertToFormat(m_base.hasAlphaChannel() ? QImage::Format_ARGB32 : QImage::Format_RGB32);
        }
        m_small = m_base.scaled(filterSide, filterSide, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        m_turned = QImage();
    }
    Q_EMIT started();
    Q_EMIT changed();
    render();
}

void Editor::change(const QJsonObject &edits)
{
    if (edits == m_edits) {
        return;
    }
    m_history.append(m_edits);
    if (m_history.size() > 200) {
        m_history.removeFirst();
    }
    m_edits = edits;
    Q_EMIT changed();
    m_renderSoon.start();
}

void Editor::setAdjust(const QString &name, double value)
{
    QJsonObject edits = m_edits;
    QJsonObject adjust = edits.value(QStringLiteral("adjust")).toObject();
    if (qAbs(value) < 0.005) {
        adjust.remove(name);
    } else {
        adjust.insert(name, value);
    }
    if (adjust.isEmpty()) {
        edits.remove(QStringLiteral("adjust"));
    } else {
        edits.insert(QStringLiteral("adjust"), adjust);
    }
    // A slider dragged is one change for Undo, not one for each step.
    if (!m_history.isEmpty() && m_history.last().value(QStringLiteral("adjust")).toObject().keys() == adjust.keys()
        && m_history.last().value(QStringLiteral("adjust")).toObject().contains(name)) {
        m_edits = edits;
        Q_EMIT changed();
        m_renderSoon.start();
        return;
    }
    change(edits);
}

void Editor::resetAdjust(const QStringList &names)
{
    QJsonObject edits = m_edits;
    QJsonObject adjust = edits.value(QStringLiteral("adjust")).toObject();
    for (const QString &name : names) {
        adjust.remove(name);
    }
    if (adjust.isEmpty()) {
        edits.remove(QStringLiteral("adjust"));
    } else {
        edits.insert(QStringLiteral("adjust"), adjust);
    }
    change(edits);
}

void Editor::setFilter(const QString &filter)
{
    QJsonObject edits = m_edits;
    if (filter.isEmpty()) {
        edits.remove(QStringLiteral("filter"));
    } else {
        edits.insert(QStringLiteral("filter"), filter);
    }
    change(edits);
}

void Editor::rotate(int degrees)
{
    QJsonObject edits = m_edits;
    // A mirrored picture is turned before it is mirrored: to turn what is seen one way, the
    // picture under the mirror turns the other.
    edits.insert(QStringLiteral("rotate"), (((rotation() + (flipped() ? -degrees : degrees)) % 360) + 360) % 360);
    const QJsonArray c = edits.value(QStringLiteral("crop")).toArray();
    if (c.size() == 4) {
        const double x = c[0].toDouble(), y = c[1].toDouble(), w = c[2].toDouble(), h = c[3].toDouble();
        edits.insert(QStringLiteral("crop"), degrees < 0 ? QJsonArray{y, 1 - x - w, h, w} : QJsonArray{1 - y - h, x, h, w});
    }
    change(edits);
}

void Editor::flip()
{
    QJsonObject edits = m_edits;
    edits.insert(QStringLiteral("flip"), !flipped());
    const QJsonArray c = edits.value(QStringLiteral("crop")).toArray();
    if (c.size() == 4) {
        // The picture is mirrored after it is turned, so the crop mirrors across what is seen.
        const double x = c[0].toDouble(), y = c[1].toDouble(), w = c[2].toDouble(), h = c[3].toDouble();
        edits.insert(QStringLiteral("crop"), QJsonArray{1 - x - w, y, w, h});
    }
    change(edits);
}

void Editor::setCrop(double x, double y, double w, double h)
{
    QJsonObject edits = m_edits;
    x = qBound(0.0, x, 1.0);
    y = qBound(0.0, y, 1.0);
    w = qBound(0.01, w, 1.0 - x);
    h = qBound(0.01, h, 1.0 - y);
    if (x < 0.001 && y < 0.001 && w > 0.999 && h > 0.999) {
        edits.remove(QStringLiteral("crop"));
    } else {
        edits.insert(QStringLiteral("crop"), QJsonArray{x, y, w, h});
    }
    change(edits);
}

void Editor::resetCrop()
{
    QJsonObject edits = m_edits;
    edits.remove(QStringLiteral("crop"));
    edits.remove(QStringLiteral("rotate"));
    edits.remove(QStringLiteral("flip"));
    change(edits);
}

void Editor::undo()
{
    if (m_history.isEmpty()) {
        return;
    }
    m_edits = m_history.takeLast();
    Q_EMIT changed();
    m_renderSoon.start();
}

void Editor::revertToOriginal()
{
    change(QJsonObject());
}

void Editor::done()
{
    if (!m_path.isEmpty() && m_edits != m_startEdits) {
        m_library->setEdits(m_path, QString::fromUtf8(QJsonDocument(m_edits).toJson(QJsonDocument::Compact)));
    }
    cancel();
}

void Editor::cancel()
{
    m_path.clear();
    m_history.clear();
    {
        QMutexLocker lock(&m_lock);
        m_base = m_small = m_turned = m_preview = m_uncropped = QImage();
    }
    Q_EMIT started();
}

void Editor::render()
{
    {
        QMutexLocker lock(&m_lock);
        if (m_base.isNull()) {
            return;
        }
        QJsonObject geometry;
        for (const char *key : {"rotate", "flip"}) {
            if (m_edits.contains(QLatin1String(key))) {
                geometry.insert(QLatin1String(key), m_edits.value(QLatin1String(key)));
            }
        }
        m_turned = Render::geometry(m_base, geometry, false);
        m_uncropped = Render::colour(m_turned, m_edits);
        const QJsonArray c = m_edits.value(QStringLiteral("crop")).toArray();
        if (c.size() == 4) {
            const QRect r(qRound(c[0].toDouble() * m_uncropped.width()), qRound(c[1].toDouble() * m_uncropped.height()),
                          qRound(c[2].toDouble() * m_uncropped.width()), qRound(c[3].toDouble() * m_uncropped.height()));
            m_preview = m_uncropped.copy(r.intersected(m_uncropped.rect()));
        } else {
            m_preview = m_uncropped;
        }
    }
    ++m_revision;
    Q_EMIT rendered();
    Q_EMIT changed();
}

QImage Editor::image(const QString &id, const QSize &requested)
{
    QMutexLocker lock(&m_lock);
    QImage image;
    if (id.startsWith(QLatin1String("view/"))) {
        image = m_preview;
    } else if (id.startsWith(QLatin1String("uncropped/"))) {
        image = m_uncropped;
    } else if (id.startsWith(QLatin1String("filter/"))) {
        const QString name = id.section(QLatin1Char('/'), 1, 1);
        if (m_small.isNull()) {
            return {};
        }
        QJsonObject edits = m_edits;
        edits.remove(QStringLiteral("crop"));
        if (name == QLatin1String("none")) {
            edits.remove(QStringLiteral("filter"));
        } else {
            edits.insert(QStringLiteral("filter"), name);
        }
        const QImage small = m_small;
        lock.unlock();
        image = Render::apply(small, edits, false);
    }
    if (!image.isNull() && requested.isValid() && requested.width() > 0 && requested.height() > 0
        && (image.width() > requested.width() || image.height() > requested.height())) {
        image = image.scaled(requested, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    return image;
}
