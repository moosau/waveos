#include "Icons.h"

#include <KIO/PreviewJob>

#include <QColor>
#include <QDir>
#include <QFile>
#include <QIcon>
#include <QImageReader>
#include <QMimeDatabase>
#include <QPainter>
#include <QSettings>

namespace
{
// The side of the pictures made of files' content: enough for the largest icon view.
const int thumbnailSide = 256;

QString configuredTheme()
{
    const QStringList files{
        QDir::homePath() + QStringLiteral("/.config/kdeglobals"),
        QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"),
        QStringLiteral("/etc/xdg/kdeglobals"),
    };
    for (const QString &file : files) {
        if (!QFile::exists(file)) {
            continue;
        }
        QSettings settings(file, QSettings::IniFormat);
        settings.beginGroup(QStringLiteral("Icons"));
        const QString theme = settings.value(QStringLiteral("Theme")).toString();
        if (!theme.isEmpty()) {
            return theme;
        }
    }
    return QStringLiteral("WaveOS");
}
}

void setUpIconTheme()
{
    if (QIcon::themeName().isEmpty() || QIcon::themeName() == QLatin1String("hicolor")) {
        QIcon::setThemeName(configuredTheme());
    }
    if (QIcon::fallbackThemeName().isEmpty() || QIcon::fallbackThemeName() == QLatin1String("hicolor")) {
        QIcon::setFallbackThemeName(QIcon::themeName().contains(QStringLiteral("dark"), Qt::CaseInsensitive)
                                        ? QStringLiteral("breeze-dark")
                                        : QStringLiteral("breeze"));
    }
}

ThemeIconProvider::ThemeIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Pixmap)
{
}

QPixmap ThemeIconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize)
{
    const QSize wanted = requestedSize.isValid() && !requestedSize.isEmpty() ? requestedSize : QSize(64, 64);
    // The color is part of the provider URL so a change invalidates only folders.
    const bool tinted = id.startsWith(QStringLiteral("tint/"));
    const QColor tint = tinted ? QColor(QLatin1Char('#') + id.section(QLatin1Char('/'), 1, 1)) : QColor();
    const QString name = QUrl::fromPercentEncoding((tinted ? id.section(QLatin1Char('/'), 2) : id).toUtf8());
    QIcon icon;
    if (name.startsWith(QLatin1Char('/'))) {
        icon = QIcon(name);
    } else {
        icon = QIcon::fromTheme(name);
        if (icon.isNull()) {
            // A kind of file the theme has no icon for: its generic kind's, or a page.
            const QMimeType type = QMimeDatabase().mimeTypeForName(name.section(QLatin1Char('-'), 0, 0)
                                                                    + QLatin1Char('/')
                                                                    + name.section(QLatin1Char('-'), 1));
            if (type.isValid()) {
                icon = QIcon::fromTheme(type.genericIconName());
            }
        }
        if (icon.isNull()) {
            icon = QIcon::fromTheme(QStringLiteral("text-x-generic"), QIcon::fromTheme(QStringLiteral("unknown")));
        }
    }
    QPixmap pixmap = icon.pixmap(wanted);
    if (tint.isValid() && !pixmap.isNull()) {
        QImage image = pixmap.toImage().convertToFormat(QImage::Format_ARGB32);
        for (int y = 0; y < image.height(); ++y) {
            auto row = reinterpret_cast<QRgb *>(image.scanLine(y));
            for (int x = 0; x < image.width(); ++x) {
                const QColor pixel = QColor::fromRgba(row[x]);
                if (pixel.alpha() && pixel.hsvSaturation() > 20) {
                    row[x] = QColor::fromHsv(tint.hsvHue(), tint.hsvSaturation() * pixel.hsvSaturation() / 255,
                                             pixel.value(), pixel.alpha()).rgba();
                }
            }
        }
        pixmap = QPixmap::fromImage(image);
    }
    if (pixmap.isNull()) {
        pixmap = QPixmap(wanted);
        pixmap.fill(Qt::transparent);
    }
    if (size) {
        *size = pixmap.size();
    }
    return pixmap;
}

