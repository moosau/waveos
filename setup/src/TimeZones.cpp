#include "TimeZones.h"

#include <QDateTime>
#include <QFile>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QPainterPath>
#include <QProcess>
#include <QStandardPaths>
#include <QTimeZone>

namespace
{
const QString tool = QStringLiteral("timedatectl");

// Runs timedatectl and hands what it said, and whether it worked, to `then`.
template<typename Then>
void ask(QObject *owner, const QStringList &arguments, Then then)
{
    auto *process = new QProcess(owner);
    QObject::connect(process, &QProcess::finished, owner, [process, then](int code, QProcess::ExitStatus status) {
        const bool worked = status == QProcess::NormalExit && code == 0;
        const QString said = QString::fromUtf8(worked ? process->readAllStandardOutput() : process->readAllStandardError()).trimmed();
        process->deleteLater();
        then(worked, said);
    });
    QObject::connect(process, &QProcess::errorOccurred, owner, [process, then](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            process->deleteLater();
            then(false, QString());
        }
    });
    process->start(tool, arguments);
}

// How far north and south the map goes, in degrees of latitude: from the north of
// Greenland to the south of Tierra del Fuego, Antarctica left out.
const qreal north = 84;
const qreal south = -57;

// Every zone's shape (longitude across, latitude upward as negative y), the zones in the
// order they are drawn, where each zone's city is, and how far each is from UTC now.
struct World {
    QHash<QString, QPainterPath> shapes;
    QStringList names;
    QHash<QString, QPointF> places;
    QHash<QString, int> offsets;
};

// "+4230+00131" or "+404251-0740023": latitude, then longitude, in degrees and minutes
// (and seconds), as the zone database writes them.
QPointF parsePlace(const QString &text)
{
    int split = -1;
    for (int i = 1; i < text.size(); ++i) {
        if (text.at(i) == QLatin1Char('+') || text.at(i) == QLatin1Char('-')) {
            split = i;
            break;
        }
    }
    if (split < 0) {
        return {};
    }
    const auto degrees = [](const QString &part, int degreeDigits) {
        const qreal sign = part.startsWith(QLatin1Char('-')) ? -1 : 1;
        const QString digits = part.mid(1);
        const qreal d = digits.left(degreeDigits).toDouble();
        const qreal m = digits.mid(degreeDigits, 2).toDouble();
        const qreal s = digits.size() > degreeDigits + 2 ? digits.mid(degreeDigits + 2, 2).toDouble() : 0;
        return sign * (d + m / 60 + s / 3600);
    };
    return QPointF(degrees(text.mid(split), 3), degrees(text.left(split), 2));
}

const World &world()
{
    static World loaded = [] {
        World world;
        const QString shapes = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("timezonefiles/timezones.json"));
        QFile file(shapes);
        if (file.open(QIODevice::ReadOnly)) {
            const QJsonArray features = QJsonDocument::fromJson(file.readAll()).object().value(QStringLiteral("features")).toArray();
            const auto ring = [](QPainterPath &path, const QJsonArray &points) {
                for (int i = 0; i < points.size(); ++i) {
                    const QJsonArray point = points.at(i).toArray();
                    const QPointF at(point.at(0).toDouble(), -point.at(1).toDouble());
                    if (i == 0) {
                        path.moveTo(at);
                    } else {
                        path.lineTo(at);
                    }
                }
                path.closeSubpath();
            };
            for (const QJsonValue &value : features) {
                const QJsonObject feature = value.toObject();
                const QString name = feature.value(QStringLiteral("properties")).toObject().value(QStringLiteral("tzid")).toString();
                const QJsonObject geometry = feature.value(QStringLiteral("geometry")).toObject();
                const QJsonArray coordinates = geometry.value(QStringLiteral("coordinates")).toArray();
                QPainterPath path = world.shapes.value(name);
                path.setFillRule(Qt::OddEvenFill);
                if (geometry.value(QStringLiteral("type")).toString() == QLatin1String("Polygon")) {
                    for (const QJsonValue &rings : coordinates) {
                        ring(path, rings.toArray());
                    }
                } else {
                    for (const QJsonValue &polygon : coordinates) {
                        for (const QJsonValue &rings : polygon.toArray()) {
                            ring(path, rings.toArray());
                        }
                    }
                }
                if (!world.shapes.contains(name)) {
                    world.names.append(name);
                }
                world.shapes.insert(name, path);
            }
        }
        // zone1970.tab has the zones of today, zone.tab also the older names they stand
        // for ("Asia/Calcutta"), which a computer may still be set to.
        for (const QString &table : {QStringLiteral("/usr/share/zoneinfo/zone.tab"), QStringLiteral("/usr/share/zoneinfo/zone1970.tab")}) {
            QFile list(table);
            if (!list.open(QIODevice::ReadOnly | QIODevice::Text)) {
                continue;
            }
            for (const QByteArray &line : list.readAll().split('\n')) {
                if (line.startsWith('#')) {
                    continue;
                }
                const QList<QByteArray> columns = line.split('\t');
                if (columns.size() >= 3) {
                    world.places.insert(QString::fromUtf8(columns.at(2)), parsePlace(QString::fromLatin1(columns.at(1))));
                }
            }
        }
        const QDateTime now = QDateTime::currentDateTimeUtc();
        for (const QString &name : std::as_const(world.names)) {
            const QTimeZone zone(name.toUtf8());
            world.offsets.insert(name, zone.isValid() ? zone.offsetFromUtc(now) : 0);
        }
        return world;
    }();
    return loaded;
}

