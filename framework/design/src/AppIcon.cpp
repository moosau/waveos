#include "AppIcon.h"

#include <QFile>
#include <QGuiApplication>
#include <QPainter>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTextStream>

AppIcon::AppIcon(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    resolve();
}

QString AppIcon::name() const
{
    return m_name;
}

void AppIcon::setName(const QString &name)
{
    if (m_name == name) {
        return;
    }
    m_name = name;
    resolve();
    Q_EMIT nameChanged();
}

bool AppIcon::valid() const
{
    return !m_icon.isNull();
}

QIcon AppIcon::programIcon()
{
    const QIcon window = QGuiApplication::windowIcon();
    if (!window.isNull()) {
        return window;
    }
    // The Icon= line of the program's desktop file.
    const QString desktop = QGuiApplication::desktopFileName();
    if (desktop.isEmpty()) {
        return {};
    }
    const QString path = QStandardPaths::locate(QStandardPaths::ApplicationsLocation, desktop + QStringLiteral(".desktop"));
    QFile file(path);
    if (path.isEmpty() || !file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    QTextStream in(&file);
    bool entry = false;
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        if (line.startsWith(QLatin1Char('['))) {
            entry = line == QStringLiteral("[Desktop Entry]");
        } else if (entry && line.startsWith(QStringLiteral("Icon="))) {
            const QString icon = line.mid(5).trimmed();
            return icon.startsWith(QLatin1Char('/')) ? QIcon(icon) : QIcon::fromTheme(icon);
        }
    }
    return {};
}

void AppIcon::resolve()
{
    const bool was = valid();
    if (m_name.isEmpty()) {
        m_icon = programIcon();
    } else if (m_name.startsWith(QLatin1Char('/'))) {
        m_icon = QIcon(m_name);
    } else {
        m_icon = QIcon::fromTheme(m_name);
    }
    if (valid() != was) {
        Q_EMIT validChanged();
    }
    update();
}

void AppIcon::paint(QPainter *painter)
{
    if (m_icon.isNull()) {
        return;
    }
    const qreal ratio = window() ? window()->effectiveDevicePixelRatio() : 1.0;
    const QSize logical = size().toSize();
    const QPixmap pixmap = m_icon.pixmap(logical, ratio);
    painter->setRenderHint(QPainter::SmoothPixmapTransform);
    painter->drawPixmap(QRectF(QPointF(0, 0), size()), pixmap, QRectF(pixmap.rect()));
}
