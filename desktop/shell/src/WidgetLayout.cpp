#include "WidgetLayout.h"

#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>

namespace
{
// The sizes a widget comes in (DesktopWidgets.qml): one cell of the grid, two across, or
// two across and two down. A layout written before there were sizes has none, and its
// widgets are small, as they then all were.
QString sizeOf(const QString &size)
{
    static const QStringList sizes{QStringLiteral("small"), QStringLiteral("medium"), QStringLiteral("large")};
    return sizes.contains(size) ? size : QStringLiteral("small");
}
}

WidgetLayout::WidgetLayout(QObject *parent)
    : QObject(parent)
{
    load();
}

void WidgetLayout::load()
{
    m_widgets.clear();
    m_placed = false;
    QFile file(path());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll());
    if (!document.isObject()) {
        return;
    }
    // Only what is understood is kept: a widget of a kind this shell does not have is
    // left out by the desktop, which draws nothing for it.
    for (const QJsonValue &value : document.object().value(QStringLiteral("widgets")).toArray()) {
        const QJsonObject widget = value.toObject();
        if (!widget.value(QStringLiteral("kind")).isString()) {
            continue;
        }
        m_widgets.append(QVariantMap{
            {QStringLiteral("kind"), widget.value(QStringLiteral("kind")).toString()},
            {QStringLiteral("column"), widget.value(QStringLiteral("column")).toInt()},
            {QStringLiteral("row"), widget.value(QStringLiteral("row")).toInt()},
            {QStringLiteral("size"), sizeOf(widget.value(QStringLiteral("size")).toString())},
            // What its own options say (WidgetEditor.qml): a time zone, cities, a place.
            {QStringLiteral("options"), widget.value(QStringLiteral("options")).toObject().toVariantMap()},
        });
    }
    m_placed = true;
}

QString WidgetLayout::path() const
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/waveos/") + m_file;
}

QString WidgetLayout::file() const
{
    return m_file;
}

void WidgetLayout::setFile(const QString &file)
{
    if (file == m_file || file.isEmpty()) {
        return;
    }
    m_file = file;
    load();
    Q_EMIT fileChanged();
    Q_EMIT changed();
}

QVariantList WidgetLayout::widgets() const
{
    return m_widgets;
}

bool WidgetLayout::placed() const
{
    return m_placed;
}

void WidgetLayout::save(const QVariantList &widgets)
{
    QJsonArray list;
    QVariantList kept;
    for (const QVariant &value : widgets) {
        const QVariantMap widget = value.toMap();
        const QVariantMap entry{
            {QStringLiteral("kind"), widget.value(QStringLiteral("kind")).toString()},
            {QStringLiteral("column"), widget.value(QStringLiteral("column")).toInt()},
            {QStringLiteral("row"), widget.value(QStringLiteral("row")).toInt()},
            {QStringLiteral("size"), sizeOf(widget.value(QStringLiteral("size")).toString())},
            {QStringLiteral("options"), widget.value(QStringLiteral("options")).toMap()},
        };
        kept.append(entry);
        list.append(QJsonObject::fromVariantMap(entry));
    }
    QDir().mkpath(QFileInfo(path()).absolutePath());
    QSaveFile file(path());
    const QByteArray data = QJsonDocument(QJsonObject{{QStringLiteral("widgets"), list}}).toJson();
    if (!file.open(QIODevice::WriteOnly) || file.write(data) != data.size() || !file.commit()) {
        qWarning() << "Could not save widget layout" << path() << file.errorString();
        return;
    }
    m_widgets = kept;
    m_placed = true;
    Q_EMIT changed();
}