int offsetNow(const QString &zone)
{
    const QTimeZone found(zone.toUtf8());
    return found.isValid() ? found.offsetFromUtc(QDateTime::currentDateTimeUtc()) : 0;
}
}

// The zone in use.

TimeZones::TimeZones(QObject *parent)
    : QObject(parent)
{
    readZone();
    ask(this, {QStringLiteral("list-timezones")}, [this](bool worked, const QString &said) {
        if (worked) {
            m_zones = said.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
            Q_EMIT zonesChanged();
        }
    });
}

void TimeZones::readZone()
{
    ask(this, {QStringLiteral("show"), QStringLiteral("--property=Timezone"), QStringLiteral("--value")}, [this](bool worked, const QString &said) {
        if (worked && !said.isEmpty()) {
            m_zone = said;
        }
        Q_EMIT zoneChanged();
    });
}

QString TimeZones::zone() const
{
    return m_setting.isEmpty() ? m_zone : m_setting;
}

QStringList TimeZones::zones() const
{
    return m_zones;
}

bool TimeZones::setting() const
{
    return !m_setting.isEmpty();
}

QString TimeZones::trouble() const
{
    return m_trouble;
}

void TimeZones::choose(const QString &zone)
{
    if (zone.isEmpty() || zone == this->zone() || !m_setting.isEmpty()) {
        return;
    }
    // Shown as chosen at once; what timedated says follows.
    m_setting = zone;
    m_trouble.clear();
    Q_EMIT zoneChanged();
    ask(this, {QStringLiteral("set-timezone"), zone}, [this](bool worked, const QString &said) {
        m_setting.clear();
        // Cancelling the password is not something to report.
        if (!worked && !said.contains(QLatin1String("authoriz"), Qt::CaseInsensitive) && !said.contains(QLatin1String("dismissed"))
            && !said.contains(QLatin1String("Access denied"))) {
            m_trouble = said.section(QLatin1Char('\n'), 0, 0);
        }
        readZone();
    });
}

QString TimeZones::cityOf(const QString &zone)
{
    return zone.section(QLatin1Char('/'), -1).replace(QLatin1Char('_'), QLatin1Char(' '));
}

QString TimeZones::regionOf(const QString &zone)
{
    return zone.contains(QLatin1Char('/')) ? zone.section(QLatin1Char('/'), 0, 0).replace(QLatin1Char('_'), QLatin1Char(' ')) : QString();
}

QString TimeZones::nameOf(const QString &zone)
{
    const QTimeZone found(zone.toUtf8());
    return found.isValid() ? found.displayName(QDateTime::currentDateTime(), QTimeZone::LongName) : zone;
}

QString TimeZones::offsetOf(const QString &zone)
{
    const int offset = offsetNow(zone);
    if (offset == 0) {
        return QStringLiteral("GMT");
    }
    const int minutes = qAbs(offset) / 60;
    QString text = QStringLiteral("GMT") + (offset < 0 ? QLatin1Char('-') : QLatin1Char('+')) + QString::number(minutes / 60);
    if (minutes % 60) {
        text += QLatin1Char(':') + QStringLiteral("%1").arg(minutes % 60, 2, 10, QLatin1Char('0'));
    }
    return text;
}

