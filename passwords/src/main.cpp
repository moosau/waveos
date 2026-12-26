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

// WaveOS's Passwords, which is also its Keyring Access: the Passwords window (qml/),
// showing the account's keyring and Wi-Fi passwords (Keyring).
namespace
{
// Where the Passwords that is open can be reached by one started after it.
const QString busName = QStringLiteral("org.waveos.Passwords");
const QString busPath = QStringLiteral("/Passwords");

// What a second start asks of the first: to come forward.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Passwords")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Raise()
    {
        Q_EMIT raiseRequested();
    }

Q_SIGNALS:
    void raiseRequested();
};
}

int main(int argc, char *argv[])
{
    // The file dialogs (import and export) are the desktop's, which want a QApplication.
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-passwords.conf (the sort order and
    // whether the sidebar shows; never a password).
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-passwords"));
    app.setApplicationDisplayName(QStringLiteral("Passwords"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is: the window's app id, by which the Dock finds its icon.
    app.setDesktopFileName(QStringLiteral("org.waveos.Passwords"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // The icon theme, as the Store sets it, so a start outside the session's environment
    // still finds the app's icon for the lock screen and About.
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        if (theme.isEmpty()) {
            theme = QStringLiteral("WaveOS");
        }
        QIcon::setThemeName(theme);
        QIcon::setFallbackThemeName(theme.contains(QStringLiteral("dark"), Qt::CaseInsensitive) ? QStringLiteral("breeze-dark")
                                                                                                 : QStringLiteral("breeze"));
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Passwords")));

    // There is one Passwords: started again, the one open comes forward.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        bus.call(QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Raise")), QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    // WAVEOS_APPEARANCE=dark (or light) draws Passwords so whatever the system's is: for
    // checking both appearances.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSPasswords", "Main");
    return app.exec();
}

#include "main.moc"
