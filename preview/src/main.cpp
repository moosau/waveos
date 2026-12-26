#include "PictureEditor.h"
#include "Preview.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QFileDialog>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

// WaveOS's Preview, in place of KDE's Okular and Gwenview: a window for each PDF or picture
// (qml/). PDFs are drawn by Qt PDF, pictures by Qt's image readers.
namespace
{
// What there is to open when Preview is started with nothing: the desktop's open dialog,
// as Preview shows its own.
QStringList chooseFiles(const QUrl &folder)
{
    const QList<QUrl> chosen = QFileDialog::getOpenFileUrls(
        nullptr, QStringLiteral("Open"), folder,
        QStringLiteral("Documents and Pictures (*.pdf *.png *.jpg *.jpeg *.gif *.webp *.bmp *.tif *.tiff *.heic *.heif *.avif *.svg *.ico);;All Files (*)"));
    QStringList urls;
    for (const QUrl &url : chosen) {
        urls.append(url.toString());
    }
    return urls;
}
}

int main(int argc, char *argv[])
{
    // A QApplication: the open and print dialogs are the desktop's, made of widgets.
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-preview.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-preview"));
    app.setApplicationDisplayName(QStringLiteral("Preview"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is, org.waveos.Preview.desktop: the windows' app id, by which
    // the Dock finds its icon and its windows.
    app.setDesktopFileName(QStringLiteral("org.waveos.Preview"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Preview")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    // It quits when its last document window is closed, not when a menu's is.
    app.setQuitOnLastWindowClosed(false);

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Shows PDFs and pictures."));
    arguments.addHelpOption();
    arguments.addVersionOption();
    arguments.addPositionalArgument(QStringLiteral("files"), QStringLiteral("Files to open."), QStringLiteral("[file...]"));
    arguments.process(app);

    QStringList urls;
    for (const QString &argument : arguments.positionalArguments()) {
        urls.append(Preview::urlFromArgument(argument));
    }

    // There is one Preview: started again, it asks the one that runs for the windows.
    if (Preview::handOver(urls)) {
        return 0;
    }

    QQmlApplicationEngine engine;
    // Pictures being edited (Adjust Color, Instant Alpha...), as the windows show them.
    engine.addImageProvider(QStringLiteral("previewpicture"), new PictureProvider);
    Preview preview(&engine);
    preview.claim();
    engine.rootContext()->setContextProperty(QStringLiteral("preview"), &preview);
    // WAVEOS_APPEARANCE=dark (or light) draws Preview so whatever the system's is: for
    // checking both appearances.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));

    QObject::connect(&preview, &Preview::openRequested, &preview, [&preview] {
        for (const QString &url : chooseFiles(preview.picturesFolder())) {
            preview.openDocument(url);
        }
    });

    if (urls.isEmpty()) {
        urls = chooseFiles(preview.picturesFolder());
    }
    for (const QString &url : std::as_const(urls)) {
        preview.openDocument(url);
    }
    if (preview.windowCount() == 0) {
        return 0;
    }
    return app.exec();
}
