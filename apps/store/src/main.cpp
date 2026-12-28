#include "Accounts.h"
#include "Store.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDir>
#include <QIcon>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlNetworkAccessManagerFactory>
#include <QQuickStyle>
#include <QSettings>
#include <QStandardPaths>
#include <QTimer>

// WaveOS's Store, in place of KDE's Discover: its window (qml/), with
// Ubuntu's catalogue and the Snap Store in it (Store).
namespace
{
// Where the Store that is open can be reached by one started after it.
const QString busName = QStringLiteral("org.waveos.Store");
const QString busPath = QStringLiteral("/Store");

// The pictures the pages load from the internet (screenshots, snaps' icons) are kept on
// disk, so that a page seen once comes back at once, as the Store's do.
class CachingNetwork : public QQmlNetworkAccessManagerFactory
{
public:
    QNetworkAccessManager *create(QObject *parent) override
    {
        auto *manager = new QNetworkAccessManager(parent);
        auto *cache = new QNetworkDiskCache(manager);
        cache->setCacheDirectory(QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/pictures"));
        cache->setMaximumCacheSize(256 * 1024 * 1024);
        manager->setCache(cache);
        return manager;
    }
};

// What a second start hands to the first: an app to show, by its link.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Store")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Open(const QString &link)
    {
        Q_EMIT openRequested(link);
    }

Q_SIGNALS:
    void openRequested(const QString &link);
};
}

int main(int argc, char *argv[])
{
    // Asked by the shell only to count the updates (below), it shows nothing: no window,
    // so it needs no display.
    bool counting = false;
    for (int i = 1; i < argc; ++i) {
        counting = counting || qstrcmp(argv[i], "--count-updates") == 0;
    }
    if (counting) {
        qputenv("QT_QPA_PLATFORM", "offscreen");
    }
    // KIO starts the apps it is asked to open; it wants a QApplication.
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-store.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-store"));
    app.setApplicationDisplayName(QStringLiteral("Store"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is: the window's app id, by which the Dock finds its icon.
    app.setDesktopFileName(QStringLiteral("org.waveos.Store"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // The icon theme, for the system's own icons the pages show; as Settings sets it, so a
    // start outside the session's environment still finds it.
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
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Store")));

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Finds, installs and updates apps."));
    arguments.addHelpOption();
    arguments.addVersionOption();
    const QCommandLineOption countOption(QStringLiteral("count-updates"),
                                         QStringLiteral("Count the updates the Updates page would list, for the menu bar, and quit."));
    arguments.addOption(countOption);
    arguments.addPositionalArgument(QStringLiteral("link"), QStringLiteral("An app to show: appstream://<id> or snap://<name>."), QStringLiteral("[link]"));
    arguments.process(app);
    const QString link = arguments.positionalArguments().value(0);

    // The shell's system menu shows how many updates there are on Store… ("3 updates").
    // The Store leaves the number in a file whenever it looks for updates; when it has
    // not been opened for a day, the shell runs it this way to look (Store's quiet mode),
    // and it quits once the number is written, or after a few minutes whatever happens.
    if (arguments.isSet(countOption)) {
        Store store(nullptr, true);
        QObject::connect(&store, &Store::updateCountNoted, &app, [] {
            QCoreApplication::quit();
        });
        QTimer::singleShot(5 * 60 * 1000, &app, [] {
            QCoreApplication::exit(1);
        });
        return app.exec();
    }

    // There is one Store: started again, it hands the link to the one open, which
    // comes forward.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        QDBusMessage request = QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Open"));
        request.setArguments({link});
        bus.call(request, QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    CachingNetwork network;
    Store store;
    Accounts accounts;
    QQmlApplicationEngine engine;
    engine.setNetworkAccessManagerFactory(&network);
    engine.rootContext()->setContextProperty(QStringLiteral("store"), &store);
    engine.rootContext()->setContextProperty(QStringLiteral("accounts"), &accounts);
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    engine.rootContext()->setContextProperty(QStringLiteral("startLink"), link);
    // WAVEOS_APPEARANCE=dark (or light) draws the Store so whatever the system's is:
    // for checking both appearances. WAVEOS_STORE_PAGE opens at a page (discover,
    // updates, categories...), for screenshots.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.rootContext()->setContextProperty(QStringLiteral("startPage"), qEnvironmentVariable("WAVEOS_STORE_PAGE"));
    // WAVEOS_STORE_SCROLL scrolls the first page that far down once it has come, for
    // screenshots of what is further down.
    engine.rootContext()->setContextProperty(QStringLiteral("startScroll"), qEnvironmentVariableIntValue("WAVEOS_STORE_SCROLL"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSStore", "Main");
    return app.exec();
}

#include "main.moc"
