#include "VoiceMemos.h"

#include "NoiseSuppressor.h"

#include <QAudioBuffer>
#include <QAudioBufferInput>
#include <QAudioDecoder>
#include <QAudioSource>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QMediaDevices>
#include <QSaveFile>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QTimer>

#include <QtConcurrent>

#include <cmath>
#include <functional>
#include <memory>

namespace
{
// How long a deleted recording is kept.
const qint64 keptDeleted = 30LL * 24 * 3600 * 1000;
// The waveform kept for each recording: twenty-five peaks a second, a bar every 4 points of
// the 100 to a second.
const int peaksPerSecond = 25;
// The levels shown while recording: as many. peaksPerSecond must divide it.
const int levelsPerSecond = 25;

// A sample of PCM audio, -1 to 1.
float sampleAt(const char *data, const QAudioFormat &format, qint64 index)
{
    switch (format.sampleFormat()) {
    case QAudioFormat::UInt8:
        return (static_cast<unsigned char>(data[index]) - 128) / 128.0f;
    case QAudioFormat::Int16:
        return reinterpret_cast<const qint16 *>(data)[index] / 32768.0f;
    case QAudioFormat::Int32:
        return reinterpret_cast<const qint32 *>(data)[index] / 2147483648.0f;
    case QAudioFormat::Float:
        return reinterpret_cast<const float *>(data)[index];
    default:
        return 0;
    }
}

// A peak as the waveform draws it: loudness on a 50 dB scale, 0 to 1.
double levelOf(float peak)
{
    const double db = 20 * std::log10(std::max(1e-5f, std::abs(peak)));
    return std::clamp((db + 50) / 50, 0.0, 1.0);
}

// Finds the peaks of PCM audio, `perSecond` of them a second, as the audio comes: a piece at a
// time, in pieces of any length, of which it keeps nothing but the peaks.
class PeakFinder
{
public:
    explicit PeakFinder(int perSecond)
        : m_perSecond(perSecond)
    {
    }

    void add(const char *pcm, qint64 bytes, const QAudioFormat &format)
    {
        const int frameBytes = format.bytesPerFrame();
        if (frameBytes <= 0 || format.sampleRate() <= 0) {
            return;
        }
        m_rate = format.sampleRate();
        const qint64 chunk = std::max(1, m_rate / m_perSecond);
        const int channels = format.channelCount();
        const qint64 frames = bytes / frameBytes;
        for (qint64 f = 0; f < frames; ++f) {
            for (int c = 0; c < channels; ++c) {
                m_peak = std::max(m_peak, std::abs(sampleAt(pcm, format, f * channels + c)));
            }
            if (++m_inChunk >= chunk) {
                endChunk();
            }
        }
        m_frames += frames;
    }

    // All of them, the last of what was left over. Asked for once, at the end.
    QVariantList peaks()
    {
        if (m_inChunk > 0) {
            endChunk();
        }
        return m_peaks;
    }

    // How long the audio was, in milliseconds.
    qint64 duration() const
    {
        return m_rate > 0 ? m_frames * 1000 / m_rate : 0;
    }

private:
    void endChunk()
    {
        m_peaks.append(std::round(levelOf(m_peak) * 1000) / 1000);
        m_peak = 0;
        m_inChunk = 0;
    }

    const int m_perSecond;
    int m_rate = 0;
    qint64 m_frames = 0;
    qint64 m_inChunk = 0;
    float m_peak = 0;
    QVariantList m_peaks;
};

// The peaks of PCM audio, `perSecond` of them a second.
QVariantList peaksOf(const QByteArray &pcm, const QAudioFormat &format, int perSecond)
{
    PeakFinder finder(perSecond);
    finder.add(pcm.constData(), pcm.size(), format);
    return finder.peaks();
}

// Decodes a file, which it only reads, and gives `piece` its audio as it comes; then calls
// `done(whether it went well)`, once.
void decodePieces(const QString &file, QObject *context, std::function<void(const QAudioBuffer &)> piece, std::function<void(bool)> done)
{
    auto *decoder = new QAudioDecoder(context);
    QAudioFormat wanted;
    wanted.setSampleFormat(QAudioFormat::Int16);
    decoder->setAudioFormat(wanted);
    // An error can be followed by an end, or by another error.
    const auto end = [decoder, done](bool ok) {
        decoder->disconnect();
        decoder->deleteLater();
        done(ok);
    };
    QObject::connect(decoder, &QAudioDecoder::bufferReady, decoder, [decoder, piece] {
        const QAudioBuffer buffer = decoder->read();
        if (buffer.isValid()) {
            piece(buffer);
        }
    });
    QObject::connect(decoder, &QAudioDecoder::finished, decoder, [end] {
        // A copy, since the end takes this function away with the connection.
        const auto last = end;
        last(true);
    });
    QObject::connect(decoder, qOverload<QAudioDecoder::Error>(&QAudioDecoder::error), decoder, [end](QAudioDecoder::Error) {
        const auto last = end;
        last(false);
    });
    decoder->setSource(QUrl::fromLocalFile(file));
    decoder->start();
}

// Decodes a whole file into PCM, then calls `done(pcm, format)`; an empty format on failure.
void decodeFile(const QString &file, QObject *context, std::function<void(QByteArray, QAudioFormat)> done)
{
    auto pcm = std::make_shared<QByteArray>();
    auto format = std::make_shared<QAudioFormat>();
    decodePieces(
        file, context,
        [pcm, format](const QAudioBuffer &buffer) {
            *format = buffer.format();
            pcm->append(buffer.constData<char>(), buffer.byteCount());
        },
        [pcm, format, done](bool ok) {
            ok ? done(*pcm, *format) : done({}, {});
        });
}
}

