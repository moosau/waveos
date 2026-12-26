#include "ControlLayout.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>

ControlLayout::ControlLayout(QObject *parent)
    : QObject(parent)
{
    QFile file(path());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll());
    if (!document.isObject() || !document.object().value(QStringLiteral("controls")).isArray()) {
        return;
    }
    // A control this shell does not know is kept in the list but drawn by nothing, so a
    // newer shell's layout survives an older one.
    for (const QJsonValue &value : document.object().value(QStringLiteral("controls")).toArray()) {
        if (value.isString() && !m_controls.contains(value.toString())) {
            m_controls.append(value.toString());
        }
    }
    // An older shell's file has none.
    const QJsonObject sizes = document.object().value(QStringLiteral("sizes")).toObject();
    for (auto size = sizes.constBegin(); size != sizes.constEnd(); ++size) {
        if (size.value().isString()) {
            m_sizes.insert(size.key(), size.value().toString());
        }
    }
    m_placed = true;
}

QString ControlLayout::path()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/waveos/controlcenter.json");
}

QStringList ControlLayout::controls() const
{
    return m_controls;
}

bool ControlLayout::placed() const
{
    return m_placed;
}

QVariantMap ControlLayout::sizes() const
{
    return m_sizes;
}

void ControlLayout::save(const QStringList &controls, const QVariantMap &sizes)
{
    QStringList kept;
    for (const QString &control : controls) {
        if (!control.isEmpty() && !kept.contains(control)) {
            kept.append(control);
        }
    }
    if (m_placed && kept == m_controls && sizes == m_sizes) {
        return;
    }
    m_controls = kept;
    m_sizes = sizes;
    m_placed = true;
    Q_EMIT changed();

    QDir().mkpath(QFileInfo(path()).absolutePath());
    QSaveFile file(path());
    if (file.open(QIODevice::WriteOnly)) {
        QJsonObject layout{{QStringLiteral("controls"), QJsonArray::fromStringList(kept)}};
        if (!sizes.isEmpty()) {
            layout.insert(QStringLiteral("sizes"), QJsonObject::fromVariantMap(sizes));
        }
        file.write(QJsonDocument(layout).toJson());
        file.commit();
    }
}
