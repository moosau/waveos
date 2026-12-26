#pragma once

#include <QAudioDevice>
#include <QAudioFormat>
#include <QAudioInput>
#include <QElapsedTimer>
#include <QFutureWatcher>
#include <QMediaCaptureSession>
#include <QMediaFormat>
#include <QMediaRecorder>
#include <QUrl>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class QAudioSource;
class QIODevice;

// Voice Memos' recordings and its recorder. Recordings are recorded from the system's
// input (the microphone, through PipeWire) with Qt Multimedia, in AAC in an .m4a file where
// the system's FFmpeg has an AAC encoder (otherwise Opus in .ogg, then FLAC, then WAV); they
// are kept in ~/.local/share/waveos/waveos-voicememos/Recordings with an index of their
// names, dates, durations, waveforms and whether they are favourites or deleted. Deleted
// recordings stay in Recently Deleted for 30 days. A recording is trimmed by
// decoding it and recording the part kept again (Qt's buffer input), in the same format.
// While it is recorded it is also cleaned of the computer's noise: the rumble and the mains
// hum are filtered out and RNNoise takes out the rest of the room, the fan and the keyboard,
// in a worker before the recording is saved (NoiseSuppressor).
class VoiceMemos : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{id, file, name, created, duration, favorite, deleted, deletedAt, peaks}], newest first.
    Q_PROPERTY(QVariantList recordings READ recordings NOTIFY recordingsChanged)
    // What recordings are saved as: "AAC (.m4a)", "Opus (.ogg)"...
    Q_PROPERTY(QString encoding READ encoding CONSTANT)
    Q_PROPERTY(bool hasInput READ hasInput NOTIFY inputChanged)
    Q_PROPERTY(QString inputName READ inputName NOTIFY inputChanged)
    // The recorder: recording (paused or not), for how long, and the input's levels so far,
    // twenty a second, 0 to 1.
    Q_PROPERTY(bool recording READ recording NOTIFY recorderChanged)
    Q_PROPERTY(bool paused READ paused NOTIFY recorderChanged)
    Q_PROPERTY(qint64 recordedDuration READ recordedDuration NOTIFY levelsChanged)
    Q_PROPERTY(QVariantList levels READ levels NOTIFY levelsChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    // A trim is being written.
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // New recordings are cleaned of the computer's noise as they are saved. On unless turned
    // off, and kept from one start to the next.
    Q_PROPERTY(bool noiseCancellation READ noiseCancellation WRITE setNoiseCancellation NOTIFY noiseCancellationChanged)
    // A recording has stopped and is being cleaned and saved.
    Q_PROPERTY(bool enhancing READ enhancing NOTIFY enhancingChanged)

public:
    explicit VoiceMemos(QObject *parent = nullptr);
    ~VoiceMemos() override;

    QVariantList recordings() const;
    QString encoding() const;
    bool hasInput() const;
    QString inputName() const;
    bool recording() const;
    bool paused() const;
    qint64 recordedDuration() const;
    QVariantList levels() const;
    QString error() const;
    bool busy() const;
    bool noiseCancellation() const;
    void setNoiseCancellation(bool on);
    bool enhancing() const;

    Q_INVOKABLE void startRecording();
    Q_INVOKABLE void pauseRecording();
    Q_INVOKABLE void resumeRecording();
    // Stops and keeps the recording; recordingSaved(id) says when it is on the disk.
    Q_INVOKABLE void stopRecording();

    Q_INVOKABLE void rename(const QString &id, const QString &name);
    Q_INVOKABLE void setFavorite(const QString &id, bool favorite);
    // To Recently Deleted, and back.
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE void recover(const QString &id);
    // Gone for good.
    Q_INVOKABLE void erase(const QString &id);
    Q_INVOKABLE void eraseAllDeleted();
    Q_INVOKABLE QString duplicate(const QString &id);
    // Keeps (keep) or takes out (!keep) the part from `from` to `to`, in milliseconds;
    // trimmed(id, ok) says when it is done.
    Q_INVOKABLE void trim(const QString &id, qint64 from, qint64 to, bool keep);
    Q_INVOKABLE void showInFiles(const QString &id) const;
    Q_INVOKABLE QUrl urlOf(const QString &id) const;

Q_SIGNALS:
    void recordingsChanged();
    void inputChanged();
    void recorderChanged();
    void levelsChanged();
    void errorChanged();
    void busyChanged();
    void noiseCancellationChanged();
    void enhancingChanged();
    void recordingSaved(const QString &id);
    void trimmed(const QString &id, bool ok);

private:
    void load();
    void save() const;
    void purge();
    void recoverUnfinished();
    void findInput();
    void readLevels();
    // Works out a recording's waveform from its file, after those that wait already.
    void computePeaks(const QString &id);
    void computeNextPeaks();
    int indexOf(const QString &id) const;
    QString folder() const;
    QString nextName() const;
    void setError(const QString &error);
    // A recording whose recorder has stopped: kept as it was recorded, or cleaned and then
    // kept, and put in the list.
    void finishRecording();
    void encodeCleaned(const QByteArray &pcm, const QAudioFormat &format, const QString &raw, const QString &base);
    void keepUncleaned(const QString &raw, const QString &base, const QByteArray &pcm = {}, const QAudioFormat &format = {});
    void addRecording(const QString &file, const QByteArray &pcm, const QAudioFormat &format);
    void addRecording(const QString &file);
    void finishCleaning();

    QVariantList m_recordings;
    QStringList m_peaksWaiting;
    bool m_computingPeaks = false;
    QString m_suffix;
    QString m_encoding;
    QMediaFormat::FileFormat m_fileFormat = QMediaFormat::UnspecifiedFormat;
    QMediaFormat::AudioCodec m_codec = QMediaFormat::AudioCodec::Unspecified;
    // What a recording is captured in while it is cleaned before being saved: PCM WAV, or
    // FLAC, both of which keep every sample; Unspecified when neither can be made.
    QMediaFormat::FileFormat m_rawFileFormat = QMediaFormat::UnspecifiedFormat;
    QMediaFormat::AudioCodec m_rawCodec = QMediaFormat::AudioCodec::Unspecified;
    QString m_rawSuffix;

    QAudioDevice m_device;
    QMediaCaptureSession m_session;
    QAudioInput m_input;
    QMediaRecorder m_recorder;
    QAudioSource *m_meter = nullptr;
    QPointer<QIODevice> m_meterDevice;
    // Where the recording is being written, when it is captured uncleaned and then cleaned,
    // and the name it will be saved under once it is.
    QString m_rawFile;
    QString m_pendingBase;
    QVariantList m_levels;
    float m_chunkPeak = 0;
    qint64 m_chunkFrames = 0;
    qint64 m_recordedDuration = 0;
    qint64 m_startedAt = 0;
    QString m_error;
    bool m_busy = false;
    bool m_stopping = false;
    bool m_noiseCancellation = true;
    bool m_enhancing = false;
    QFutureWatcher<QByteArray> *m_cleaning = nullptr;
};
