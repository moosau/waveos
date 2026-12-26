#include "Player.h"
#include "Library.h"
#include "Tags.h"

#include <QAudioDevice>
#include <QFileInfo>
#include <QRandomGenerator>
#include <QSettings>
#include <QUrl>
#include <QtMultimedia/qaudio.h>

#include <algorithm>

Player::Player(Library *library, QObject *parent)
    : QObject(parent)
    , m_library(library)
{
    m_player.setAudioOutput(&m_audio);
    QSettings settings;
    m_volume = settings.value(QStringLiteral("player/volume"), 0.8).toDouble();
    m_shuffle = settings.value(QStringLiteral("player/shuffle"), false).toBool();
    m_repeat = settings.value(QStringLiteral("player/repeat"), 0).toInt();
    m_audio.setVolume(float(QtAudio::convertVolume(m_volume, QtAudio::LogarithmicVolumeScale, QtAudio::LinearVolumeScale)));

    connect(&m_player, &QMediaPlayer::playbackStateChanged, this, &Player::stateChanged);
    connect(&m_player, &QMediaPlayer::positionChanged, this, [this](qint64 position) {
        Q_EMIT positionChanged();
        // A song counts as played once half of it has.
        const qint64 length = duration();
        if (!m_countedPlay && length > 0 && position > length / 2) {
            m_countedPlay = true;
            m_library->notePlayed(currentPath());
        }
    });
    connect(&m_player, &QMediaPlayer::durationChanged, this, &Player::durationChanged);
    connect(&m_player, &QMediaPlayer::mediaStatusChanged, this, [this](QMediaPlayer::MediaStatus status) {
        if (status == QMediaPlayer::EndOfMedia) {
            finished();
        } else if (status == QMediaPlayer::InvalidMedia) {
            // A song that cannot be played is passed over.
            if (m_index + 1 < m_queue.size()) {
                load(m_index + 1, true);
            }
        }
    });
    connect(&m_audio, &QAudioOutput::mutedChanged, this, &Player::volumeChanged);
    connect(&m_devices, &QMediaDevices::audioOutputsChanged, this, &Player::outputsChanged);
    // What the library learns of the song (its plays) shows at once.
    connect(m_library, &Library::songsUpdated, this, [this](const QStringList &paths) {
        if (paths.contains(currentPath())) {
            refreshCurrent();
        }
    });
}

bool Player::playing() const
{
    return m_player.playbackState() == QMediaPlayer::PlayingState;
}

qint64 Player::duration() const
{
    const qint64 d = m_player.duration();
    return d > 0 ? d : qint64(m_current.value(QStringLiteral("duration")).toDouble());
}

QString Player::currentPath() const
{
    return hasCurrent() ? m_queue[m_index] : QString();
}

void Player::refreshCurrent()
{
    m_current = hasCurrent() ? m_library->song(m_queue[m_index]) : QVariantMap();
    if (hasCurrent() && m_current.isEmpty()) {
        // A file opened from outside the library: its own tags.
        const QString path = m_queue[m_index];
        const Tags tags = readTags(path, false);
        m_current = {
            {QStringLiteral("path"), path},
            {QStringLiteral("title"), tags.title.isEmpty() ? QFileInfo(path).completeBaseName() : tags.title},
            {QStringLiteral("artist"), tags.artist},
            {QStringLiteral("album"), tags.album},
            {QStringLiteral("albumArtist"), tags.albumArtist.isEmpty() ? tags.artist : tags.albumArtist},
            {QStringLiteral("genre"), tags.genre},
            {QStringLiteral("duration"), double(tags.durationMs)},
            {QStringLiteral("durationText"), Library::durationText(tags.durationMs)},
            {QStringLiteral("lyrics"), tags.lyrics},
        };
    }
    Q_EMIT currentChanged();
}

void Player::load(int index, bool start)
{
    if (index < 0 || index >= m_queue.size()) {
        return;
    }
    if (hasCurrent() && index != m_index) {
        m_played.prepend(m_queue[m_index]);
        if (m_played.size() > 100) {
            m_played.removeLast();
        }
    }
    m_index = index;
    m_countedPlay = false;
    m_player.setSource(QUrl::fromLocalFile(m_queue[m_index]));
    refreshCurrent();
    Q_EMIT queueChanged();
    Q_EMIT durationChanged();
    if (start) {
        m_player.play();
    }
}

void Player::playSongs(const QStringList &paths, int start, bool shuffled)
{
    if (paths.isEmpty()) {
        return;
    }
    m_original = paths;
    m_queue = paths;
    int first = qBound(0, start, int(paths.size()) - 1);
    if (shuffled && !m_shuffle) {
        m_shuffle = true;
        QSettings().setValue(QStringLiteral("player/shuffle"), true);
        Q_EMIT modeChanged();
    }
    if (m_shuffle) {
        const QString firstPath = start >= 0 ? paths[first] : QString();
        std::shuffle(m_queue.begin(), m_queue.end(), *QRandomGenerator::global());
        if (!firstPath.isEmpty()) {
            m_queue.removeOne(firstPath);
            m_queue.prepend(firstPath);
        }
        first = 0;
    }
    m_index = -1;
    load(first, true);
}

void Player::playNext(const QStringList &paths)
{
    if (!hasCurrent()) {
        playSongs(paths, 0);
        return;
    }
    for (int i = paths.size() - 1; i >= 0; --i) {
        m_queue.insert(m_index + 1, paths[i]);
    }
    Q_EMIT queueChanged();
}

void Player::playLater(const QStringList &paths)
{
    if (!hasCurrent()) {
        playSongs(paths, 0);
        return;
    }
    m_queue.append(paths);
    Q_EMIT queueChanged();
}

