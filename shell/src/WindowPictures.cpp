#include "WindowPictures.h"

#include "Screenshot.h"

#include <QPointer>

namespace
{
// As large as the Dock ever draws one: an icon of 128 twice over on a dense screen.
const int largest = 512;

// The window manager's names are in braces, which an address does not carry as they are.
QString plain(const QString &window)
{
    QString name = window;
    return name.remove(QLatin1Char('{')).remove(QLatin1Char('}'));
}

class Provider : public QQuickImageProvider
{
public:
    explicit Provider(std::shared_ptr<WindowPictures::Store> store)
        : QQuickImageProvider(QQuickImageProvider::Image)
        , m_store(std::move(store))
    {
    }

    QImage requestImage(const QString &id, QSize *size, const QSize &) override
    {
        const QReadLocker reading(&m_store->lock);
        const QImage picture = m_store->pictures.value(id.section(QLatin1Char('?'), 0, 0));
        if (size) {
            *size = picture.size();
        }
        return picture;
    }

private:
    std::shared_ptr<WindowPictures::Store> m_store;
};
}

WindowPictures::WindowPictures(Screenshot *screenshot, QObject *parent)
    : QObject(parent)
    , m_screenshot(screenshot)
    , m_store(std::make_shared<Store>())
{
}

QQuickImageProvider *WindowPictures::provider() const
{
    return new Provider(m_store);
}

void WindowPictures::take(const QString &window)
{
    if (window.isEmpty()) {
        return;
    }
    QPointer<WindowPictures> self(this);
    m_screenshot->pictureOf(window, [self, window](const QImage &picture) {
        if (!self || picture.isNull()) {
            return;
        }
        QImage small = picture.scaled(largest, largest, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        small.setDevicePixelRatio(1);
        {
            const QWriteLocker writing(&self->m_store->lock);
            self->m_store->pictures.insert(plain(window), small);
        }
        ++self->m_revision;
        Q_EMIT self->changed();
    });
}

void WindowPictures::drop(const QString &window)
{
    {
        const QWriteLocker writing(&m_store->lock);
        if (m_store->pictures.remove(plain(window)) == 0) {
            return;
        }
    }
    ++m_revision;
    Q_EMIT changed();
}

QString WindowPictures::address(const QString &window) const
{
    const QReadLocker reading(&m_store->lock);
    const QString name = plain(window);
    return m_store->pictures.contains(name) ? QStringLiteral("image://window/%1?%2").arg(name).arg(m_revision) : QString();
}
