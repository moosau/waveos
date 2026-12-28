#include "SystemInfo.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

// WaveOS's System Information: the report of the computer (qml/), read by SystemInfo.
//   waveos-systeminformation [category]   opens at a part of the report (hardware, usb, ...)
int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-systeminformation"));
    app.setApplicationDisplayName(QStringLiteral("System Information"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    app.setDesktopFileName(QStringLiteral("org.waveos.SystemInformation"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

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
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.SystemInformation")));

    SystemInfo info;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("info"), &info);
    engine.rootContext()->setContextProperty(QStringLiteral("startCategory"), app.arguments().value(1));
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is: for checking it.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSSystemInformation", "Main");
    return app.exec();
}