VoiceMemos::VoiceMemos(QObject *parent)
    : QObject(parent)
{
    // What the recordings are saved as: AAC in .m4a where the system's encoders can;
    // otherwise the first of Opus, FLAC and WAV they can.
    struct Choice {
        QMediaFormat::FileFormat file;
        QMediaFormat::AudioCodec codec;
        const char *suffix;
        const char *name;
    };
    const Choice choices[] = {
        {QMediaFormat::Mpeg4Audio, QMediaFormat::AudioCodec::AAC, "m4a", "AAC (.m4a)"},
        {QMediaFormat::Ogg, QMediaFormat::AudioCodec::Opus, "ogg", "Opus (.ogg)"},
        {QMediaFormat::FLAC, QMediaFormat::AudioCodec::FLAC, "flac", "FLAC (.flac)"},
        {QMediaFormat::Wave, QMediaFormat::AudioCodec::Wave, "wav", "WAV (.wav)"},
    };
    for (const Choice &choice : choices) {
        QMediaFormat format(choice.file);
        if (format.supportedAudioCodecs(QMediaFormat::Encode).contains(choice.codec)) {
            m_fileFormat = choice.file;
            m_codec = choice.codec;
            m_suffix = QString::fromLatin1(choice.suffix);
            m_encoding = QString::fromLatin1(choice.name);
            break;
        }
    }

    // What a recording is caught in while it is cleaned before being saved: PCM in a WAV
    // if that can be written, otherwise FLAC. Both keep every sample, so cleaning it loses
    // nothing of the voice; if neither can be written, recordings are saved uncleaned.
    struct RawChoice {
        QMediaFormat::FileFormat file;
        QMediaFormat::AudioCodec codec;
        const char *suffix;
    };
    const RawChoice rawChoices[] = {
        {QMediaFormat::Wave, QMediaFormat::AudioCodec::Wave, "wav"},
        {QMediaFormat::FLAC, QMediaFormat::AudioCodec::FLAC, "flac"},
    };
    for (const RawChoice &choice : rawChoices) {
        QMediaFormat format(choice.file);
        if (format.supportedAudioCodecs(QMediaFormat::Encode).contains(choice.codec)) {
            m_rawFileFormat = choice.file;
            m_rawCodec = choice.codec;
            m_rawSuffix = QString::fromLatin1(choice.suffix);
            break;
        }
    }

    m_noiseCancellation = QSettings().value(QStringLiteral("noiseCancellation"), true).toBool();

    m_session.setAudioInput(&m_input);
    m_session.setRecorder(&m_recorder);
    connect(&m_recorder, &QMediaRecorder::durationChanged, this, [this](qint64 duration) {
        m_recordedDuration = duration;
        Q_EMIT levelsChanged();
    });
    connect(&m_recorder, &QMediaRecorder::errorOccurred, this, [this](QMediaRecorder::Error, const QString &text) {
        setError(text);
    });
    connect(&m_recorder, &QMediaRecorder::recorderStateChanged, this, [this](QMediaRecorder::RecorderState state) {
        if (state != QMediaRecorder::StoppedState || !m_stopping) {
            Q_EMIT recorderChanged();
            return;
        }
        m_stopping = false;
        Q_EMIT recorderChanged();
        finishRecording();
    });

    auto *devices = new QMediaDevices(this);
    connect(devices, &QMediaDevices::audioInputsChanged, this, &VoiceMemos::findInput);
    findInput();

    QDir().mkpath(folder());
    load();
    purge();
    recoverUnfinished();
}

VoiceMemos::~VoiceMemos()
{
    if (m_recorder.recorderState() != QMediaRecorder::StoppedState) {
        m_recorder.stop();
    }
}

QString VoiceMemos::folder() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/Recordings");
}