void Player::playPause()
{
    playing() ? pause() : play();
}

void Player::play()
{
    if (!hasCurrent()) {
        return;
    }
    m_player.play();
}

void Player::pause()
{
    m_player.pause();
}

void Player::stop()
{
    m_player.stop();
}

bool Player::canGoNext() const
{
    return hasCurrent() && (m_index + 1 < m_queue.size() || m_repeat == 1);
}

void Player::next()
{
    if (!hasCurrent()) {
        return;
    }
    const bool wasPlaying = playing();
    if (m_index + 1 < m_queue.size()) {
        load(m_index + 1, wasPlaying || true);
    } else if (m_repeat == 1) {
        load(0, true);
    } else {
        m_player.stop();
        m_player.setPosition(0);
    }
}

void Player::previous()
{
    if (!hasCurrent()) {
        return;
    }
    // Back to the song's start, unless it has only just begun.
    if (m_player.position() > 3000 || m_index == 0) {
        seek(0);
        if (!playing()) {
            m_player.play();
        }
        return;
    }
    load(m_index - 1, true);
}

void Player::finished()
{
    if (m_repeat == 2) {
        m_player.setPosition(0);
        m_player.play();
        m_countedPlay = false;
        return;
    }
    if (m_index + 1 < m_queue.size()) {
        load(m_index + 1, true);
    } else if (m_repeat == 1 && !m_queue.isEmpty()) {
        load(0, true);
    } else {
        m_player.stop();
    }
}

void Player::seek(qint64 ms)
{
    m_player.setPosition(qBound<qint64>(0, ms, duration()));
    Q_EMIT seeked(m_player.position());
}

void Player::jumpTo(int queueIndex)
{
    load(queueIndex, true);
}

void Player::removeFromQueue(int queueIndex)
{
    if (queueIndex > m_index && queueIndex < m_queue.size()) {
        m_queue.removeAt(queueIndex);
        Q_EMIT queueChanged();
    }
}

void Player::clearUpNext()
{
    if (hasCurrent()) {
        m_queue = m_queue.mid(0, m_index + 1);
        Q_EMIT queueChanged();
    }
}

void Player::clearHistory()
{
    m_played.clear();
    Q_EMIT queueChanged();
}

QVariantList Player::upNext() const
{
    QVariantList list;
    for (int i = m_index + 1; i < m_queue.size() && list.size() < 500; ++i) {
        QVariantMap song = m_library->song(m_queue[i]);
        if (song.isEmpty()) {
            continue;
        }
        song.insert(QStringLiteral("index"), i);
        list.append(song);
    }
    return list;
}

QVariantList Player::history() const
{
    QVariantList list;
    for (const QString &path : m_played) {
        const QVariantMap song = m_library->song(path);
        if (!song.isEmpty()) {
            list.append(song);
        }
    }
    return list;
}

void Player::setVolume(double volume)
{
    volume = qBound(0.0, volume, 1.0);
    if (qFuzzyCompare(volume, m_volume)) {
        return;
    }
    m_volume = volume;
    // The slider moves as loudness is heard, not as the signal's amplitude.
    m_audio.setVolume(float(QtAudio::convertVolume(volume, QtAudio::LogarithmicVolumeScale, QtAudio::LinearVolumeScale)));
    QSettings().setValue(QStringLiteral("player/volume"), volume);
    Q_EMIT volumeChanged();
}

void Player::changeVolume(double by)
{
    setVolume(m_volume + by);
}

void Player::setMuted(bool muted)
{
    m_audio.setMuted(muted);
}

void Player::setShuffle(bool shuffle)
{
    if (m_shuffle == shuffle) {
        return;
    }
    m_shuffle = shuffle;
    QSettings().setValue(QStringLiteral("player/shuffle"), shuffle);
    if (hasCurrent()) {
        const QString now = m_queue[m_index];
        if (shuffle) {
            // What is still to come is played in another order.
            QStringList rest = m_queue.mid(m_index + 1);
            std::shuffle(rest.begin(), rest.end(), *QRandomGenerator::global());
            m_queue = m_queue.mid(0, m_index + 1) + rest;
        } else if (!m_original.isEmpty()) {
            // Back to the order chosen, from the song playing.
            m_queue = m_original;
            m_index = qMax(0, int(m_queue.indexOf(now)));
        }
        Q_EMIT queueChanged();
    }
    Q_EMIT modeChanged();
}

void Player::setRepeat(int repeat)
{
    repeat = qBound(0, repeat, 2);
    if (m_repeat != repeat) {
        m_repeat = repeat;
        QSettings().setValue(QStringLiteral("player/repeat"), repeat);
        Q_EMIT modeChanged();
        Q_EMIT queueChanged();
    }
}

QVariantList Player::outputs() const
{
    QVariantList list;
    const QAudioDevice current = m_audio.device();
    const QAudioDevice preferred = QMediaDevices::defaultAudioOutput();
    for (const QAudioDevice &d : QMediaDevices::audioOutputs()) {
        const bool chosen = m_outputId.isEmpty() ? d.id() == preferred.id() : d.id() == current.id();
        list.append(QVariantMap{{QStringLiteral("id"), QString::fromUtf8(d.id())},
                                {QStringLiteral("name"), d.description()},
                                {QStringLiteral("current"), chosen}});
    }
    return list;
}

void Player::setOutput(const QString &id)
{
    for (const QAudioDevice &d : QMediaDevices::audioOutputs()) {
        if (QString::fromUtf8(d.id()) == id) {
            m_audio.setDevice(d);
            m_outputId = id;
            Q_EMIT outputsChanged();
            return;
        }
    }
}
