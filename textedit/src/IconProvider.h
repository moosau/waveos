#pragma once

#include <QIcon>
#include <QQuickImageProvider>

// image://icon/<name>: an icon of the system's icon theme, by name; the window's title
// shows the document's (its file type's) beside its name.
class IconProvider : public QQuickImageProvider
{
public:
    IconProvider()
        : QQuickImageProvider(QQuickImageProvider::Pixmap)
    {
    }

    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override
    {
        const int side = requestedSize.isValid() ? qMax(requestedSize.width(), requestedSize.height()) : 32;
        QIcon icon = QIcon::fromTheme(id);
        if (icon.isNull()) {
            icon = QIcon::fromTheme(QStringLiteral("text-x-generic"));
        }
        const QPixmap pixmap = icon.pixmap(QSize(side, side));
        if (size) {
            *size = pixmap.size();
        }
        return pixmap;
    }
};