void VoiceMemos::load()
{
    QFile file(folder() + QStringLiteral("/recordings.json"));
    if (file.open(QIODevice::ReadOnly)) {
        m_recordings = QJsonDocument::fromJson(file.readAll()).array().toVariantList();
    }
    // A recording whose file is gone is gone; one with no waveform, or
    // with the coarser one kept before (ten peaks a second), gets one.
    QVariantList kept;
    for (const QVariant &entry : std::as_const(m_recordings)) {
        const QVariantMap r = entry.toMap();
        if (QFileInfo::exists(folder() + QLatin1Char('/') + r.value(QStringLiteral("file")).toString())) {
            kept.append(r);
        }
    }
    m_recordings = kept;
    for (const QVariant &entry : std::as_const(m_recordings)) {
        const QVariantMap r = entry.toMap();
        const double wanted = r.value(QStringLiteral("duration")).toDouble() / 1000 * peaksPerSecond;
        const auto have = r.value(QStringLiteral("peaks")).toList().size();
        if (have == 0 || have < wanted * 0.8) {
            computePeaks(r.value(QStringLiteral("id")).toString());
        }
    }
}

void VoiceMemos::save() const
{
    QSaveFile file(folder() + QStringLiteral("/recordings.json"));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(QJsonArray::fromVariantList(m_recordings)).toJson(QJsonDocument::Compact));
        file.commit();
    }
}

void VoiceMemos::purge()
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    bool changed = false;
    for (int i = int(m_recordings.size()) - 1; i >= 0; --i) {
        const QVariantMap r = m_recordings.at(i).toMap();
        if (r.value(QStringLiteral("deleted")).toBool() && now - r.value(QStringLiteral("deletedAt")).toLongLong() > keptDeleted) {
            QFile::remove(folder() + QLatin1Char('/') + r.value(QStringLiteral("file")).toString());
            m_recordings.removeAt(i);
            changed = true;
        }
    }
    if (changed) {
        save();
    }
}

void VoiceMemos::recoverUnfinished()
{
    // What a stop or a start left behind when it did not finish: a file being written, one
    // held aside while another took its name, or a lossless recording whose cleaning never
    // finished. The first two are tidied; the last is kept as a recording, since it is a
    // whole recording of the voice, uncleaned.
    QDir dir(folder());
    QSet<QString> names;
    QSet<QString> ids;
    for (const QVariant &entry : std::as_const(m_recordings)) {
        const QVariantMap r = entry.toMap();
        names.insert(r.value(QStringLiteral("file")).toString());
        ids.insert(r.value(QStringLiteral("id")).toString());
    }

    bool changed = false;
    QStringList recovered;
    const QFileInfoList files = dir.entryInfoList(QDir::Files | QDir::Hidden);
    for (const QFileInfo &entry : files) {
        const QString name = entry.fileName();
        if (name.endsWith(QStringLiteral(".before-enhancing"))) {
            QString original = entry.absoluteFilePath();
            original.chop(QStringLiteral(".before-enhancing").size());
            if (QFileInfo::exists(original)) {
                QFile::remove(entry.absoluteFilePath());
            } else {
                QFile::rename(entry.absoluteFilePath(), original);
            }
            continue;
        }
        if (name.contains(QStringLiteral(".enhancing.")) || name.startsWith(QStringLiteral(".trimming."))) {
            QFile::remove(entry.absoluteFilePath());
            continue;
        }
        if (name.startsWith(QLatin1Char('.')) || entry.size() == 0) {
            continue;
        }
        const QString suffix = entry.suffix();
        if ((suffix != m_suffix && suffix != m_rawSuffix) || names.contains(name) || ids.contains(entry.completeBaseName())) {
            continue;
        }
        const QString id = entry.completeBaseName();
        m_recordings.prepend(QVariantMap{
            {QStringLiteral("id"), id},
            {QStringLiteral("file"), name},
            {QStringLiteral("name"), nextName()},
            {QStringLiteral("created"), entry.lastModified().toMSecsSinceEpoch()},
            {QStringLiteral("duration"), 0},
            {QStringLiteral("favorite"), false},
            {QStringLiteral("deleted"), false},
            {QStringLiteral("deletedAt"), 0},
            {QStringLiteral("peaks"), QVariantList{}},
        });
        names.insert(name);
        ids.insert(id);
        recovered.append(id);
        changed = true;
    }
    if (changed) {
        save();
        for (const QString &id : std::as_const(recovered)) {
            computePeaks(id);
        }
    }
}

void VoiceMemos::findInput()
{
    m_device = QMediaDevices::defaultAudioInput();
    m_input.setDevice(m_device);
    Q_EMIT inputChanged();
}

QVariantList VoiceMemos::recordings() const
{
    return m_recordings;
}

QString VoiceMemos::encoding() const
{
    return m_encoding;
}

bool VoiceMemos::hasInput() const
{
    return !m_device.isNull();
}

QString VoiceMemos::inputName() const
{
    return m_device.description();
}

bool VoiceMemos::recording() const
{
    return m_recorder.recorderState() != QMediaRecorder::StoppedState || m_stopping;
}

bool VoiceMemos::paused() const
{
    return m_recorder.recorderState() == QMediaRecorder::PausedState;
}

qint64 VoiceMemos::recordedDuration() const
{
    return m_recordedDuration;
}

