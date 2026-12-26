#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusInterface>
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

// There is one Dictionary: started again (from the command line, or for a dict:// link) it
// hands the word to the one that runs, on the session bus as org.waveos.Dictionary.
class DictionaryService : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Dictionary")
public:
    using QObject::QObject;
public Q_SLOTS:
    Q_SCRIPTABLE void LookUp(const QString &word)
    {
        Q_EMIT requested(word);
    }
Q_SIGNALS:
    void requested(const QString &word);
};

// WaveOS's Dictionary: words from the system's word list, offline;
// definitions, the thesaurus and Wikipedia's articles from Wikimedia, online. The window and
// all it does are in qml/.
int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-dictionary"));
    app.setApplicationDisplayName(QStringLiteral("Dictionary"));
    app.setApplicationVersion(QStringLiteral("1.0"));
    app.setDesktopFileName(QStringLiteral("org.waveos.Dictionary"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Dictionary")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Looks words up."));
    arguments.addHelpOption();
    arguments.addVersionOption();
    arguments.addPositionalArgument(QStringLiteral("word"), QStringLiteral("A word, or a dict:// link, to look up."), QStringLiteral("[word]"));
    arguments.process(app);
    const QString word = arguments.positionalArguments().join(QLatin1Char(' '));

    DictionaryService service;
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerService(QStringLiteral("org.waveos.Dictionary"))) {
        QDBusInterface running(QStringLiteral("org.waveos.Dictionary"), QStringLiteral("/"), QStringLiteral("org.waveos.Dictionary"), bus);
        running.call(QStringLiteral("LookUp"), word);
        return 0;
    }
    bus.registerObject(QStringLiteral("/"), &service, QDBusConnection::ExportScriptableSlots);

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    engine.rootContext()->setContextProperty(QStringLiteral("requestedWord"), word);
    engine.rootContext()->setContextProperty(QStringLiteral("dictionaryService"), &service);
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSDictionary", "Main");
    return app.exec();
}

#include "main.moc"
