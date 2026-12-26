#include "settingsbackend.h"
#include "waveosprefs.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

void qml_register_types_WaveOS_Kit();
void qml_register_types_WaveOS_SettingsCompact();

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("WaveOS"));
    app.setApplicationName(QStringLiteral("WaveOS Settings"));
    app.setApplicationDisplayName(QStringLiteral("WaveOS Settings"));
    app.setDesktopFileName(QStringLiteral("org.waveos.SettingsCompact"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));
    qml_register_types_WaveOS_Kit();
    qml_register_types_WaveOS_SettingsCompact();

    QString pane;
    const QStringList args = app.arguments();
    const int paneIdx = args.indexOf(QStringLiteral("--pane"));
    if (paneIdx >= 0 && paneIdx + 1 < args.size())
        pane = args.at(paneIdx + 1);

    // Single instance: a second launch forwards its --pane deep link to the
    // already-running Settings window over D-Bus and exits.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(QStringLiteral("org.waveos.SettingsCompact"))) {
        QDBusInterface remote(QStringLiteral("org.waveos.SettingsCompact"), QStringLiteral("/Settings"),
                              QStringLiteral("org.waveos.SettingsCompact"), bus);
        if (remote.isValid())
            remote.call(QStringLiteral("showPane"), pane);
        return 0;
    }

    WaveOSPrefs prefs;
    SettingsBackend backend(&prefs);
    backend.setInitialPane(pane);
    if (bus.isConnected())
        bus.registerObject(QStringLiteral("/Settings"), &backend, QDBusConnection::ExportAllSlots);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("Prefs"), &prefs);
    engine.rootContext()->setContextProperty(QStringLiteral("Backend"), &backend);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     []() { QCoreApplication::exit(-1); }, Qt::QueuedConnection);
    engine.loadFromModule(QStringLiteral("WaveOS.SettingsCompact"), QStringLiteral("Main"));
    return app.exec();
}