QVariantList VoiceMemos::levels() const
{
    return m_levels;
}

QString VoiceMemos::error() const
{
    return m_error;
}

bool VoiceMemos::busy() const
{
    return m_busy;
}

bool VoiceMemos::noiseCancellation() const
{
    return m_noiseCancellation;
}

void VoiceMemos::setNoiseCancellation(bool on)
{
    if (m_noiseCancellation == on) {
        return;
    }
    m_noiseCancellation = on;
    QSettings().setValue(QStringLiteral("noiseCancellation"), on);
    Q_EMIT noiseCancellationChanged();
}

bool VoiceMemos::enhancing() const
{
    return m_enhancing;
}

void VoiceMemos::setError(const QString &error)
{
    m_error = error;
    Q_EMIT errorChanged();
}

QString VoiceMemos::nextName() const
{
    // "New Recording", then "New Recording 2", as Voice Memos names them where it does not
    // know the place.
    QStringList names;
    for (const QVariant &entry : m_recordings) {
        names.append(entry.toMap().value(QStringLiteral("name")).toString());
    }
    QString name = QStringLiteral("New Recording");
    for (int n = 2; names.contains(name); ++n) {
        name = QStringLiteral("New Recording %1").arg(n);
    }
    return name;
}

void VoiceMemos::startRecording()
{
    if (recording() || m_enhancing) {
        return;
    }
    findInput();
    if (m_device.isNull()) {
        setError(QStringLiteral("There is no microphone."));
        return;
    }
    setError(QString());
    m_levels.clear();
    m_recordedDuration = 0;
    m_chunkPeak = 0;
    m_chunkFrames = 0;
    m_startedAt = QDateTime::currentMSecsSinceEpoch();

    // With noise cancellation on, the recording is caught in a lossless file and cleaned
    // before it is saved; the format chosen for recordings is used for the cleaned one.
    const bool clean = m_noiseCancellation && m_rawFileFormat != QMediaFormat::UnspecifiedFormat;
    const QString base = folder() + QLatin1Char('/')
        + QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss-zzz"));
    m_pendingBase = clean ? base : QString();
    m_rawFile = clean ? base + QLatin1Char('.') + m_rawSuffix : QString();

    QMediaFormat format(clean ? m_rawFileFormat : m_fileFormat);
    format.setAudioCodec(clean ? m_rawCodec : m_codec);
    m_recorder.setMediaFormat(format);
    m_recorder.setQuality(QMediaRecorder::HighQuality);
    m_recorder.setAudioChannelCount(1);
    m_recorder.setAudioSampleRate(48000);
    m_recorder.setOutputLocation(QUrl::fromLocalFile(clean ? m_rawFile : base + QLatin1Char('.') + m_suffix));
    m_recorder.record();

    // The levels, from the same input, read beside the recorder.
    QAudioFormat meterFormat;
    meterFormat.setSampleRate(16000);
    meterFormat.setChannelCount(1);
    meterFormat.setSampleFormat(QAudioFormat::Int16);
    if (!m_device.isFormatSupported(meterFormat)) {
        meterFormat = m_device.preferredFormat();
    }
    m_meter = new QAudioSource(m_device, meterFormat, this);
    m_meterDevice = m_meter->start();
    if (m_meterDevice) {
        connect(m_meterDevice, &QIODevice::readyRead, this, &VoiceMemos::readLevels);
    }
    Q_EMIT recorderChanged();
    Q_EMIT levelsChanged();
}

void VoiceMemos::readLevels()
{
    if (!m_meter || !m_meterDevice) {
        return;
    }
    const QByteArray data = m_meterDevice->readAll();
    if (paused()) {
        return;
    }
    const QAudioFormat format = m_meter->format();
    const int frameBytes = format.bytesPerFrame();
    if (frameBytes <= 0) {
        return;
    }
    const qint64 frames = data.size() / frameBytes;
    const qint64 chunk = format.sampleRate() / levelsPerSecond;
    bool added = false;
    for (qint64 f = 0; f < frames; ++f) {
        for (int c = 0; c < format.channelCount(); ++c) {
            m_chunkPeak = std::max(m_chunkPeak, std::abs(sampleAt(data.constData(), format, f * format.channelCount() + c)));
        }
        if (++m_chunkFrames >= chunk) {
            m_levels.append(levelOf(m_chunkPeak));
            m_chunkPeak = 0;
            m_chunkFrames = 0;
            added = true;
        }
    }
    if (added) {
        Q_EMIT levelsChanged();
    }
}

void VoiceMemos::pauseRecording()
{
    m_recorder.pause();
}

void VoiceMemos::resumeRecording()
{
    m_recorder.record();
}

void VoiceMemos::stopRecording()
{
    if (m_recorder.recorderState() == QMediaRecorder::StoppedState) {
        return;
    }
    m_stopping = true;
    m_recorder.stop();
}