SymbolProvider::SymbolProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

QImage SymbolProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    // "name/AARRGGBB"
    const QString name = id.section(QLatin1Char('/'), 0, 0);
    const QString hex = id.section(QLatin1Char('/'), 1, 1);
    const QColor color = hex.isEmpty() ? QColor(Qt::black) : QColor(QLatin1Char('#') + hex);
    const QSize wanted = requestedSize.isValid() && !requestedSize.isEmpty() ? requestedSize : QSize(32, 32);

    QImageReader reader(QStringLiteral(":/icons/%1.svg").arg(name));
    const QSize natural = reader.size().isValid() ? reader.size() : wanted;
    reader.setScaledSize(natural.scaled(wanted, Qt::KeepAspectRatio));
    QImage shape = reader.read();
    if (shape.isNull()) {
        shape = QImage(wanted, QImage::Format_ARGB32_Premultiplied);
        shape.fill(Qt::transparent);
    }
    QImage image(shape.size(), QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    {
        QPainter painter(&image);
        painter.drawImage(0, 0, shape);
        painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
        painter.fillRect(image.rect(), color);
    }
    if (size) {
        *size = image.size();
    }
    return image;
}

Thumbnails *Thumbnails::self()
{
    static Thumbnails *instance = new Thumbnails;
    return instance;
}

Thumbnails::Thumbnails()
{
    // Asked for together: one job for all the items a view shows at once.
    m_batch.setSingleShot(true);
    m_batch.setInterval(30);
    connect(&m_batch, &QTimer::timeout, this, &Thumbnails::startJob);
}

bool Thumbnails::canMake(const KFileItem &item)
{
    if (item.isDir() || item.isNull()) {
        return false;
    }
    const QString type = item.mimetype();
    return type.startsWith(QLatin1String("image/")) || type.startsWith(QLatin1String("video/"))
        || type == QLatin1String("application/pdf") || type == QLatin1String("application/postscript")
        || type.startsWith(QLatin1String("application/vnd.oasis.opendocument"));
}

void Thumbnails::request(const KFileItem &item)
{
    if (!canMake(item) || m_asked.contains(item.url())) {
        return;
    }
    m_asked.insert(item.url());
    m_waiting.append(item);
    m_batch.start();
}

void Thumbnails::startJob()
{
    if (m_waiting.isEmpty()) {
        return;
    }
    const QStringList plugins = KIO::PreviewJob::availablePlugins();
    auto *job = KIO::filePreview(m_waiting, QSize(thumbnailSide, thumbnailSide), &plugins);
    m_waiting.clear();
    job->setScaleType(KIO::PreviewJob::ScaledAndCached);
    job->setIgnoreMaximumSize(false);
    connect(job, &KIO::PreviewJob::gotPreview, this, [this](const KFileItem &item, const QPixmap &preview) {
        {
            QMutexLocker locker(&m_lock);
            const int id = ++m_lastId;
            m_ids.insert(item.url(), id);
            m_images.insert(id, preview.toImage());
        }
        Q_EMIT ready(item.url());
    });
}

QString Thumbnails::source(const QUrl &url) const
{
    QMutexLocker locker(&m_lock);
    const int id = m_ids.value(url);
    return id ? QStringLiteral("image://thumb/%1").arg(id) : QString();
}

QImage Thumbnails::image(int id) const
{
    QMutexLocker locker(&m_lock);
    return m_images.value(id);
}

ThumbnailProvider::ThumbnailProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

QImage ThumbnailProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize)
{
    QImage image = Thumbnails::self()->image(id.toInt());
    if (image.isNull()) {
        image = QImage(1, 1, QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::transparent);
    } else if (requestedSize.isValid() && !requestedSize.isEmpty()
               && (image.width() > requestedSize.width() || image.height() > requestedSize.height())) {
        image = image.scaled(requestedSize, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    if (size) {
        *size = image.size();
    }
    return image;
}
