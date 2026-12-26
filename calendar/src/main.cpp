#include "ThemeIcons.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>
#include <QUrl>

// WaveOS's Calendar (qml/), its calendars kept by Evolution Data
// Server (shared/pim), so that they are the same ones other programs see and those of a
// CalDAV account are kept in step with its server.
namespace
{
const QString busName = QStringLiteral("org.waveos.Calendar");
const QString busPath = QStringLiteral("/Calendar");

// What a second start, or Search's Actions, hands to the first: a day to show, a
// calendar file to import, or a new event.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Calendar")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Open(const QString &date, const QString &file)
    {
        Q_EMIT openRequested(date, file);
    }
    Q_SCRIPTABLE void NewEvent()
    {
        Q_EMIT newEventRequested();
    }

Q_SIGNALS:
    void openRequested(const QString &date, const QString &file);
    void newEventRequested();
};
}

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-calendar.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-calendar"));
    app.setApplicationDisplayName(QStringLiteral("Calendar"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is: the window's app id, by which the Dock finds its icon.
    app.setDesktopFileName(QStringLiteral("org.waveos.Calendar"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        QIcon::setThemeName(theme.isEmpty() ? QStringLiteral("WaveOS") : theme);
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Calendar")));

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Keeps track of events."));
    arguments.addHelpOption();
    const QCommandLineOption dateOption(QStringLiteral("date"), QStringLiteral("The day to show (yyyy-mm-dd)."), QStringLiteral("date"));
    arguments.addOption(dateOption);
    const QCommandLineOption newOption(QStringLiteral("new"), QStringLiteral("Make a new event."));
    arguments.addOption(newOption);
    arguments.addPositionalArgument(QStringLiteral("file"), QStringLiteral("A calendar file (.ics) to add."), QStringLiteral("[file]"));
    arguments.process(app);
    QString file = arguments.positionalArguments().value(0);
    if (!file.isEmpty()) {
        const QUrl url = QUrl::fromUserInput(file, QDir::currentPath());
        file = url.isLocalFile() ? url.toLocalFile() : QString();
    }
    const QString date = arguments.value(dateOption);
    const bool startNew = arguments.isSet(newOption);

    // One Calendar: started again, it hands what it was given to the one open.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        QDBusMessage request;
        if (startNew) {
            request = QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("NewEvent"));
        } else {
            request = QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Open"));
            request.setArguments({date, file});
        }
        bus.call(request, QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    engine.rootContext()->setContextProperty(QStringLiteral("startDate"), date);
    engine.rootContext()->setContextProperty(QStringLiteral("startFile"), file);
    engine.rootContext()->setContextProperty(QStringLiteral("startNew"), startNew);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSCalendar", "Main");
    return app.exec();
}

#include "main.moc"