void VoiceMemos::finishRecording()
{
    if (m_meter) {
        m_meter->stop();
        m_meter->deleteLater();
        m_meter = nullptr;
    }
    const QString file = m_recorder.actualLocation().toLocalFile();
    if (!QFileInfo::exists(file) || QFileInfo(file).size() == 0) {
        m_rawFile.clear();
        m_pendingBase.clear();
        setError(QStringLiteral("The recording couldn’t be saved."));
        return;
    }

    // A recording caught losslessly to be cleaned: decoded, cleaned and saved as usual.
    const bool caught = !m_rawFile.isEmpty() && !m_pendingBase.isEmpty()
        && QFileInfo(file).absoluteFilePath() == QFileInfo(m_rawFile).absoluteFilePath();
    if (!caught) {
        m_rawFile.clear();
        m_pendingBase.clear();
        addRecording(file);
        return;
    }

    const QString raw = m_rawFile;
    const QString base = m_pendingBase;
    m_rawFile.clear();
    m_pendingBase.clear();
    m_enhancing = true;
    Q_EMIT enhancingChanged();

    decodeFile(raw, this, [this, raw, base](const QByteArray &pcm, const QAudioFormat &format) {
        const bool usable = !pcm.isEmpty() && format.isValid() && format.sampleRate() == 48000
            && format.channelCount() == 1 && format.sampleFormat() == QAudioFormat::Int16;
        if (!usable) {
            keepUncleaned(raw, base, pcm, format);
            return;
        }
        m_cleaning = new QFutureWatcher<QByteArray>(this);
        connect(m_cleaning, &QFutureWatcher<QByteArray>::finished, this, [this, raw, base, format] {
            const QByteArray cleaned = m_cleaning ? m_cleaning->result() : QByteArray();
            if (cleaned.isEmpty()) {
                keepUncleaned(raw, base);
                return;
            }
            encodeCleaned(cleaned, format, raw, base);
        });
        m_cleaning->setFuture(QtConcurrent::run(&cleanVoiceRecording, pcm));
    });
}

void VoiceMemos::encodeCleaned(const QByteArray &pcm, const QAudioFormat &format, const QString &raw, const QString &base)
{
    // The cleaned samples are recorded into the format chosen for recordings, into a file
    // beside the raw one; when it is whole it takes the raw one's place.
    auto *session = new QMediaCaptureSession(this);
    auto *input = new QAudioBufferInput(format, session);
    auto *recorder = new QMediaRecorder(session);
    session->setAudioBufferInput(input);
    session->setRecorder(recorder);
    QMediaFormat mediaFormat(m_fileFormat);
    mediaFormat.setAudioCodec(m_codec);
    recorder->setMediaFormat(mediaFormat);
    recorder->setQuality(QMediaRecorder::HighQuality);
    recorder->setAutoStop(true);
    const QString target = base + QLatin1Char('.') + m_suffix;
    const QString temporary = base + QStringLiteral(".enhancing.") + m_suffix;
    QFile::remove(temporary);
    recorder->setOutputLocation(QUrl::fromLocalFile(temporary));

    auto sent = std::make_shared<qint64>(0);
    const qint64 chunk = 4096LL * format.bytesPerFrame();
    connect(input, &QAudioBufferInput::readyToSendAudioBuffer, input, [input, pcm, sent, chunk, format] {
        while (*sent < pcm.size()) {
            const QByteArray part = pcm.mid(*sent, chunk);
            const qint64 startUs = format.durationForBytes(int(*sent));
            if (!input->sendAudioBuffer(QAudioBuffer(part, format, startUs))) {
                return;
            }
            *sent += part.size();
        }
        // An empty buffer: the end, and the recorder stops of itself.
        input->sendAudioBuffer(QAudioBuffer());
    });

    auto finished = std::make_shared<bool>(false);
    connect(recorder, &QMediaRecorder::recorderStateChanged, session, [this, session, raw, base, target, temporary, pcm, format, finished](QMediaRecorder::RecorderState state) {
        if (state != QMediaRecorder::StoppedState || *finished) {
            return;
        }
        *finished = true;
        bool ok = QFileInfo(temporary).size() > 0;
        if (ok) {
            // The raw recording stands aside while the cleaned one takes its name, in case
            // the rename fails and it has to stay.
            const QString aside = target + QStringLiteral(".before-enhancing");
            if (QFileInfo::exists(target)) {
                ok = QFile::rename(target, aside);
                if (ok && !QFile::rename(temporary, target)) {
                    QFile::rename(aside, target);
                    ok = false;
                } else if (ok) {
                    QFile::remove(aside);
                }
            } else {
                ok = QFile::rename(temporary, target);
            }
        }
        QFile::remove(temporary);
        if (ok) {
            if (QFileInfo(raw).absoluteFilePath() != QFileInfo(target).absoluteFilePath()) {
                QFile::remove(raw);
            }
            addRecording(target, pcm, format);
            finishCleaning();
        } else {
            keepUncleaned(raw, base);
        }
        session->deleteLater();
    });
    connect(recorder, &QMediaRecorder::errorOccurred, session, [this, session, raw, base, temporary, finished](QMediaRecorder::Error, const QString &text) {
        if (*finished) {
            return;
        }
        *finished = true;
        QFile::remove(temporary);
        setError(text);
        keepUncleaned(raw, base);
        session->deleteLater();
    });
    recorder->record();
}

