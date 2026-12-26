#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QSettings>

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

// WaveOS's Calculator, in place of KDE's KCalc: the window and all it does are in qml/.
int main(int argc, char *argv[])
{
    // A QApplication: its menus are Qt.labs.platform's, which need the widgets to fall back on.
    QApplication app(argc, argv);
    // Where its settings are kept (~/.config/waveos/waveos-calculator.conf): the keypad and
    // whether the history shows.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-calculator"));
    app.setApplicationDisplayName(QStringLiteral("Calculator"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is, org.waveos.Calculator.desktop: the window's app id, by which
    // the Dock finds its icon and name.
    app.setDesktopFileName(QStringLiteral("org.waveos.Calculator"));

    // Convert's kinds gained Currency, which units.js lists after Area: a kind saved before
    // it existed points one place too early, and is moved along once.
    QSettings settings;
    if (!settings.contains(QStringLiteral("convertKinds"))) {
        const QVariant kind = settings.value(QStringLiteral("convertKind"));
        if (kind.isValid() && kind.toInt() >= 2) {
            settings.setValue(QStringLiteral("convertKind"), kind.toInt() + 1);
        }
        settings.setValue(QStringLiteral("convertKinds"), 1);
        // Written before the QML Settings reads the file, or it would take the old kind.
        settings.sync();
    }

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    // WAVEOS_APPEARANCE=dark (or light) draws Calculator so whatever the system's is: for
    // checking it in both looks.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSCalculator", "Main");
    return app.exec();
}
