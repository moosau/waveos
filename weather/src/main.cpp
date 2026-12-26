#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QQuickStyle>

namespace
{
// "image://icon/<name>": an icon of the icon theme (the About panel's app icon).
class ThemeIcons : public QQuickImageProvider
{
public:
    ThemeIcons()
        : QQuickImageProvider(QQuickImageProvider::Pixmap)
    {
    }
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requested) override
    {
        const QSize wanted = requested.isValid() ? requested : QSize(128, 128);
        const QPixmap pixmap = QIcon::fromTheme(id).pixmap(wanted);
        if (size) {
            *size = pixmap.size();
        }
        return pixmap;
    }
};
}

// WaveOS's Weather: the weather where the computer is and in the cities
// kept, from Open-Meteo. The window and all it does are in qml/.
int main(int argc, char *argv[])
{
    // A QApplication: its menus are Qt.labs.platform's, which need the widgets to fall back on.
    QApplication app(argc, argv);
    // Where its settings are kept (~/.config/waveos/waveos-weather.conf): the cities and the units.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-weather"));
    app.setApplicationDisplayName(QStringLiteral("Weather"));
    app.setApplicationVersion(QStringLiteral("1.0"));
    // The launcher entry it is: the window's app id, by which the Dock finds its icon and
    // name, and by which GeoClue knows who asks where the computer is.
    app.setDesktopFileName(QStringLiteral("org.waveos.Weather"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Weather")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    // WAVEOS_APPEARANCE=dark (or light) draws Weather so whatever the system's is.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSWeather", "Main");
    return app.exec();
}