QVariantList TimeZones::search(const QString &typed, int most) const
{
    const QString wanted = typed.trimmed();
    if (wanted.isEmpty()) {
        return {};
    }
    QVariantList starting;
    QVariantList containing;
    for (const QString &zone : m_zones) {
        // Only the zones of places, not "UTC" or "Etc/GMT+3".
        if (!zone.contains(QLatin1Char('/')) || zone.startsWith(QLatin1String("Etc/"))) {
            continue;
        }
        const QString city = cityOf(zone);
        const QVariantMap entry{{QStringLiteral("zone"), zone}, {QStringLiteral("city"), city}, {QStringLiteral("region"), regionOf(zone)}};
        if (city.startsWith(wanted, Qt::CaseInsensitive)) {
            starting.append(entry);
        } else if (city.contains(wanted, Qt::CaseInsensitive)) {
            containing.append(entry);
        }
    }
    return (starting + containing).mid(0, most);
}

// The map.

ZoneMap::ZoneMap(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    connect(this, &ZoneMap::lookChanged, this, [this] {
        update();
    });
}

QString ZoneMap::zone() const
{
    return m_zone;
}

void ZoneMap::setZone(const QString &zone)
{
    if (zone == m_zone) {
        return;
    }
    m_zone = zone;
    Q_EMIT lookChanged();
}

qreal ZoneMap::aspect() const
{
    return (north - south) / 360;
}

QPointF ZoneMap::toMap(const QPointF &lonLat) const
{
    const qreal scale = width() / 360;
    return QPointF((lonLat.x() + 180) * scale, (north - lonLat.y()) * scale);
}

QPointF ZoneMap::fromMap(const QPointF &point) const
{
    const qreal scale = width() / 360;
    return QPointF(point.x() / scale - 180, north - point.y() / scale);
}

void ZoneMap::paint(QPainter *painter)
{
    const World &all = world();
    const qreal scale = width() / 360;
    const int chosenOffset = offsetNow(m_zone);
    const bool chosenHere = !m_zone.isEmpty();

    painter->setRenderHint(QPainter::Antialiasing);
    painter->translate(180 * scale, north * scale);
    painter->scale(scale, scale);
    QPen border(m_border);
    border.setCosmetic(true);
    border.setWidthF(0.6);
    painter->setPen(border);
    // The chosen zone last, so that its edge is not drawn over.
    QStringList chosen;
    for (const QString &name : all.names) {
        if (name == m_zone) {
            chosen.append(name);
            continue;
        }
        const bool band = chosenHere && all.offsets.value(name) == chosenOffset;
        painter->setBrush(band ? m_band : m_land);
        painter->drawPath(all.shapes.value(name));
    }
    painter->setBrush(m_chosen);
    for (const QString &name : std::as_const(chosen)) {
        painter->drawPath(all.shapes.value(name));
    }
}

QString ZoneMap::zoneAt(qreal x, qreal y) const
{
    const World &all = world();
    const QPointF at = fromMap(QPointF(x, y));
    const QPointF inShape(at.x(), -at.y());
    for (const QString &name : all.names) {
        const QPainterPath &shape = all.shapes.value(name);
        if (shape.boundingRect().contains(inShape) && shape.contains(inShape)) {
            return name;
        }
    }
    // Off the coast, the zone of the nearest city, as long as it is near.
    const qreal nearEnough = 6;
    QString nearest;
    qreal best = nearEnough * nearEnough;
    for (auto place = all.places.cbegin(); place != all.places.cend(); ++place) {
        const QPointF apart = place.value() - at;
        const qreal distance = apart.x() * apart.x() + apart.y() * apart.y();
        if (distance < best && all.shapes.contains(place.key())) {
            best = distance;
            nearest = place.key();
        }
    }
    return nearest;
}

QPointF ZoneMap::placeOf(const QString &zone) const
{
    const World &all = world();
    if (all.places.contains(zone)) {
        return toMap(all.places.value(zone));
    }
    if (all.shapes.contains(zone)) {
        const QPointF middle = all.shapes.value(zone).boundingRect().center();
        return toMap(QPointF(middle.x(), -middle.y()));
    }
    return QPointF(-1, -1);
}
