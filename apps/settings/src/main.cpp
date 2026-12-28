#include "Accounts.h"
#include "Applications.h"
#include "Appearance.h"
#include "Battery.h"
#include "Bluetooth.h"
#include "Controllers.h"
#include "Dock.h"
#include "Firewall.h"
#include "Inputs.h"
#include "Keyboard.h"
#include "Machine.h"
#include "Network.h"
#include "Prefs.h"
#include "Printers.h"
#include "Privacy.h"
#include "Region.h"
#include "Shortcuts.h"
#include "Sound.h"
#include "System.h"
#include "ThemeIcons.h"
#include "Updates.h"
#include "Wallpapers.h"

#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QApplication>
#include <QDir>
#include <QFile>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

namespace
{
// Where the Settings that is open can be reached by one started after it.
const QString busName = QStringLiteral("org.waveos.Settings");
const QString busPath = QStringLiteral("/Settings");
}

int main(int argc, char *argv[])
{
    // The kind of application that can have the system's file dialog; nothing else in
    // Settings is drawn with widgets.
    // The app database (default apps, login items) reads Plasma's menu by the prefix the
    // session sets; started from anywhere else, Settings sets it itself.
    if (qEnvironmentVariableIsEmpty("XDG_MENU_PREFIX") && QFile::exists(QStringLiteral("/etc/xdg/menus/plasma-applications.menu"))) {
        qputenv("XDG_MENU_PREFIX", "plasma-");
    }
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("waveos-settings"));
    app.setApplicationDisplayName(QStringLiteral("Settings"));
    app.setDesktopFileName(QStringLiteral("waveos-settings"));
    // Every control here is the design system's (WaveOS.Design); none is borrowed from a
    // desktop's style. Basic is only for what Qt draws itself (a file dialog's fallback).
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // Icon theme for the sidebar tiles. Without this, a start that does not inherit the
    // Plasma session's XDG_CONFIG_DIRS falls back to hicolor and every tile is blank.
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        defaults.beginGroup(QStringLiteral("Icons"));
        QString theme = defaults.value(QStringLiteral("Theme")).toString();
        defaults.endGroup();
        if (theme.isEmpty()) {
            theme = QStringLiteral("WaveOS-dark");
        }
        QIcon::setThemeName(theme);
        QIcon::setFallbackThemeName(theme.contains(QStringLiteral("dark"), Qt::CaseInsensitive)
                ? QStringLiteral("breeze-dark")
                : QStringLiteral("breeze"));
    }

    // waveos-settings --pane sound opens at that pane; the menu bar's status icons use it.
    QCommandLineParser arguments;
    const QCommandLineOption pane(QStringLiteral("pane"), QStringLiteral("The pane to open at, by its title."), QStringLiteral("title"));
    arguments.addOption(pane);
    arguments.addHelpOption();
    arguments.process(app);

    // There is one Settings: started again, it hands what was asked to the one open.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerService(busName)) {
        QDBusMessage request = QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("open"));
        request.setArguments({arguments.value(pane)});
        bus.call(request);
        return 0;
    }

    System system;
    bus.registerObject(busPath, &system, QDBusConnection::ExportScriptableSlots);
    Appearance appearance;
    Wallpapers wallpapers;
    Network network;
    Accounts accounts;
    Battery battery;
    Dock dock;
    Machine machine;
    Privacy privacy;
    // The pages' own backends: each talks to the service the desktop itself uses.
    Prefs prefs;
    Inputs inputs;
    Keyboard keyboard;
    Shortcuts shortcuts;
    Bluetooth bluetooth;
    Applications applications;
    Printers printers;
    Firewall firewall;
    Region region;
    Controllers controllers;
    Sound sound;
    Updates updates;
    // Destroy the engine before the objects referenced by its bindings.
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("initialPane"), arguments.value(pane));
    engine.rootContext()->setContextProperty(QStringLiteral("network"), &network);
    engine.rootContext()->setContextProperty(QStringLiteral("prefs"), &prefs);
    engine.rootContext()->setContextProperty(QStringLiteral("inputs"), &inputs);
    engine.rootContext()->setContextProperty(QStringLiteral("keyboard"), &keyboard);
    engine.rootContext()->setContextProperty(QStringLiteral("shortcuts"), &shortcuts);
    engine.rootContext()->setContextProperty(QStringLiteral("bluetooth"), &bluetooth);
    engine.rootContext()->setContextProperty(QStringLiteral("applications"), &applications);
    engine.rootContext()->setContextProperty(QStringLiteral("printers"), &printers);
    engine.rootContext()->setContextProperty(QStringLiteral("firewall"), &firewall);
    engine.rootContext()->setContextProperty(QStringLiteral("region"), &region);
    engine.rootContext()->setContextProperty(QStringLiteral("controllers"), &controllers);
    engine.rootContext()->setContextProperty(QStringLiteral("sound"), &sound);
    engine.rootContext()->setContextProperty(QStringLiteral("system"), &system);
    engine.rootContext()->setContextProperty(QStringLiteral("wallpapers"), &wallpapers);
    engine.rootContext()->setContextProperty(QStringLiteral("appearance"), &appearance);
    engine.rootContext()->setContextProperty(QStringLiteral("accounts"), &accounts);
    engine.rootContext()->setContextProperty(QStringLiteral("battery"), &battery);
    engine.rootContext()->setContextProperty(QStringLiteral("dock"), &dock);
    engine.rootContext()->setContextProperty(QStringLiteral("machine"), &machine);
    engine.rootContext()->setContextProperty(QStringLiteral("privacy"), &privacy);
    engine.rootContext()->setContextProperty(QStringLiteral("updates"), &updates);
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSSettings", "Main");
    return app.exec();
}

