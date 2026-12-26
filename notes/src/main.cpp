#include "Store.h"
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

// WaveOS's Notes: folders at the side, a folder's notes in a list, and the
// note chosen in the editor (qml/); the notes are kept on the computer (Store).
namespace
{
const QString busName = QStringLiteral("org.waveos.Notes");
const QString busPath = QStringLiteral("/Notes");

// What a second start, or Search's Actions, hands to the one open: come forward, or make
// a note.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Notes")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Activate()
    {
        Q_EMIT activated();
    }
    Q_SCRIPTABLE void NewNote()
    {
        Q_EMIT newNoteRequested();
    }

Q_SIGNALS:
    void activated();
    void newNoteRequested();
};
}

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-notes.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-notes"));
    app.setApplicationDisplayName(QStringLiteral("Notes"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is: the window's app id, by which the Dock finds its icon.
    app.setDesktopFileName(QStringLiteral("org.waveos.Notes"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        if (theme.isEmpty()) {
            theme = QStringLiteral("WaveOS");
        }
        QIcon::setThemeName(theme);
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Notes")));

    // There is one Notes: started again, it brings the one open forward, or makes a note in
    // it when it was started with --new.
    const bool startNew = app.arguments().contains(QStringLiteral("--new"));
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        bus.call(QDBusMessage::createMethodCall(busName, busPath, busName,
                                                startNew ? QStringLiteral("NewNote") : QStringLiteral("Activate")),
                 QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    Store store;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("store"), &store);
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    engine.rootContext()->setContextProperty(QStringLiteral("startNew"), startNew);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is: for checking
    // both appearances.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSNotes", "Main");
    return app.exec();
}

#include "main.moc"
