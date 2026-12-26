#include <QApplication>
#include <QCommandLineParser>
#include <QFileInfo>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QQuickStyle>
#include <QUrl>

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

// WaveOS's Font Book: every font on the computer, by family, with their
// previews, information and collections; started with font files, a window for each to
// see it and install it. The windows and all they do are in qml/, the fonts in
// src/FontLibrary (fontconfig and FreeType).
int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-fontbook.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-fontbook"));
    app.setApplicationDisplayName(QStringLiteral("Font Book"));
    app.setApplicationVersion(QStringLiteral("1.0"));
    app.setDesktopFileName(QStringLiteral("org.waveos.FontBook"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.FontBook")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Shows the fonts on this computer, and installs font files."));
    arguments.addHelpOption();
    arguments.addVersionOption();
    arguments.addPositionalArgument(QStringLiteral("files"), QStringLiteral("Font files to preview and install."), QStringLiteral("[file...]"));
    arguments.process(app);

    QStringList files;
    for (const QString &argument : arguments.positionalArguments()) {
        const QUrl url = QUrl::fromUserInput(argument, QFileInfo(argument).absolutePath(), QUrl::AssumeLocalFile);
        files.append(url.isLocalFile() ? url.toLocalFile() : argument);
    }

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    engine.rootContext()->setContextProperty(QStringLiteral("openFiles"), files);
    // WAVEOS_APPEARANCE=dark (or light) draws Font Book so whatever the system's is.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSFontBook", "Main");
    return app.exec();
}
