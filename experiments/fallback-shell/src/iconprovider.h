#pragma once

#include <QQuickImageProvider>

// Serves themed application icons plus WaveOS' own generated dock/logo icons
// through image://waveos/<name>. QML Image supplies sourceSize so pixmaps are
// rasterised crisply at the requested resolution.
class IconProvider : public QQuickImageProvider
{
public:
    IconProvider();

    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;
};
