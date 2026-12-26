#include "WeatherStore.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>

namespace
{
// The file Settings' Privacy & Security writes to switch every source of geoclue off.
const QString locationOff = QStringLiteral("/etc/geoclue/conf.d/90-waveos-location-off.conf");
// The app's id, by which the portal's permission store keeps its answer.
const QString appId = QStringLiteral("org.waveos.Weather");
using Permissions = QMap<QString, QStringList>;

// A key is a file's name: "here", or two numbers and a comma.
bool validKey(const QString &key)
{
    static const QRegularExpression pattern(QStringLiteral("^(here|-?[0-9]+\\.[0-9]+,-?[0-9]+\\.[0-9]+)$"));
    return pattern.match(key).hasMatch();
}
}

WeatherStore::WeatherStore(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<Permissions>();
    // Location Services switched in Settings shows here at once.
    const QString confDir = QStringLiteral("/etc/geoclue/conf.d");
    if (QDir(confDir).exists()) {
        m_watcher.addPath(confDir);
    }
    const QString state = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation) + QStringLiteral("/knighttimestaterc");
    if (QFile::exists(state)) {
        m_watcher.addPath(state);
    }
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &WeatherStore::refresh);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &WeatherStore::refresh);
    refresh();
}

bool WeatherStore::locationAllowed() const
{
    return !m_servicesOff && !m_refused;
}

bool WeatherStore::locationServicesOff() const
{
    return m_servicesOff;
}

QVariantMap WeatherStore::lastKnownLocation() const
{
    return locationAllowed() ? m_lastKnown : QVariantMap();
}

void WeatherStore::refresh()
{
    const bool wasAllowed = locationAllowed();
    const bool wasOff = m_servicesOff;
    m_servicesOff = QFile::exists(locationOff);

    // The answer kept for Weather, if it was ever asked: NONE is "don't allow".
    m_refused = false;
    QDBusMessage lookup = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.impl.portal.PermissionStore"), QStringLiteral("/org/freedesktop/impl/portal/PermissionStore"),
        QStringLiteral("org.freedesktop.impl.portal.PermissionStore"), QStringLiteral("Lookup"));
    lookup.setArguments({QStringLiteral("location"), QStringLiteral("location")});
    const QDBusMessage reply = QDBusConnection::sessionBus().call(lookup, QDBus::Block, 1500);
    if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
        const Permissions permissions = qdbus_cast<Permissions>(reply.arguments().constFirst());
        m_refused = permissions.value(appId).value(0) == QLatin1String("NONE");
    }

    // Where knighttimed last found the computer, for Night Shift.
    const QString state = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation) + QStringLiteral("/knighttimestaterc");
    QSettings found(state, QSettings::IniFormat);
    found.beginGroup(QStringLiteral("AutomaticLocation"));
    QVariantMap location;
    if (found.value(QStringLiteral("Available")).toString() == QLatin1String("true") && found.contains(QStringLiteral("Latitude"))
        && found.contains(QStringLiteral("Longitude"))) {
        location = {
            {QStringLiteral("latitude"), found.value(QStringLiteral("Latitude")).toDouble()},
            {QStringLiteral("longitude"), found.value(QStringLiteral("Longitude")).toDouble()},
        };
    }
    if (!m_watcher.files().contains(state) && QFile::exists(state)) {
        m_watcher.addPath(state);
    }

    if (wasAllowed != locationAllowed() || wasOff != m_servicesOff) {
        Q_EMIT locationAllowedChanged();
    }
    if (location != m_lastKnown) {
        m_lastKnown = location;
        Q_EMIT lastKnownLocationChanged();
    } else if (wasAllowed != locationAllowed()) {
        Q_EMIT lastKnownLocationChanged();
    }
}

QString WeatherStore::cacheDir() const
{
    // ~/.cache/waveos/weather: the shell's Weather widgets read it too.
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos/weather");
}

QString WeatherStore::readCache(const QString &key) const
{
    if (!validKey(key)) {
        return QString();
    }
    QFile file(cacheDir() + QLatin1Char('/') + key + QStringLiteral(".json"));
    if (!file.open(QIODevice::ReadOnly)) {
        return QString();
    }
    return QString::fromUtf8(file.readAll());
}

void WeatherStore::writeCache(const QString &key, const QString &json) const
{
    if (!validKey(key)) {
        return;
    }
    QDir().mkpath(cacheDir());
    QSaveFile file(cacheDir() + QLatin1Char('/') + key + QStringLiteral(".json"));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(json.toUtf8());
        file.commit();
    }
}

void WeatherStore::openLocationSettings() const
{
    QProcess::startDetached(QStringLiteral("waveos-settings"), {QStringLiteral("--pane"), QStringLiteral("Privacy & Security")});
}
