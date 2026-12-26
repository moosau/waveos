#include "Files.h"
#include "Icons.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QFile>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QTimer>

// WaveOS's Files, in place of GNOME's Files: its windows and all they show are in qml/, the
// folders and what is done to files in FolderModel, FileOps and Places, through KIO.
int main(int argc, char *argv[])
{
    // The apps folder (applications:/) and the app database read Plasma's menu by the
    // prefix the session sets; started from anywhere else, Files sets it itself.
    if (qEnvironmentVariableIsEmpty("XDG_MENU_PREFIX") && QFile::exists(QStringLiteral("/etc/xdg/menus/plasma-applications.menu"))) {
        qputenv("XDG_MENU_PREFIX", "plasma-");
    }
    // A QApplication: KIO's dialogs (a copy's "file exists", Open With) are widgets.
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-files.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-files"));
    app.setApplicationDisplayName(QStringLiteral("Files"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is, org.waveos.Files.desktop: the windows' app id, by which the
    // Dock finds its icon and its windows.
    app.setDesktopFileName(QStringLiteral("org.waveos.Files"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("system-file-manager")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    // Files quits when its last window is closed and nothing it started is still going
    // (Files::quitWhenDone); a menu's window closing is not the last window closing.
    app.setQuitOnLastWindowClosed(false);
    setUpIconTheme();

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Finds and organises files and folders."));
    arguments.addHelpOption();
    arguments.addVersionOption();
    const QCommandLineOption newWindow(QStringLiteral("new-window"), QStringLiteral("Open a new window, even if Files is running."));
    const QCommandLineOption select(QStringLiteral("select"), QStringLiteral("Show the files given selected in their folder."));
    const QCommandLineOption service(QStringLiteral("service"), QStringLiteral("Start without a window, for the session bus."));
    arguments.addOptions({newWindow, select, service});
    arguments.addPositionalArgument(QStringLiteral("urls"), QStringLiteral("Folders (or files) to open: paths, or URLs such as trash:/ and recents:/."), QStringLiteral("[url...]"));
    arguments.process(app);

    QStringList urls;
    for (const QString &argument : arguments.positionalArguments()) {
        urls.append(Files::urlFromArgument(argument));
    }
    QStringList selection;
    if (arguments.isSet(select)) {
        selection = urls;
        urls.clear();
        for (const QString &url : std::as_const(selection)) {
            urls.append(QUrl(url).adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash).toString());
        }
        urls.removeDuplicates();
    }

    // There is one Files: started again, it asks the one that runs for a window.
    QQmlApplicationEngine engine;
    Files files(&engine);
    if (!files.claimOrHandOver(urls, arguments.isSet(newWindow), selection, arguments.isSet(service))) {
        return 0;
    }
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIconProvider);
    engine.addImageProvider(QStringLiteral("sym"), new SymbolProvider);
    engine.addImageProvider(QStringLiteral("thumb"), new ThumbnailProvider);
    engine.rootContext()->setContextProperty(QStringLiteral("files"), &files);
    // WAVEOS_APPEARANCE=dark (or light) draws Files so whatever the system's is: for
    // checking both appearances.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));

    if (arguments.isSet(service)) {
        // Started by the bus for a "Show in Folder": the call that started it opens the
        // window. If none comes, there is nothing to stay for.
        QTimer::singleShot(30000, &app, [&files] {
            if (files.windowCount() == 0) {
                QCoreApplication::quit();
            }
        });
    } else if (urls.isEmpty()) {
        files.newWindow(QString(), selection);
    } else {
        for (const QString &url : std::as_const(urls)) {
            files.newWindow(url, selection);
        }
    }
    if (!arguments.isSet(service) && files.windowCount() == 0) {
        return 1;
    }
    return app.exec();
}
