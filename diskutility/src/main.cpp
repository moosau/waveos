#include "Disks.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>

// WaveOS's Disk Utility, in place of KDE's Partition Manager: its window (qml/) over
// UDisks2 (Disks).
int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-diskutility"));
    app.setApplicationDisplayName(QStringLiteral("Disk Utility"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    app.setDesktopFileName(QStringLiteral("org.waveos.DiskUtility"));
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
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.gnome.DiskUtility")));

    Disks disks;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("disks"), &disks);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is: for checking it.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSDiskUtility", "Main");
    return app.exec();
}
