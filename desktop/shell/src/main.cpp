#include "Appearance.h"
#include "InputSources.h"
#include "Battery.h"
#include "Bluetooth.h"
#include "SystemControls.h"
#include "Leaving.h"
#include "Machine.h"
#include "Network.h"
#include "Notifications.h"
#include "ShellPrefs.h"
#include "Usage.h"
#include "NowPlaying.h"
#include "Screenshot.h"
#include "Search.h"
#include "StatusNotifier.h"
#include "Updates.h"
#include "StoreUpdates.h"
#include "Struts.h"
#include "Brightness.h"
#include "Clipboard.h"
#include "DockStore.h"
#include "Files.h"
#include "FrontWindow.h"
#include "ThemeIcons.h"
#include "WallpaperKeeper.h"
#include "Wallpapers.h"
#include "WindowPictures.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QQuickStyle>
#include <QSettings>
#include <QTimer>

namespace
{
// Set for a shell that is the one of a second desktop on another screen (screens/).
const char secondDesktop[] = "WAVEOS_SECOND_DESKTOP";

// Apps publish their menus for a menu bar only while something says it will show them.
// On this system that is a part of the session's service daemon, started on request.
void announceMenuBar()
{
    QDBusMessage start = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kded6"), QStringLiteral("/kded"), QStringLiteral("org.kde.kded6"), QStringLiteral("loadModule"));
    start.setArguments({QStringLiteral("appmenu")});
    QDBusConnection::sessionBus().asyncCall(start);
}

// Keeps a window that is always up (the menu bar, the desktop's widgets) up. The window
// manager takes a layer-shell window away when the screen it is on goes (a screen unplugged
// or turned off, a new screen layout, waking from sleep), and the window is closed with it:
// the bar was gone until the computer was restarted. It is put up again, on the main screen
// there is then, as soon as there is one.
void keepUp(QObject *object)
{
    auto *window = qobject_cast<QQuickWindow *>(object);
    if (!window) {
        return;
    }
    auto putUp = [window] {
        if (window->isVisible() || QGuiApplication::screens().isEmpty()) {
            return;
        }
        window->setScreen(QGuiApplication::primaryScreen());
        window->show();
    };
    auto soon = [window, putUp] {
        QTimer::singleShot(400, window, putUp);
    };
    QObject::connect(window, &QWindow::visibleChanged, window, [soon](bool visible) {
        if (!visible) {
            soon();
        }
    });
    QObject::connect(qGuiApp, &QGuiApplication::screenAdded, window, soon);
    QObject::connect(qGuiApp, &QGuiApplication::primaryScreenChanged, window, soon);
}
}

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("waveos-shell"));
    app.setDesktopFileName(QStringLiteral("waveos-shell"));
    // Every control here is drawn by the shell; none is borrowed from a desktop's style.
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    // The shell's windows come and go (Search, Control Center, the bar while its screen is
    // away); none closing is a reason for the shell to stop.
    app.setQuitOnLastWindowClosed(false);

    // Same as Settings: keep the WaveOS / Breeze icon theme even if this process was started
    // without the Plasma session's XDG_CONFIG_DIRS (for example from SSH during testing).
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

    announceMenuBar();

    Appearance appearance;
    Machine machine;
    Network network;
    Battery battery;
    NowPlaying nowPlaying;
    Wallpapers wallpapers;
    WallpaperKeeper keeper(&wallpapers);
    Search search;
    Screenshot screenshot;
    Updates updates;
    StoreUpdates storeUpdates;
    Struts struts;
    Brightness brightness;
    Clipboard clipboard;
    Files files;
    FrontWindow frontWindow;
    // How long the screen is on, and what is in front, for Settings (Battery, Screen Time).
    Usage usage(&frontWindow);
    // Each copy is said to come from the app in front when it came.
    clipboard.setFrontWindow(&frontWindow);
    // A screenshot saved to the clipboard goes through the clipboard's own helper.
    screenshot.setClipboard(&clipboard);
    // Other apps' status icons, for the menu bar.
    StatusNotifier statusNotifier;
    // Control Center's Bluetooth, and what its smaller controls do.
    Bluetooth bluetooth;
    SystemControls systemControls;
    // The notification server. The second desktop has a message bus of its own, and serves
    // the apps on it; only the main one keeps the list from one start to the next, and
    // waits for the name if anything else has it.
    Notifications notifications(!qEnvironmentVariableIsSet(secondDesktop));
    ShellPrefs shellPrefs;
    // The Dock's settings, the counts on its icons and the Trash.
    DockStore dockStore;
    // Asks before the session ends, in place of the desktop's own prompt.
    Leaving leaving;
    // Pictures of the windows put away in the Dock.
    WindowPictures windowPictures(&screenshot);
    notifications.serve(!qEnvironmentVariableIsSet(secondDesktop));
    InputSources inputSources;
    QQmlApplicationEngine engine;
    // Screen recording's encoder is a QML type, made in the shell's engine.
    screenshot.setEngine(&engine);
    engine.rootContext()->setContextProperty(QStringLiteral("inputSources"), &inputSources);
    engine.rootContext()->setContextProperty(QStringLiteral("appearance"), &appearance);
    engine.rootContext()->setContextProperty(QStringLiteral("machine"), &machine);
    engine.rootContext()->setContextProperty(QStringLiteral("network"), &network);
    engine.rootContext()->setContextProperty(QStringLiteral("battery"), &battery);
    engine.rootContext()->setContextProperty(QStringLiteral("nowPlaying"), &nowPlaying);
    engine.rootContext()->setContextProperty(QStringLiteral("wallpapers"), &wallpapers);
    engine.rootContext()->setContextProperty(QStringLiteral("wallpaperKeeper"), &keeper);
    engine.rootContext()->setContextProperty(QStringLiteral("search"), &search);
    engine.rootContext()->setContextProperty(QStringLiteral("screenshot"), &screenshot);
    engine.rootContext()->setContextProperty(QStringLiteral("updates"), &updates);
    engine.rootContext()->setContextProperty(QStringLiteral("storeUpdates"), &storeUpdates);
    engine.rootContext()->setContextProperty(QStringLiteral("struts"), &struts);
    engine.rootContext()->setContextProperty(QStringLiteral("brightness"), &brightness);
    engine.rootContext()->setContextProperty(QStringLiteral("clipboard"), &clipboard);
    engine.rootContext()->setContextProperty(QStringLiteral("files"), &files);
    engine.rootContext()->setContextProperty(QStringLiteral("frontWindow"), &frontWindow);
    engine.rootContext()->setContextProperty(QStringLiteral("notifications"), &notifications);
    engine.rootContext()->setContextProperty(QStringLiteral("shellPrefs"), &shellPrefs);
    engine.rootContext()->setContextProperty(QStringLiteral("dockStore"), &dockStore);
    engine.rootContext()->setContextProperty(QStringLiteral("leaving"), &leaving);
    engine.rootContext()->setContextProperty(QStringLiteral("windowPictures"), &windowPictures);
    engine.addImageProvider(QStringLiteral("window"), windowPictures.provider());
    engine.rootContext()->setContextProperty(QStringLiteral("statusNotifier"), &statusNotifier);
    engine.rootContext()->setContextProperty(QStringLiteral("bluetooth"), &bluetooth);
    engine.rootContext()->setContextProperty(QStringLiteral("systemControls"), &systemControls);
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    engine.addImageProvider(QStringLiteral("tray"), new StatusNotifierIcons(&statusNotifier));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSShell", "MenuBar");
    keepUp(engine.rootObjects().isEmpty() ? nullptr : engine.rootObjects().constLast());
    engine.loadFromModule("WaveOSShell", "Dock");
    keepUp(engine.rootObjects().isEmpty() ? nullptr : engine.rootObjects().constLast());
    engine.loadFromModule("WaveOSShell", "Search");
    engine.loadFromModule("WaveOSShell", "NotificationBanners");
    engine.loadFromModule("WaveOSShell", "LeaveDialog");
    // What is done once for the whole machine is the main desktop's to do.
    if (!qEnvironmentVariableIsSet(secondDesktop)) {
        engine.loadFromModule("WaveOSShell", "ScreenSaver");
        engine.loadFromModule("WaveOSShell", "UpdateDialog");
        engine.loadFromModule("WaveOSShell", "ScreenshotBar");
        // The Meta+Shift+4 crosshair, the floating thumbnail and the timer's countdown.
        engine.loadFromModule("WaveOSShell", "ScreenshotOverlay");
        engine.loadFromModule("WaveOSShell", "ScreenshotThumbnail");
        engine.loadFromModule("WaveOSShell", "ScreenshotCountdown");
        // The widgets on the desktop, which keep one layout for the account.
        engine.loadFromModule("WaveOSShell", "DesktopWidgets");
        keepUp(engine.rootObjects().isEmpty() ? nullptr : engine.rootObjects().constLast());
    }
    return app.exec();
}
