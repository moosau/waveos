#pragma once

#include <QAudioOutput>
#include <QMediaDevices>
#include <QMediaPlayer>
#include <QObject>
#include <QStringList>
#include <QVariant>

class Library;

// What plays: the song now, the queue (what was chosen to play, and Up Next: the songs
// added with Play Next and Play Later), Shuffle and Repeat, the volume, and the output the
// sound goes to (the system's outputs, the speakers the computer can play to). It
// plays with Qt Multimedia; Mpris lets the system's Now Playing and media keys control it.
class Player : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap current READ current NOTIFY currentChanged)
    Q_PROPERTY(bool hasCurrent READ hasCurrent NOTIFY currentChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY stateChanged)
    Q_PROPERTY(qint64 position READ position NOTIFY positionChanged)
    Q_PROPERTY(qint64 duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY volumeChanged)
    Q_PROPERTY(bool shuffle READ shuffle WRITE setShuffle NOTIFY modeChanged)
    // 0: off, 1: all, 2: one.
    Q_PROPERTY(int repeat READ repeat WRITE setRepeat NOTIFY modeChanged)
    // Up Next: the songs after this one, [{path, title, artist, art, durationText, index}].
    Q_PROPERTY(QVariantList upNext READ upNext NOTIFY queueChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY queueChanged)
    Q_PROPERTY(QVariantList outputs READ outputs NOTIFY outputsChanged)
    Q_PROPERTY(bool canGoNext READ canGoNext NOTIFY queueChanged)
    Q_PROPERTY(bool canGoPrevious READ canGoPrevious NOTIFY queueChanged)

public:
    explicit Player(Library *library, QObject *parent = nullptr);

    QVariantMap current() const { return m_current; }
    bool hasCurrent() const { return m_index >= 0 && m_index < m_queue.size(); }
    bool playing() const;
    QMediaPlayer::PlaybackState state() const { return m_player.playbackState(); }
    qint64 position() const { return m_player.position(); }
    qint64 duration() const;
    double volume() const { return m_volume; }
    void setVolume(double volume);
    bool muted() const { return m_audio.isMuted(); }
    void setMuted(bool muted);
    bool shuffle() const { return m_shuffle; }
    void setShuffle(bool shuffle);
    int repeat() const { return m_repeat; }
    void setRepeat(int repeat);
    QVariantList upNext() const;
    QVariantList history() const;
    QVariantList outputs() const;
    bool canGoNext() const;
    bool canGoPrevious() const { return hasCurrent(); }
    QString currentPath() const;

    // Plays these songs from the one at `start` (with Shuffle on, in another order, that
    // one first; -1 and Shuffle: any first).
    Q_INVOKABLE void playSongs(const QStringList &paths, int start = 0, bool shuffled = false);
    Q_INVOKABLE void playNext(const QStringList &paths);
    Q_INVOKABLE void playLater(const QStringList &paths);
    Q_INVOKABLE void playPause();
    Q_INVOKABLE void play();
    Q_INVOKABLE void pause();
    Q_INVOKABLE void stop();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();
    Q_INVOKABLE void seek(qint64 ms);
    Q_INVOKABLE void jumpTo(int queueIndex);
    Q_INVOKABLE void removeFromQueue(int queueIndex);
    Q_INVOKABLE void clearUpNext();
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE void setOutput(const QString &id);
    Q_INVOKABLE void changeVolume(double by);

Q_SIGNALS:
    void currentChanged();
    void stateChanged();
    void positionChanged();
    void durationChanged();
    void volumeChanged();
    void modeChanged();
    void queueChanged();
    void outputsChanged();
    // Jumped (for MPRIS's Seeked), in milliseconds.
    void seeked(qint64 position);

private:
    void load(int index, bool start);
    void finished();
    void refreshCurrent();

    Library *m_library;
    QMediaPlayer m_player;
    QAudioOutput m_audio;
    QMediaDevices m_devices;
    QStringList m_queue; // what plays, in the order it plays
    QStringList m_original; // the order chosen, for Shuffle off
    int m_index = -1;
    QStringList m_played; // History
    QVariantMap m_current;
    double m_volume = 0.8;
    bool m_shuffle = false;
    int m_repeat = 0;
    bool m_countedPlay = false;
    QString m_outputId;
};
