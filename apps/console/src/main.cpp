#include "Journal.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

// WaveOS's Console: its window (qml/) over the system's journal and its crash and log
// reports (Journal).
int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-console"));
    app.setApplicationDisplayName(QStringLiteral("Console"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    app.setDesktopFileName(QStringLiteral("org.waveos.Console"));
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
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Console")));

    Journal journal;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("journal"), &journal);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is; WAVEOS_CONSOLE_VIEW
    // opens it at device, boot, crash or log, and WAVEOS_CONSOLE_STREAM=1 starts streaming:
    // for checking it.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.rootContext()->setContextProperty(QStringLiteral("startView"), qEnvironmentVariable("WAVEOS_CONSOLE_VIEW"));
    engine.rootContext()->setContextProperty(QStringLiteral("startStreaming"), qEnvironmentVariableIntValue("WAVEOS_CONSOLE_STREAM") == 1);
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSConsole", "Main");
    return app.exec();
}
