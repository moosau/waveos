#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QQuickStyle>

namespace
{
// "image://icon/<name>": an icon of the icon theme (the About panel's app icon).
class ThemeIcons : public QQuickImageProvider
{
public:
    ThemeIcons()
        : QQuickImageProvider(QQuickImageProvider::Pixmap)
    {
    }
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requested) override
    {
        const QSize wanted = requested.isValid() ? requested : QSize(128, 128);
        const QPixmap pixmap = QIcon::fromTheme(id).pixmap(wanted);
        if (size) {
            *size = pixmap.size();
        }
        return pixmap;
    }
};
}

// WaveOS's Voice Memos: recordings from the microphone, played back,
// trimmed, renamed and deleted. The window is in qml/, the recordings and the recorder in
// src/VoiceMemos (Qt Multimedia).
int main(int argc, char *argv[])
{
    // Qt's own PipeWire backend cannot read the format of some inputs (a source whose format
    // is fixed rather than offered as a choice, as PipeWire's virtual and remapped sources
    // are), and leaves them out; its PulseAudio backend, which PipeWire's pulse server
    // answers, lists every input the system has.
    if (qEnvironmentVariableIsEmpty("QT_AUDIO_BACKEND")) {
        qputenv("QT_AUDIO_BACKEND", "pulseaudio");
    }
    QApplication app(argc, argv);
    // Where its settings and recordings are kept: ~/.config/waveos/waveos-voicememos.conf and
    // ~/.local/share/waveos/waveos-voicememos.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-voicememos"));
    app.setApplicationDisplayName(QStringLiteral("Voice Memos"));
    app.setApplicationVersion(QStringLiteral("1.0"));
    app.setDesktopFileName(QStringLiteral("org.waveos.VoiceMemos"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.VoiceMemos")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSVoiceMemos", "Main");
    return app.exec();
}
