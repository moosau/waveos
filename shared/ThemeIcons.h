#pragma once

#include <QQuickImageProvider>

// Lets the interface show an icon of the system's icon set by name:
//   Image { source: "image://icon/audio-volume-high-symbolic" }
class ThemeIcons : public QQuickImageProvider
{
public:
    ThemeIcons();

    QPixmap requestPixmap(const QString &name, QSize *size, const QSize &requestedSize) override;
};
