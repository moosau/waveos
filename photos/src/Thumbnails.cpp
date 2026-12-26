#include "Thumbnails.h"
#include "Library.h"
#include "Render.h"

#include <KFileItem>
#include <KIO/PreviewJob>

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QFileInfo>
#include <QImageWriter>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QPointer>
#include <QRunnable>
#include <QUrl>

namespace
{
// The two sizes kept on disk: one for the grid zoomed out, one for it zoomed in and the
// Years and Months cards.
constexpr int smallSide = 256;
constexpr int largeSide = 768;

const QSet<QString> videoSuffixes = {QStringLiteral("mp4"), QStringLiteral("m4v"), QStringLiteral("mov"), QStringLiteral("webm"),
                                     QStringLiteral("mkv"), QStringLiteral("avi"), QStringLiteral("3gp"), QStringLiteral("ogv")};

class Response : public QQuickImageResponse
{
public:
    QQuickTextureFactory *textureFactory() const override
    {
        return QQuickTextureFactory::textureFactoryForImage(m_image);
    }
    QString errorString() const override
    {
        return m_image.isNull() ? QStringLiteral("no picture") : QString();
    }
    void finish(const QImage &image)
    {
        m_image = image;
        Q_EMIT finished();
    }

private:
    QImage m_image;
};

QString cacheFile(const QString &path, const QString &edits, int side)
{
    const QFileInfo info(path);
    QCryptographicHash hash(QCryptographicHash::Sha1);
    hash.addData(path.toUtf8());
    hash.addData(QByteArray::number(info.lastModified().toMSecsSinceEpoch()));
    hash.addData(QByteArray::number(info.size()));
    hash.addData(edits.toUtf8());
    return Library::thumbnailFolder() + QLatin1Char('/') + QString::number(side) + QLatin1Char('/') + QString::fromLatin1(hash.result().toHex())
        + QStringLiteral(".jpg");
}

QImage fitted(const QImage &image, const QSize &requested)
{
    if (image.isNull() || !requested.isValid() || (requested.width() <= 0 && requested.height() <= 0)) {
        return image;
    }
    QSize target = image.size();
    target.scale(requested.width() > 0 ? requested.width() : INT_MAX, requested.height() > 0 ? requested.height() : INT_MAX,
                 Qt::KeepAspectRatio);
    if (target.width() >= image.width()) {
        return image;
    }
    return image.scaled(target, Qt::KeepAspectRatio, Qt::SmoothTransformation);
}

class Job : public QRunnable
{
public:
    Job(Response *response, QString path, QSize requested, bool full)
        : m_response(response)
        , m_path(std::move(path))
        , m_requested(requested)
        , m_full(full)
    {
    }

    void run() override
    {
        const QString edits = Library::editsFor(m_path);
        const QJsonObject object = QJsonDocument::fromJson(edits.toUtf8()).object();
        if (m_full) {
            const int bound = qMax(m_requested.width(), m_requested.height());
            m_response->finish(Render::load(m_path, bound > 0 ? bound : 0, object));
            return;
        }
        const int want = qMax(m_requested.width(), m_requested.height());
        const int side = want > 0 && want <= smallSide ? smallSide : largeSide;
        const QString file = cacheFile(m_path, edits, side);
        QImage image(file);
        if (image.isNull()) {
            image = Render::load(m_path, side, object);
            if (!image.isNull()) {
                QDir().mkpath(QFileInfo(file).absolutePath());
                if (image.hasAlphaChannel()) {
                    // Kept as a JPEG: see-through parts go white, as Photos shows them.
                    QImage flat(image.size(), QImage::Format_RGB32);
                    flat.fill(Qt::white);
                    QPainter(&flat).drawImage(0, 0, image);
                    image = flat;
                }
                QImageWriter writer(file + QStringLiteral(".part"), "jpg");
                writer.setQuality(85);
                if (writer.write(image)) {
                    QFile::remove(file);
                    QFile::rename(file + QStringLiteral(".part"), file);
                }
            }
        }
        m_response->finish(fitted(image, m_requested));
    }

private:
    Response *m_response;
    QString m_path;
    QSize m_requested;
    bool m_full;
};

// A video's frame, from KIO's thumbnailers, which keep their own cache.
void videoThumbnail(Response *response, const QString &path, QSize requested)
{
    QPointer<Response> guard(response);
    QMetaObject::invokeMethod(qApp, [guard, path, requested] {
        if (!guard) {
            return;
        }
        static const QStringList plugins = KIO::PreviewJob::availablePlugins();
        KFileItemList items{KFileItem(QUrl::fromLocalFile(path))};
        auto *job = new KIO::PreviewJob(items, QSize(largeSide, largeSide), &plugins);
        auto done = std::make_shared<bool>(false);
        QObject::connect(job, &KIO::PreviewJob::gotPreview, qApp, [guard, done, requested](const KFileItem &, const QPixmap &pixmap) {
            *done = true;
            if (guard) {
                guard->finish(fitted(pixmap.toImage(), requested));
            }
        });
        QObject::connect(job, &KJob::result, qApp, [guard, done] {
            if (!*done && guard) {
                QImage blank(16, 9, QImage::Format_RGB32);
                blank.fill(QColor(40, 40, 40));
                guard->finish(blank);
            }
        });
        job->start();
    }, Qt::QueuedConnection);
}
}

ThumbnailProvider::ThumbnailProvider(bool full)
    : m_full(full)
{
    m_pool.setMaxThreadCount(qMax(2, QThread::idealThreadCount()));
}

QQuickImageResponse *ThumbnailProvider::requestImageResponse(const QString &id, const QSize &requestedSize)
{
    auto *response = new Response;
    const int slash = id.indexOf(QLatin1Char('/'));
    const QString path = QUrl::fromPercentEncoding(id.mid(slash + 1).toUtf8());
    if (videoSuffixes.contains(QFileInfo(path).suffix().toLower())) {
        videoThumbnail(response, path, requestedSize);
    } else {
        m_pool.start(new Job(response, path, requestedSize, m_full));
    }
    return response;
}
