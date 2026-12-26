#include "Editor.h"
#include "Library.h"
#include "Thumbnails.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

// WaveOS's Photos: WaveOS's Photos for the pictures and videos in ~/Pictures and the
// folders added in its Settings (qml/), with what it keeps of them in a library of its own
// (Library), thumbnails made and kept by ThumbnailProvider, and edits drawn by Render.
namespace
{
const QString busName = QStringLiteral("org.waveos.Photos");
const QString busPath = QStringLiteral("/Photos");

// What a second start asks of the first: to come forward.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Photos")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Activate()
    {
        Q_EMIT activateRequested();
    }

Q_SIGNALS:
    void activateRequested();
};
}

int main(int argc, char *argv[])
{
    // A QApplication: the open and folder dialogs are the desktop's, made of widgets.
    QApplication app(argc, argv);
    // Settings in ~/.config/waveos/waveos-photos.conf, the library in
    // ~/.local/share/waveos/waveos-photos, thumbnails in ~/.cache/waveos/waveos-photos.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-photos"));
    app.setApplicationDisplayName(QStringLiteral("Photos"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    app.setDesktopFileName(QStringLiteral("org.waveos.Photos"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        QIcon::setThemeName(theme.isEmpty() ? QStringLiteral("WaveOS") : theme);
        QIcon::setFallbackThemeName(QStringLiteral("breeze"));
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Photos")));

    // There is one Photos: started again, it brings the one open forward.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        bus.call(QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Activate")), QDBus::Block, 3000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    Library library;
    Editor editor(&library);
    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("thumb"), new ThumbnailProvider(false));
    engine.addImageProvider(QStringLiteral("render"), new ThumbnailProvider(true));
    engine.addImageProvider(QStringLiteral("edit"), new EditProvider(&editor));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    engine.rootContext()->setContextProperty(QStringLiteral("library"), &library);
    engine.rootContext()->setContextProperty(QStringLiteral("editor"), &editor);
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    // WAVEOS_APPEARANCE=dark (or light) draws Photos so whatever the system's is: for
    // checking both appearances.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSPhotos", "Main");
    return app.exec();
}

#include "main.moc"
