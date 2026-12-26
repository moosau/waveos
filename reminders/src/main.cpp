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

// WaveOS's Reminders (qml/), its lists the to-do lists Evolution Data
// Server keeps (shared/pim), so that a CalDAV account's lists are kept in step with its
// server, and due reminders are told of by the calendar agent even with the app closed.
namespace
{
const QString busName = QStringLiteral("org.waveos.Reminders");
const QString busPath = QStringLiteral("/Reminders");

// A second start, or Search's Actions, brings the one open forward, or makes a reminder
// in it.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Reminders")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Open()
    {
        Q_EMIT openRequested();
    }
    Q_SCRIPTABLE void NewReminder()
    {
        Q_EMIT newReminderRequested();
    }

Q_SIGNALS:
    void openRequested();
    void newReminderRequested();
};
}

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-reminders.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-reminders"));
    app.setApplicationDisplayName(QStringLiteral("Reminders"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    app.setDesktopFileName(QStringLiteral("org.waveos.Reminders"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        const QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        QIcon::setThemeName(theme.isEmpty() ? QStringLiteral("WaveOS") : theme);
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Reminders")));

    // Started again, it brings the one open forward, or makes a reminder in it when it was
    // started with --new.
    const bool startNew = app.arguments().contains(QStringLiteral("--new"));
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        bus.call(QDBusMessage::createMethodCall(busName, busPath, busName,
                                                startNew ? QStringLiteral("NewReminder") : QStringLiteral("Open")),
                 QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    engine.rootContext()->setContextProperty(QStringLiteral("startNew"), startNew);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSReminders", "Main");
    return app.exec();
}

#include "main.moc"