void VoiceMemos::keepUncleaned(const QString &raw, const QString &base, const QByteArray &pcm, const QAudioFormat &format)
{
    QString file = raw;
    if (!raw.isEmpty() && !base.isEmpty()) {
        const QString target = base + QLatin1Char('.') + m_rawSuffix;
        if (QFileInfo(raw).absoluteFilePath() != QFileInfo(target).absoluteFilePath()
            && QFile::rename(raw, target)) {
            file = target;
        }
    }
    if (!file.isEmpty() && QFileInfo::exists(file) && QFileInfo(file).size() > 0) {
        if (!pcm.isEmpty() && format.isValid()) {
            addRecording(file, pcm, format);
        } else {
            addRecording(file);
        }
    } else {
        setError(QStringLiteral("The recording couldn’t be saved."));
    }
    finishCleaning();
}

void VoiceMemos::addRecording(const QString &file, const QByteArray &pcm, const QAudioFormat &format)
{
    if (!QFileInfo::exists(file) || QFileInfo(file).size() == 0) {
        setError(QStringLiteral("The recording couldn’t be saved."));
        return;
    }
    const QString id = QFileInfo(file).completeBaseName();
    m_recordings.prepend(QVariantMap{
        {QStringLiteral("id"), id},
        {QStringLiteral("file"), QFileInfo(file).fileName()},
        {QStringLiteral("name"), nextName()},
        {QStringLiteral("created"), m_startedAt > 0 ? m_startedAt : QDateTime::currentMSecsSinceEpoch()},
        {QStringLiteral("duration"), format.durationForBytes(int(pcm.size())) / 1000},
        {QStringLiteral("favorite"), false},
        {QStringLiteral("deleted"), false},
        {QStringLiteral("deletedAt"), 0},
        {QStringLiteral("peaks"), peaksOf(pcm, format, peaksPerSecond)},
    });
    m_startedAt = 0;
    save();
    Q_EMIT recordingsChanged();
    Q_EMIT recordingSaved(id);
}

void VoiceMemos::addRecording(const QString &file)
{
    if (!QFileInfo::exists(file) || QFileInfo(file).size() == 0) {
        setError(QStringLiteral("The recording couldn’t be saved."));
        return;
    }
    // The waveform kept: the levels seen while recording.
    QVariantList peaks;
    for (int i = 0; i < m_levels.size(); i += levelsPerSecond / peaksPerSecond) {
        double peak = 0;
        for (int j = i; j < std::min<int>(m_levels.size(), i + levelsPerSecond / peaksPerSecond); ++j) {
            peak = std::max(peak, m_levels.at(j).toDouble());
        }
        peaks.append(peak);
    }
    const QString id = QFileInfo(file).completeBaseName();
    m_recordings.prepend(QVariantMap{
        {QStringLiteral("id"), id},
        {QStringLiteral("file"), QFileInfo(file).fileName()},
        {QStringLiteral("name"), nextName()},
        {QStringLiteral("created"), m_startedAt > 0 ? m_startedAt : QDateTime::currentMSecsSinceEpoch()},
        {QStringLiteral("duration"), m_recordedDuration},
        {QStringLiteral("favorite"), false},
        {QStringLiteral("deleted"), false},
        {QStringLiteral("deletedAt"), 0},
        {QStringLiteral("peaks"), peaks},
    });
    m_startedAt = 0;
    save();
    Q_EMIT recordingsChanged();
    Q_EMIT recordingSaved(id);
    // The exact waveform, from the file itself.
    computePeaks(id);
}

void VoiceMemos::finishCleaning()
{
    if (m_cleaning) {
        m_cleaning->deleteLater();
        m_cleaning = nullptr;
    }
    if (m_enhancing) {
        m_enhancing = false;
        Q_EMIT enhancingChanged();
    }
}

int VoiceMemos::indexOf(const QString &id) const
{
    for (int i = 0; i < m_recordings.size(); ++i) {
        if (m_recordings.at(i).toMap().value(QStringLiteral("id")).toString() == id) {
            return i;
        }
    }
    return -1;
}

void VoiceMemos::rename(const QString &id, const QString &name)
{
    const int i = indexOf(id);
    if (i < 0 || name.trimmed().isEmpty()) {
        return;
    }
    QVariantMap r = m_recordings.at(i).toMap();
    r.insert(QStringLiteral("name"), name.trimmed());
    m_recordings[i] = r;
    save();
    Q_EMIT recordingsChanged();
}

