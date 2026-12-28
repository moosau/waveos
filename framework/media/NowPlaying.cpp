#include "NowPlaying.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusReply>
#include <QVariantMap>

namespace
{
const QString mprisPrefix = QStringLiteral("org.mpris.MediaPlayer2.");
const QString playerPath = QStringLiteral("/org/mpris/MediaPlayer2");
const QString playerIface = QStringLiteral("org.mpris.MediaPlayer2.Player");
const QString propsIface = QStringLiteral("org.freedesktop.DBus.Properties");
const int refreshInterval = 2000;
}

NowPlaying::NowPlaying(QObject *parent)
    : QObject(parent)
{
    m_refresh.setInterval(refreshInterval);
    connect(&m_refresh, &QTimer::timeout, this, &NowPlaying::read);
    m_refresh.start();
    read();
}

QString NowPlaying::playerService() const
{
    const QStringList names = QDBusConnection::sessionBus().interface()->registeredServiceNames();
    // Prefer a player that is actually playing; otherwise the first MPRIS name.
    QString fallback;
    for (const QString &name : names) {
        if (!name.startsWith(mprisPrefix)) {
            continue;
        }
        if (fallback.isEmpty()) {
            fallback = name;
        }
        QDBusInterface props(name, playerPath, propsIface);
        QDBusReply<QVariant> status = props.call(QStringLiteral("Get"), playerIface, QStringLiteral("PlaybackStatus"));
        if (status.isValid() && status.value().toString() == QStringLiteral("Playing")) {
            return name;
        }
    }
    return fallback;
}

void NowPlaying::read()
{
    const QString service = playerService();
    QString title;
    QString artist;
    QString art;
    bool playing = false;
    bool present = false;

    if (!service.isEmpty()) {
        QDBusInterface props(service, playerPath, propsIface);
        QDBusReply<QVariant> status = props.call(QStringLiteral("Get"), playerIface, QStringLiteral("PlaybackStatus"));
        const QString state = status.isValid() ? status.value().toString() : QString();
        playing = state == QStringLiteral("Playing");
        const bool paused = state == QStringLiteral("Paused");
        QDBusReply<QVariant> meta = props.call(QStringLiteral("Get"), playerIface, QStringLiteral("Metadata"));
        if (meta.isValid()) {
            QVariantMap map;
            const QVariant value = meta.value();
            if (value.canConvert<QDBusArgument>()) {
                const QDBusArgument argument = value.value<QDBusArgument>();
                argument >> map;
            } else {
                map = value.toMap();
            }
            title = map.value(QStringLiteral("xesam:title")).toString();
            const QStringList artists = map.value(QStringLiteral("xesam:artist")).toStringList();
            artist = artists.isEmpty() ? map.value(QStringLiteral("xesam:albumArtist")).toString() : artists.join(QStringLiteral(", "));
            art = map.value(QStringLiteral("mpris:artUrl")).toString();
        }
        // A stopped player, or one with no track, is not shown. A paused track is.
        present = (playing || paused) && !title.isEmpty();
        if (title.isEmpty()) {
            title = service.mid(mprisPrefix.size());
        }
    }

    if (service == m_service && title == m_title && artist == m_artist && art == m_artUrl && playing == m_playing && present == m_present) {
        return;
    }
    m_service = service;
    m_title = title;
    m_artist = artist;
    m_artUrl = art;
    m_playing = playing;
    m_present = present;
    Q_EMIT changed();
}

bool NowPlaying::available() const
{
    return !m_service.isEmpty();
}

bool NowPlaying::present() const
{
    return m_present;
}

QString NowPlaying::title() const
{
    return m_title;
}

QString NowPlaying::artist() const
{
    return m_artist;
}

bool NowPlaying::playing() const
{
    return m_playing;
}

QString NowPlaying::artUrl() const
{
    return m_artUrl;
}

void NowPlaying::call(const QString &method)
{
    if (m_service.isEmpty()) {
        read();
    }
    if (m_service.isEmpty()) {
        return;
    }
    QDBusInterface player(m_service, playerPath, playerIface);
    player.call(method);
    QTimer::singleShot(200, this, &NowPlaying::read);
}

void NowPlaying::playPause()
{
    call(QStringLiteral("PlayPause"));
}

void NowPlaying::next()
{
    call(QStringLiteral("Next"));
}

void NowPlaying::previous()
{
    call(QStringLiteral("Previous"));
}
