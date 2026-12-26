#include "Mpris.h"
#include "Player.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QMetaObject>
#include <QUrl>
#include <QWindow>

namespace
{
const QString objectPath = QStringLiteral("/org/mpris/MediaPlayer2");
const QString playerInterface = QStringLiteral("org.mpris.MediaPlayer2.Player");

QDBusObjectPath trackId(const QString &path)
{
    if (path.isEmpty()) {
        return QDBusObjectPath(QStringLiteral("/org/mpris/MediaPlayer2/TrackList/NoTrack"));
    }
    return QDBusObjectPath(QStringLiteral("/org/waveos/Music/track/") + QString::number(qHash(path), 16));
}
}

Mpris::Mpris(Player *player, QObject *parent)
    : QObject(parent)
    , m_player(player)
{
    new MprisRoot(this);
    auto *adaptor = new MprisPlayer(this);
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.registerObject(objectPath, this, QDBusConnection::ExportAdaptors);
    bus.registerService(QStringLiteral("org.mpris.MediaPlayer2.waveos-music"));

    connect(player, &Player::stateChanged, this, [this] {
        changed(playerInterface, {{QStringLiteral("PlaybackStatus"), playbackStatus()},
                                  {QStringLiteral("CanPlay"), m_player->hasCurrent()},
                                  {QStringLiteral("CanPause"), m_player->hasCurrent()}});
    });
    connect(player, &Player::currentChanged, this, [this] {
        changed(playerInterface, {{QStringLiteral("Metadata"), metadata()},
                                  {QStringLiteral("CanGoNext"), m_player->canGoNext()},
                                  {QStringLiteral("CanGoPrevious"), m_player->canGoPrevious()},
                                  {QStringLiteral("CanSeek"), m_player->hasCurrent()}});
    });
    connect(player, &Player::durationChanged, this, [this] {
        changed(playerInterface, {{QStringLiteral("Metadata"), metadata()}});
    });
    connect(player, &Player::queueChanged, this, [this] {
        changed(playerInterface, {{QStringLiteral("CanGoNext"), m_player->canGoNext()},
                                  {QStringLiteral("CanGoPrevious"), m_player->canGoPrevious()}});
    });
    connect(player, &Player::volumeChanged, this, [this] {
        changed(playerInterface, {{QStringLiteral("Volume"), m_player->muted() ? 0.0 : m_player->volume()}});
    });
    connect(player, &Player::modeChanged, this, [this, adaptor] {
        changed(playerInterface, {{QStringLiteral("Shuffle"), m_player->shuffle()}, {QStringLiteral("LoopStatus"), adaptor->loopStatus()}});
    });
    connect(player, &Player::seeked, adaptor, [adaptor](qint64 ms) {
        Q_EMIT adaptor->Seeked(ms * 1000);
    });
}