void VoiceMemos::setFavorite(const QString &id, bool favorite)
{
    const int i = indexOf(id);
    if (i < 0) {
        return;
    }
    QVariantMap r = m_recordings.at(i).toMap();
    r.insert(QStringLiteral("favorite"), favorite);
    m_recordings[i] = r;
    save();
    Q_EMIT recordingsChanged();
}

void VoiceMemos::remove(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) {
        return;
    }
    QVariantMap r = m_recordings.at(i).toMap();
    r.insert(QStringLiteral("deleted"), true);
    r.insert(QStringLiteral("deletedAt"), QDateTime::currentMSecsSinceEpoch());
    m_recordings[i] = r;
    save();
    Q_EMIT recordingsChanged();
}

void VoiceMemos::recover(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) {
        return;
    }
    QVariantMap r = m_recordings.at(i).toMap();
    r.insert(QStringLiteral("deleted"), false);
    r.insert(QStringLiteral("deletedAt"), 0);
    m_recordings[i] = r;
    save();
    Q_EMIT recordingsChanged();
}

void VoiceMemos::erase(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) {
        return;
    }
    QFile::remove(folder() + QLatin1Char('/') + m_recordings.at(i).toMap().value(QStringLiteral("file")).toString());
    m_recordings.removeAt(i);
    save();
    Q_EMIT recordingsChanged();
}

void VoiceMemos::eraseAllDeleted()
{
    for (int i = int(m_recordings.size()) - 1; i >= 0; --i) {
        const QVariantMap r = m_recordings.at(i).toMap();
        if (r.value(QStringLiteral("deleted")).toBool()) {
            QFile::remove(folder() + QLatin1Char('/') + r.value(QStringLiteral("file")).toString());
            m_recordings.removeAt(i);
        }
    }
    save();
    Q_EMIT recordingsChanged();
}

QString VoiceMemos::duplicate(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) {
        return QString();
    }
    QVariantMap r = m_recordings.at(i).toMap();
    const QString source = folder() + QLatin1Char('/') + r.value(QStringLiteral("file")).toString();
    const QString newId = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss-zzz"));
    const QString file = newId + QLatin1Char('.') + QFileInfo(source).suffix();
    if (!QFile::copy(source, folder() + QLatin1Char('/') + file)) {
        return QString();
    }
    r.insert(QStringLiteral("id"), newId);
    r.insert(QStringLiteral("file"), file);
    r.insert(QStringLiteral("name"), r.value(QStringLiteral("name")).toString() + QStringLiteral(" copy"));
    r.insert(QStringLiteral("created"), QDateTime::currentMSecsSinceEpoch());
    r.insert(QStringLiteral("favorite"), false);
    m_recordings.insert(i, r);
    save();
    Q_EMIT recordingsChanged();
    return newId;
}

QUrl VoiceMemos::urlOf(const QString &id) const
{
    const int i = indexOf(id);
    if (i < 0) {
        return QUrl();
    }
    return QUrl::fromLocalFile(folder() + QLatin1Char('/') + m_recordings.at(i).toMap().value(QStringLiteral("file")).toString());
}

void VoiceMemos::showInFiles(const QString &id) const
{
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.FileManager1"),
                                                          QStringLiteral("/org/freedesktop/FileManager1"),
                                                          QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("ShowItems"));
    message.setArguments({QStringList{urlOf(id).toString()}, QString()});
    QDBusConnection::sessionBus().asyncCall(message);
}

void VoiceMemos::computePeaks(const QString &id)
{
    // One recording at a time: after an update every one kept can need its waveform again.
    if (!m_peaksWaiting.contains(id)) {
        m_peaksWaiting.append(id);
    }
    QTimer::singleShot(0, this, &VoiceMemos::computeNextPeaks);
}

void VoiceMemos::computeNextPeaks()
{
    if (m_computingPeaks) {
        return;
    }
    QString id;
    QString file;
    while (file.isEmpty()) {
        if (m_peaksWaiting.isEmpty()) {
            return;
        }
        id = m_peaksWaiting.takeFirst();
        // Erased while it waited, it has none.
        file = urlOf(id).toLocalFile();
    }
    m_computingPeaks = true;
    const QFileInfo before(file);
    const qint64 size = before.size();
    const QDateTime changed = before.lastModified();
    auto finder = std::make_shared<PeakFinder>(peaksPerSecond);
    decodePieces(
        file, this,
        [finder](const QAudioBuffer &buffer) {
            finder->add(buffer.constData<char>(), buffer.byteCount(), buffer.format());
        },
        [this, id, file, size, changed, finder](bool ok) {
            m_computingPeaks = false;
            const int i = indexOf(id);
            const QVariantList peaks = finder->peaks();
            // One trimmed meanwhile has its new waveform already; this is the old one's.
            const QFileInfo after(file);
            if (ok && i >= 0 && !peaks.isEmpty() && after.size() == size && after.lastModified() == changed) {
                QVariantMap r = m_recordings.at(i).toMap();
                r.insert(QStringLiteral("peaks"), peaks);
                r.insert(QStringLiteral("duration"), finder->duration());
                m_recordings[i] = r;
                // Kept one by one: stopped before the last, the next start does those left (load).
                save();
                Q_EMIT recordingsChanged();
            }
            QTimer::singleShot(0, this, &VoiceMemos::computeNextPeaks);
        });
}

