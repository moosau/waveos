#include "WidgetData.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QThreadPool>
#include <QTimeZone>
#include <QUrl>

#include <algorithm>

namespace
{
// Enough pictures to change every day for years; a larger library is not walked further.
const int mostPhotos = 2000;
}

WidgetData::WidgetData(QObject *parent)
    : QObject(parent)
{
    refresh();
}

void WidgetData::refresh()
{
    findPhotos();
    readLocation();
}

void WidgetData::findPhotos()
{
    const QString pictures = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    // Walked away from the interface's thread: a library on a slow disc takes a while.
    QThreadPool::globalInstance()->start([this, pictures] {
        QStringList found;
        QDirIterator walk(pictures, {QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"), QStringLiteral("*.png"), QStringLiteral("*.webp")},
                          QDir::Files | QDir::Readable, QDirIterator::Subdirectories);
        while (walk.hasNext() && found.size() < mostPhotos) {
            const QString path = walk.next();
            const QString relative = QDir(pictures).relativeFilePath(path);
            if (relative.startsWith(QLatin1String("Screenshots/"), Qt::CaseInsensitive)
                || walk.fileName().startsWith(QLatin1String("Screenshot"), Qt::CaseInsensitive)) {
                continue;
            }
            found.append(QUrl::fromLocalFile(path).toString());
        }
        std::sort(found.begin(), found.end());
        QMetaObject::invokeMethod(this, [this, found] {
            if (found != m_photos) {
                m_photos = found;
                Q_EMIT photosChanged();
            }
        });
    });
}

void WidgetData::readLocation()
{
    // knighttimed keeps where GeoClue last put the computer in its state file, which it
    // writes for Night Shift's sunset and sunrise.
    const QString state = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation) + QStringLiteral("/knighttimestaterc");
    const KSharedConfigPtr config = KSharedConfig::openConfig(state, KConfig::SimpleConfig);
    config->reparseConfiguration();
    const KConfigGroup found(config, QStringLiteral("AutomaticLocation"));
    QVariantMap location;
    if (found.readEntry("Available", false) && found.hasKey("Latitude") && found.hasKey("Longitude")) {
        location = {
            {QStringLiteral("latitude"), found.readEntry("Latitude", 0.0)},
            {QStringLiteral("longitude"), found.readEntry("Longitude", 0.0)},
        };
    }
    if (location != m_location) {
        m_location = location;
        Q_EMIT locationChanged();
    }
}

QString WidgetData::weatherCache(const QString &key) const
{
    // Only a key the app writes: "here", or two numbers and a comma.
    static const QRegularExpression pattern(QStringLiteral("^(here|-?[0-9]+\\.[0-9]+,-?[0-9]+\\.[0-9]+)$"));
    if (!pattern.match(key).hasMatch()) {
        return QString();
    }
    QFile file(QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos/weather/") + key
               + QStringLiteral(".json"));
    if (!file.open(QIODevice::ReadOnly)) {
        return QString();
    }
    return QString::fromUtf8(file.readAll());
}

QStringList WidgetData::photos() const
{
    return m_photos;
}

QVariantMap WidgetData::location() const
{
    return m_location;
}

int WidgetData::offset(const QString &zone) const
{
    const QTimeZone place(zone.toUtf8());
    return place.isValid() ? place.offsetFromUtc(QDateTime::currentDateTimeUtc()) : 0;
}

QString WidgetData::localZone() const
{
    return QString::fromUtf8(QTimeZone::systemTimeZoneId());
}

QString WidgetData::cityOf(const QString &zone) const
{
    return zone.section(QLatin1Char('/'), -1).replace(QLatin1Char('_'), QLatin1Char(' '));
}

QVariantList WidgetData::zones() const
{
    // Only the zones named after a place (Area/City); the ones kept for old names (US/,
    // Etc/, single words) would show a city twice or none.
    static const QStringList areas{QStringLiteral("Africa"), QStringLiteral("America"), QStringLiteral("Antarctica"),
                                   QStringLiteral("Asia"), QStringLiteral("Atlantic"), QStringLiteral("Australia"),
                                   QStringLiteral("Europe"), QStringLiteral("Indian"), QStringLiteral("Pacific")};
    QList<QVariantMap> found;
    for (const QByteArray &id : QTimeZone::availableTimeZoneIds()) {
        const QString zone = QString::fromUtf8(id);
        if (!areas.contains(zone.section(QLatin1Char('/'), 0, 0)) || !zone.contains(QLatin1Char('/'))) {
            continue;
        }
        found.append(QVariantMap{
            {QStringLiteral("zone"), zone},
            {QStringLiteral("city"), cityOf(zone)},
            {QStringLiteral("region"), zone.section(QLatin1Char('/'), 0, 0)},
        });
    }
    std::sort(found.begin(), found.end(), [](const QVariantMap &a, const QVariantMap &b) {
        return a.value(QStringLiteral("city")).toString().localeAwareCompare(b.value(QStringLiteral("city")).toString()) < 0;
    });
    QVariantList out;
    for (const QVariantMap &zone : std::as_const(found)) {
        out.append(zone);
    }
    return out;
}
