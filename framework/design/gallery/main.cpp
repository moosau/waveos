// The gallery of WaveOS.Design: every control in every state, size and appearance, side by
// side, light on the left and dark on the right, to be set beside the kit's pictures.
//
//   waveos-design-gallery [--page buttons|toggles] [--scale 2]
//
// --scale draws it larger: 2 matches the kit's pictures, which are at 2x.

#include <QCoreApplication>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QVariantMap>

#include <cstring>

int main(int argc, char *argv[])
{
    // The scale has to be known before the application starts; read it by hand.
    QString page = QStringLiteral("buttons");
    for (int i = 1; i + 1 < argc; ++i) {
        if (std::strcmp(argv[i], "--scale") == 0) {
            qputenv("QT_SCALE_FACTOR", argv[i + 1]);
        } else if (std::strcmp(argv[i], "--page") == 0) {
            page = QString::fromLocal8Bit(argv[i + 1]);
        }
    }

    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationName(QStringLiteral("waveos-design-gallery"));

    QQmlApplicationEngine engine;
    // Run from the build tree, the module is in the qml folder beside this program;
    // installed, it is in Qt's own import path and this finds nothing.
    engine.addImportPath(QCoreApplication::applicationDirPath() + QStringLiteral("/qml"));
    engine.setInitialProperties({{QStringLiteral("page"), page}});
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSDesignGallery", "Gallery");
    return app.exec();
}