void VoiceMemos::trim(const QString &id, qint64 from, qint64 to, bool keep)
{
    const int at = indexOf(id);
    if (at < 0 || m_busy || to <= from) {
        Q_EMIT trimmed(id, false);
        return;
    }
    m_busy = true;
    Q_EMIT busyChanged();
    const QString source = urlOf(id).toLocalFile();
    decodeFile(source, this, [this, id, source, from, to, keep](const QByteArray &pcm, const QAudioFormat &format) {
        const auto fail = [this, id] {
            m_busy = false;
            Q_EMIT busyChanged();
            Q_EMIT trimmed(id, false);
        };
        if (!format.isValid() || pcm.isEmpty()) {
            fail();
            return;
        }
        const int frameBytes = format.bytesPerFrame();
        const qint64 total = pcm.size() / frameBytes;
        const qint64 a = std::clamp<qint64>(from * format.sampleRate() / 1000, 0, total);
        const qint64 b = std::clamp<qint64>(to * format.sampleRate() / 1000, a, total);
        const QByteArray kept = keep ? pcm.mid(a * frameBytes, (b - a) * frameBytes)
                                     : pcm.left(a * frameBytes) + pcm.mid(b * frameBytes);
        if (kept.isEmpty()) {
            fail();
            return;
        }

        // Recorded again from the samples kept, in the recording's own format.
        auto *session = new QMediaCaptureSession(this);
        auto *input = new QAudioBufferInput(format, session);
        auto *recorder = new QMediaRecorder(session);
        session->setAudioBufferInput(input);
        session->setRecorder(recorder);
        QMediaFormat mediaFormat(m_fileFormat);
        mediaFormat.setAudioCodec(m_codec);
        recorder->setMediaFormat(mediaFormat);
        recorder->setQuality(QMediaRecorder::HighQuality);
        recorder->setAutoStop(true);
        const QString temporary = QFileInfo(source).absolutePath() + QStringLiteral("/.trimming.") + QFileInfo(source).suffix();
        QFile::remove(temporary);
        recorder->setOutputLocation(QUrl::fromLocalFile(temporary));

        auto sent = std::make_shared<qint64>(0);
        const qint64 chunk = 4096LL * frameBytes;
        connect(input, &QAudioBufferInput::readyToSendAudioBuffer, input, [input, kept, sent, chunk, format] {
            while (*sent < kept.size()) {
                const QByteArray part = kept.mid(*sent, chunk);
                const qint64 startUs = format.durationForBytes(int(*sent));
                if (!input->sendAudioBuffer(QAudioBuffer(part, format, startUs))) {
                    return;
                }
                *sent += part.size();
            }
            // An empty buffer: the end, and the recorder stops of itself.
            input->sendAudioBuffer(QAudioBuffer());
        });
        auto finished = std::make_shared<bool>(false);
        connect(recorder, &QMediaRecorder::recorderStateChanged, session, [this, session, recorder, id, source, temporary, kept, format, finished](QMediaRecorder::RecorderState state) {
            if (state != QMediaRecorder::StoppedState || *finished) {
                return;
            }
            *finished = true;
            // The original is kept aside until the trimmed one is in its place.
            const QString aside = source + QStringLiteral(".untrimmed");
            bool ok = QFileInfo(temporary).size() > 0 && QFile::rename(source, aside);
            if (ok && !QFile::rename(temporary, source)) {
                QFile::rename(aside, source);
                ok = false;
            }
            QFile::remove(aside);
            QFile::remove(temporary);
            const int i = indexOf(id);
            if (ok && i >= 0) {
                QVariantMap r = m_recordings.at(i).toMap();
                r.insert(QStringLiteral("duration"), format.durationForBytes(int(kept.size())) / 1000);
                r.insert(QStringLiteral("peaks"), peaksOf(kept, format, peaksPerSecond));
                m_recordings[i] = r;
                save();
                Q_EMIT recordingsChanged();
            }
            m_busy = false;
            Q_EMIT busyChanged();
            Q_EMIT trimmed(id, ok);
            session->deleteLater();
            Q_UNUSED(recorder);
        });
        connect(recorder, &QMediaRecorder::errorOccurred, session, [this, session, id, finished](QMediaRecorder::Error, const QString &text) {
            if (*finished) {
                return;
            }
            *finished = true;
            setError(text);
            m_busy = false;
            Q_EMIT busyChanged();
            Q_EMIT trimmed(id, false);
            session->deleteLater();
        });
        recorder->record();
    });
}
