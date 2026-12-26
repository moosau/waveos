#include "Alarms.h"
#include "Cities.h"
#include "Ringer.h"
#include "ThemeIcons.h"
#include "Timers.h"

#include <QApplication>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

#include <cstring>

// WaveOS's Clock: World Clock, Alarms, Stopwatch and Timers (qml/). The same
// program rings the alarms and timers, started by the user manager when they go off:
//   waveos-clock --fire                  ring the alarms due now (the alarms' timer)
//   waveos-clock --ring alarm:<id>       ring one alarm until it is answered
//   waveos-clock --ring timer:<id>       ring one timer until it is answered
namespace
{
const QString busName = QStringLiteral("org.waveos.Clock");
const QString busPath = QStringLiteral("/Clock");

// What a second start hands to the first: come forward.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Clock")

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

void name(QCoreApplication &app)
{
    // Where its settings are kept: ~/.config/waveos/waveos-clock.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-clock"));
    app.setApplicationVersion(QStringLiteral("0.1"));
}
}

int main(int argc, char *argv[])
{
    // Ringing and firing need no window: no display, no widgets.
    if (argc >= 2 && (std::strcmp(argv[1], "--fire") == 0 || std::strcmp(argv[1], "--ring") == 0)) {
        QCoreApplication app(argc, argv);
        name(app);
        if (std::strcmp(argv[1], "--fire") == 0) {
            Alarms::fire();
            return 0;
        }
        if (argc < 3) {
            return 2;
        }
        Ringer ringer(QString::fromLocal8Bit(argv[2]));
        if (!ringer.valid()) {
            return 1;
        }
        return app.exec();
    }

    // Its menus are Qt.labs.platform's, which need the widgets to fall back on.
    QApplication app(argc, argv);
    name(app);
    app.setApplicationDisplayName(QStringLiteral("Clock"));
    // The launcher entry it is: the window's app id, by which the Dock finds its icon.
    app.setDesktopFileName(QStringLiteral("org.waveos.Clock"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        if (theme.isEmpty()) {
            theme = QStringLiteral("WaveOS");
        }
        QIcon::setThemeName(theme);
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Clock")));

    // There is one Clock: started again, it brings the one open forward.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        bus.call(QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Activate")), QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    Cities cities;
    Alarms alarms;
    Timers timers;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("cities"), &cities);
    engine.rootContext()->setContextProperty(QStringLiteral("alarms"), &alarms);
    engine.rootContext()->setContextProperty(QStringLiteral("timers"), &timers);
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is, and
    // WAVEOS_CLOCK_PAGE opens a page (world, alarms, stopwatch, timers): for screenshots.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.rootContext()->setContextProperty(QStringLiteral("startPage"), qEnvironmentVariable("WAVEOS_CLOCK_PAGE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSClock", "Main");
    return app.exec();
}

#include "main.moc"
