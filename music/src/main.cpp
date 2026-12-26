#include "Library.h"
#include "Mpris.h"
#include "Player.h"
#include "ThemeIcons.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSettings>
#include <QUrl>

// WaveOS's Music: for the songs in ~/Music and the folders added in its
// Settings (qml/), with its library (Library), what plays (Player) and MPRIS (Mpris), in
// place of KDE's Elisa.
namespace
{
const QString busName = QStringLiteral("org.waveos.Music");
const QString busPath = QStringLiteral("/Music");

// What a second start asks of the first: to come forward, and to play the files it was given.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Music")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Activate()
    {
        Q_EMIT activateRequested();
    }
    Q_SCRIPTABLE void Open(const QStringList &paths)
    {
        Q_EMIT openRequested(paths);
        Q_EMIT activateRequested();
    }

Q_SIGNALS:
    void activateRequested();
    void openRequested(const QStringList &paths);
};
}

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    // Settings in ~/.config/waveos/waveos-music.conf, the library in
    // ~/.local/share/waveos/waveos-music, artwork in ~/.cache/waveos/waveos-music.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-music"));
    app.setApplicationDisplayName(QStringLiteral("Music"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    app.setDesktopFileName(QStringLiteral("org.waveos.Music"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        QIcon::setThemeName(theme.isEmpty() ? QStringLiteral("WaveOS") : theme);
        QIcon::setFallbackThemeName(QStringLiteral("breeze"));
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Music")));

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Plays and organises your music."));
    arguments.addHelpOption();
    arguments.addVersionOption();
    arguments.addPositionalArgument(QStringLiteral("files"), QStringLiteral("Songs to play."), QStringLiteral("[file...]"));
    arguments.process(app);
    QStringList files;
    for (const QString &argument : arguments.positionalArguments()) {
        const QUrl url = QUrl::fromUserInput(argument, QDir::currentPath(), QUrl::AssumeLocalFile);
        if (url.isLocalFile()) {
            files.append(url.toLocalFile());
        }
    }

    // There is one Music: started again, it brings the one open forward.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        QDBusMessage call = QDBusMessage::createMethodCall(busName, busPath, busName, files.isEmpty() ? QStringLiteral("Activate") : QStringLiteral("Open"));
        if (!files.isEmpty()) {
            call.setArguments({files});
        }
        bus.call(call, QDBus::Block, 3000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    Library library;
    Player player(&library);
    Mpris mpris(&player);

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    engine.rootContext()->setContextProperty(QStringLiteral("library"), &library);
    engine.rootContext()->setContextProperty(QStringLiteral("player"), &player);
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    // WAVEOS_APPEARANCE=dark (or light) draws Music so whatever the system's is, and
    // WAVEOS_MUSIC_PAGE opens it at a page (albums, songs, artists...): for checking.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.rootContext()->setContextProperty(QStringLiteral("startPage"), qEnvironmentVariable("WAVEOS_MUSIC_PAGE"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSMusic", "Main");
    if (!engine.rootObjects().isEmpty()) {
        mpris.setWindow(engine.rootObjects().first());
    }
    QObject::connect(&door, &Door::openRequested, &player, [&player](const QStringList &paths) {
        player.playSongs(paths, 0, false);
    });
    if (!files.isEmpty()) {
        player.playSongs(files, 0, false);
    }
    return app.exec();
}

#include "main.moc"
