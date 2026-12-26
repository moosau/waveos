#include "ScreenRecorder.h"

#include "qwayland-zkde-screencast-unstable-v1.h"

#include <QDebug>
#include <QFile>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QTimer>
#include <QWaylandClientExtensionTemplate>

#include <wayland-util.h>

// The window manager's screencast protocol: one object for the whole program, from which
// each stream is asked for.
class Screencasting : public QWaylandClientExtensionTemplate<Screencasting>, public QtWayland::zkde_screencast_unstable_v1
{
public:
    // Version 5: a region's stream at the largest scale of the screens it is on.
    Screencasting()
        : QWaylandClientExtensionTemplate<Screencasting>(5)
    {
        initialize();
    }
    ~Screencasting() override
    {
        if (isInitialized()) {
            destroy();
        }
    }
};

// One stream: the window manager says the PipeWire node it made for it, or why it could not.
class ScreencastStream : public QObject, public QtWayland::zkde_screencast_stream_unstable_v1
{
    Q_OBJECT

public:
    explicit ScreencastStream(::zkde_screencast_stream_unstable_v1 *stream)
    {
        init(stream);
    }
    ~ScreencastStream() override
    {
        if (isInitialized()) {
            close();
        }
    }

Q_SIGNALS:
    void created(quint32 node);
    void failed(const QString &why);
    void closed();

protected:
    void zkde_screencast_stream_unstable_v1_created(uint32_t node) override
    {
        Q_EMIT created(node);
    }
    void zkde_screencast_stream_unstable_v1_failed(const QString &error) override
    {
        Q_EMIT failed(error);
    }
    void zkde_screencast_stream_unstable_v1_closed() override
    {
        Q_EMIT closed();
    }
};

namespace
{
// PipeWireRecord's encoders and states (KPipeWire's PipeWireBaseEncodedStream).
const int encoderH264Main = 3;
const int stateIdle = 0;
const int stateRecording = 1;
// The pointer as the stream is to have it: left out, or drawn into the picture.
const uint pointerHidden = 1;
const uint pointerEmbedded = 2;
}

ScreenRecorder::ScreenRecorder(QObject *parent)
    : QObject(parent)
{
}

ScreenRecorder::~ScreenRecorder()
{
    if (m_record) {
        QMetaObject::invokeMethod(m_record, "stop");
        delete m_record;
    }
}

void ScreenRecorder::setEngine(QQmlEngine *engine)
{
    m_engine = engine;
}

bool ScreenRecorder::busy() const
{
    return m_stream != nullptr;
}

void ScreenRecorder::start(const QRect &area, bool pointer, const QString &file)
{
    if (busy()) {
        Q_EMIT failed(QStringLiteral("already recording"));
        return;
    }
    if (!m_casting) {
        m_casting = std::make_unique<Screencasting>();
    }
    if (!m_casting->isActive()) {
        Q_EMIT failed(QStringLiteral("the window manager offers no screencasting to the shell"));
        return;
    }
    m_file = file;
    m_started = false;
    m_stopping = false;
    // H.264 wants a picture of even sides.
    const uint width = qMax(2, area.width() & ~1);
    const uint height = qMax(2, area.height() & ~1);
    const double scale = m_casting->QtWayland::zkde_screencast_unstable_v1::version() >= 5 ? 0.0 : 1.0;
    m_stream = std::make_unique<ScreencastStream>(m_casting->stream_region(area.x(), area.y(), width, height, wl_fixed_from_double(scale),
                                                                           pointer ? pointerEmbedded : pointerHidden));
    connect(m_stream.get(), &ScreencastStream::created, this, &ScreenRecorder::streamReady);
    connect(m_stream.get(), &ScreencastStream::failed, this, [this](const QString &why) {
        end();
        Q_EMIT failed(why);
    });
    connect(m_stream.get(), &ScreencastStream::closed, this, [this] {
        // The window manager ended it (the screen went away): what there is is kept.
        stop();
    });
}

void ScreenRecorder::streamReady(quint32 node)
{
    if (!m_engine) {
        end();
        Q_EMIT failed(QStringLiteral("no QML engine"));
        return;
    }
    QQmlComponent component(m_engine);
    component.setData("import org.kde.pipewire.record\nPipeWireRecord {}\n", QUrl());
    m_record = component.create();
    if (!m_record) {
        const QString why = component.errorString();
        end();
        Q_EMIT failed(why);
        return;
    }
    m_record->setParent(this);
    connect(m_record, SIGNAL(stateChanged()), this, SLOT(recorderStateChanged()));
    connect(m_record, SIGNAL(errorFound(QString)), this, SLOT(recorderFailed(QString)));
    QFile::remove(m_file);
    m_record->setProperty("nodeId", node);
    m_record->setProperty("encoder", encoderH264Main);
    m_record->setProperty("output", m_file);
    // Its "active" cannot be set from outside; start() and stop() are what start and stop it.
    QMetaObject::invokeMethod(m_record, "start");
}

void ScreenRecorder::recorderStateChanged()
{
    if (!m_record) {
        return;
    }
    const int state = m_record->property("state").toInt();
    if (state == stateRecording && !m_started) {
        m_started = true;
        Q_EMIT started();
    } else if (state == stateIdle && m_stopping) {
        const QString file = m_file;
        end();
        Q_EMIT finished(file);
    }
}

// The encoder could not go on. Before the film began there is nothing to keep; after, what
// was written is.
void ScreenRecorder::recorderFailed(const QString &why)
{
    if (!m_started) {
        end();
        Q_EMIT failed(why);
        return;
    }
    qWarning() << "waveos-shell: the screen recorder says:" << why;
}

void ScreenRecorder::stop()
{
    if (!busy() || m_stopping) {
        return;
    }
    m_stopping = true;
    if (!m_record || m_record->property("state").toInt() == stateIdle) {
        const QString file = m_file;
        end();
        Q_EMIT finished(file);
        return;
    }
    // The encoder writes what it holds and closes the file, then goes idle.
    QMetaObject::invokeMethod(m_record, "stop");
    // Should it never say so, the film is taken as it is after a while.
    QTimer::singleShot(10000, this, [this, record = m_record] {
        if (m_stopping && m_record == record) {
            const QString file = m_file;
            end();
            Q_EMIT finished(file);
        }
    });
}

void ScreenRecorder::end()
{
    if (m_record) {
        m_record->disconnect(this);
        m_record->deleteLater();
        m_record = nullptr;
    }
    m_stream.reset();
    m_stopping = false;
    m_started = false;
}

#include "ScreenRecorder.moc"
