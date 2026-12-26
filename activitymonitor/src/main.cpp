#include "Monitor.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

// WaveOS's Activity Monitor, in place of KDE's System Monitor: its window (qml/), with
// the processes and the computer's figures read by Monitor.
int main(int argc, char *argv[])
{
    // A QApplication: its menus are Qt.labs.platform's, which need the widgets to fall back on.
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-activitymonitor.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-activitymonitor"));
    app.setApplicationDisplayName(QStringLiteral("Activity Monitor"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is: the window's app id, by which the Dock finds its icon.
    app.setDesktopFileName(QStringLiteral("org.waveos.ActivityMonitor"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // The icon theme, for the apps' icons in the list; as Settings sets it, so a start
    // outside the session's environment still finds it.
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
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("utilities-system-monitor")));

    Monitor monitor;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("monitor"), &monitor);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is, and
    // WAVEOS_ACTIVITY_TAB opens it at a tab (0 to 4): for checking it.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.rootContext()->setContextProperty(QStringLiteral("startTab"), qEnvironmentVariableIntValue("WAVEOS_ACTIVITY_TAB"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSActivityMonitor", "Main");
    return app.exec();
}