void Mpris::changed(const QString &interface, const QVariantMap &properties)
{
    QDBusMessage signal = QDBusMessage::createSignal(objectPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"));
    signal.setArguments({interface, properties, QStringList()});
    QDBusConnection::sessionBus().send(signal);
}

QString Mpris::playbackStatus() const
{
    switch (m_player->state()) {
    case QMediaPlayer::PlayingState:
        return QStringLiteral("Playing");
    case QMediaPlayer::PausedState:
        return QStringLiteral("Paused");
    default:
        return m_player->hasCurrent() ? QStringLiteral("Paused") : QStringLiteral("Stopped");
    }
}

QVariantMap Mpris::metadata() const
{
    const QVariantMap song = m_player->current();
    if (song.isEmpty()) {
        return {{QStringLiteral("mpris:trackid"), QVariant::fromValue(trackId({}))}};
    }
    QVariantMap map{
        {QStringLiteral("mpris:trackid"), QVariant::fromValue(trackId(song.value(QStringLiteral("path")).toString()))},
        {QStringLiteral("mpris:length"), qlonglong(m_player->duration()) * 1000},
        {QStringLiteral("xesam:title"), song.value(QStringLiteral("title"))},
        {QStringLiteral("xesam:artist"), QStringList{song.value(QStringLiteral("artist")).toString()}},
        {QStringLiteral("xesam:album"), song.value(QStringLiteral("album"))},
        {QStringLiteral("xesam:albumArtist"), QStringList{song.value(QStringLiteral("albumArtist")).toString()}},
        {QStringLiteral("xesam:url"), QUrl::fromLocalFile(song.value(QStringLiteral("path")).toString()).toString()},
    };
    if (!song.value(QStringLiteral("genre")).toString().isEmpty()) {
        map.insert(QStringLiteral("xesam:genre"), QStringList{song.value(QStringLiteral("genre")).toString()});
    }
    if (song.value(QStringLiteral("track")).toInt() > 0) {
        map.insert(QStringLiteral("xesam:trackNumber"), song.value(QStringLiteral("track")).toInt());
    }
    if (!song.value(QStringLiteral("art")).toString().isEmpty()) {
        map.insert(QStringLiteral("mpris:artUrl"), song.value(QStringLiteral("art")).toString());
    }
    if (!song.value(QStringLiteral("lyrics")).toString().isEmpty()) {
        map.insert(QStringLiteral("xesam:asText"), song.value(QStringLiteral("lyrics")).toString());
    }
    return map;
}

// ---- org.mpris.MediaPlayer2 -------------------------------------------------------------

MprisRoot::MprisRoot(Mpris *host)
    : QDBusAbstractAdaptor(host)
    , m_host(host)
{
}

QStringList MprisRoot::supportedMimeTypes() const
{
    return {QStringLiteral("audio/mpeg"), QStringLiteral("audio/flac"), QStringLiteral("audio/ogg"), QStringLiteral("audio/opus"),
            QStringLiteral("audio/mp4"), QStringLiteral("audio/x-wav")};
}

void MprisRoot::Raise()
{
    if (auto *window = qobject_cast<QWindow *>(m_host->window())) {
        window->show();
        window->raise();
        window->requestActivate();
    }
}

void MprisRoot::Quit()
{
    QCoreApplication::quit();
}

// ---- org.mpris.MediaPlayer2.Player ------------------------------------------------------

MprisPlayer::MprisPlayer(Mpris *host)
    : QDBusAbstractAdaptor(host)
    , m_host(host)
{
}

QString MprisPlayer::playbackStatus() const
{
    return m_host->playbackStatus();
}

QString MprisPlayer::loopStatus() const
{
    switch (m_host->player()->repeat()) {
    case 1:
        return QStringLiteral("Playlist");
    case 2:
        return QStringLiteral("Track");
    default:
        return QStringLiteral("None");
    }
}

void MprisPlayer::setLoopStatus(const QString &status)
{
    m_host->player()->setRepeat(status == QLatin1String("Playlist") ? 1 : status == QLatin1String("Track") ? 2 : 0);
}

bool MprisPlayer::shuffle() const
{
    return m_host->player()->shuffle();
}

void MprisPlayer::setShuffle(bool shuffle)
{
    m_host->player()->setShuffle(shuffle);
}

QVariantMap MprisPlayer::metadata() const
{
    return m_host->metadata();
}

double MprisPlayer::volume() const
{
    return m_host->player()->muted() ? 0.0 : m_host->player()->volume();
}

void MprisPlayer::setVolume(double volume)
{
    m_host->player()->setMuted(false);
    m_host->player()->setVolume(volume);
}

qlonglong MprisPlayer::position() const
{
    return m_host->player()->position() * 1000;
}

bool MprisPlayer::canGoNext() const
{
    return m_host->player()->canGoNext();
}

bool MprisPlayer::canGoPrevious() const
{
    return m_host->player()->canGoPrevious();
}

bool MprisPlayer::canPlay() const
{
    return m_host->player()->hasCurrent();
}

bool MprisPlayer::canPause() const
{
    return m_host->player()->hasCurrent();
}

bool MprisPlayer::canSeek() const
{
    return m_host->player()->hasCurrent();
}

void MprisPlayer::Next()
{
    m_host->player()->next();
}

void MprisPlayer::Previous()
{
    m_host->player()->previous();
}

void MprisPlayer::Pause()
{
    m_host->player()->pause();
}

void MprisPlayer::PlayPause()
{
    m_host->player()->playPause();
}

void MprisPlayer::Stop()
{
    m_host->player()->stop();
}

void MprisPlayer::Play()
{
    m_host->player()->play();
}

void MprisPlayer::Seek(qlonglong offset)
{
    m_host->player()->seek(m_host->player()->position() + offset / 1000);
}

void MprisPlayer::SetPosition(const QDBusObjectPath &track, qlonglong position)
{
    if (track == trackId(m_host->player()->currentPath())) {
        m_host->player()->seek(position / 1000);
    }
}

void MprisPlayer::OpenUri(const QString &uri)
{
    const QUrl url(uri);
    if (url.isLocalFile()) {
        m_host->player()->playSongs({url.toLocalFile()}, 0);
    }
}
