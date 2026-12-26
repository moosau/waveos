#include "Stickies.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

#include <cstring>

// WaveOS's Stickies: coloured notes on the desktop, each a little window of its
// own (qml/), kept between sessions (Stickies).
//   waveos-stickies           open Stickies, and its notes
//   waveos-stickies --login   at login: open it only if it was open when the session ended
namespace
{
const QString busName = QStringLiteral("org.waveos.Stickies");
const QString busPath = QStringLiteral("/Stickies");

// What a second start hands to the first: bring the notes forward.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Stickies")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Activate()
    {
        Q_EMIT activated();
    }

Q_SIGNALS:
    void activated();
};
}

int main(int argc, char *argv[])
{
    bool login = false;
    for (int i = 1; i < argc; ++i) {
        login = login || std::strcmp(argv[i], "--login") == 0;
    }
    if (login && !Stickies::wasOpen()) {
        return 0;
    }
    // Each note is put back where it was left, which a Wayland window cannot ask for: the
    // notes are X11 windows (through XWayland), whose places the window manager keeps.
    if (qEnvironmentVariableIsEmpty("QT_QPA_PLATFORM") && !qEnvironmentVariableIsEmpty("DISPLAY")) {
        qputenv("QT_QPA_PLATFORM", "xcb");
    }

    // Its menus are Qt.labs.platform's, which need the widgets to fall back on.
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-stickies"));
    app.setApplicationDisplayName(QStringLiteral("Stickies"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is: the windows' app id, by which the Dock finds its icon.
    app.setDesktopFileName(QStringLiteral("org.waveos.Stickies"));
    // Closing the last note does not quit Stickies; Quit does.
    app.setQuitOnLastWindowClosed(false);
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        if (theme.isEmpty()) {
            theme = QStringLiteral("WaveOS");
        }
        QIcon::setThemeName(theme);
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Stickies")));

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        bus.call(QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Activate")), QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    Stickies stickies;
    // Logging out: the notes are kept, and Stickies comes back at the next login.
    QObject::connect(&app, &QGuiApplication::commitDataRequest, &stickies, [&stickies] {
        stickies.setSessionEnding();
    });
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("stickies"), &stickies);
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSStickies", "Main");
    return app.exec();
}

#include "main.moc"
