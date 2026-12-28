#pragma once

#include <QObject>
#include <QPointer>
#include <QRect>
#include <QString>

#include <memory>

class QQmlEngine;
class Screencasting;
class ScreencastStream;

// Records a part of the screen into a film, for the screenshot toolbar's Record Entire
// Screen and Record Selected Portion. The window manager hands out the picture of that part
// as a PipeWire stream (its zkde_screencast protocol, which it lets the shell use because
// waveos-shell.desktop asks for it), and KDE's PipeWire recorder (the PipeWireRecord of
// org.kde.pipewire.record, which is what Spectacle records with) encodes it as H.264 into
// a .mov film, as WaveOS writes one. Nothing of Spectacle's is shown.
class ScreenRecorder : public QObject
{
    Q_OBJECT

public:
    explicit ScreenRecorder(QObject *parent = nullptr);
    ~ScreenRecorder() override;

    // The QML engine the recorder is made in (it is a QML type, with no C++ headers).
    void setEngine(QQmlEngine *engine);

    // Starts recording `area` (in the desktop's coordinates) into `file`, the pointer
    // drawn into it or not. Says started() once the film has begun, or failed().
    void start(const QRect &area, bool pointer, const QString &file);
    // Ends the film; finished() says when it is written.
    void stop();
    bool busy() const;

Q_SIGNALS:
    void started();
    void finished(const QString &file);
    void failed(const QString &why);

private Q_SLOTS:
    void recorderStateChanged();
    void recorderFailed(const QString &why);

private:
    void streamReady(quint32 node);
    void end();

    QQmlEngine *m_engine = nullptr;
    std::unique_ptr<Screencasting> m_casting;
    std::unique_ptr<ScreencastStream> m_stream;
    QPointer<QObject> m_record;
    QString m_file;
    bool m_started = false;
    bool m_stopping = false;
};
