#include "IconProvider.h"
#include "TextEdit.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QFont>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

// WaveOS's TextEdit, in place of KDE's Kate: a window for each document (qml/), its text a
// QTextDocument read from and written to RTF, HTML, Markdown and plain text
// (DocumentHandler, Rtf).
int main(int argc, char *argv[])
{
    // A QApplication: the open and save dialogs and the colour picker are the desktop's,
    // made of widgets.
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-textedit.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-textedit"));
    app.setApplicationDisplayName(QStringLiteral("TextEdit"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    // The launcher entry it is, org.waveos.TextEdit.desktop: the windows' app id, by which
    // the Dock finds its icon and its windows.
    app.setDesktopFileName(QStringLiteral("org.waveos.TextEdit"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.TextEdit")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    // The three families documents usually ask for, answered with fonts of the same widths
    // and line heights: Liberation's (Times 12 sets 14-point lines; the font
    // configuration's own choice, Nimbus Roman, sets 16).
    QFont::insertSubstitution(QStringLiteral("Times"), QStringLiteral("Liberation Serif"));
    QFont::insertSubstitution(QStringLiteral("Times Roman"), QStringLiteral("Liberation Serif"));
    QFont::insertSubstitution(QStringLiteral("Helvetica"), QStringLiteral("Liberation Sans"));
    QFont::insertSubstitution(QStringLiteral("Courier"), QStringLiteral("Liberation Mono"));
    // It quits when its last document window is closed (TextEdit::quitWhenDone), not
    // when a menu's or dialog's window is.
    app.setQuitOnLastWindowClosed(false);

    QCommandLineParser arguments;
    arguments.setApplicationDescription(QStringLiteral("Writes and edits rich and plain text documents."));
    arguments.addHelpOption();
    arguments.addVersionOption();
    arguments.addPositionalArgument(QStringLiteral("files"), QStringLiteral("Documents to open."), QStringLiteral("[file...]"));
    arguments.process(app);

    QStringList urls;
    for (const QString &argument : arguments.positionalArguments()) {
        urls.append(TextEdit::urlFromArgument(argument));
    }

    // There is one TextEdit: started again, it asks the one that runs for the windows.
    if (TextEdit::handOver(urls)) {
        return 0;
    }

    QQmlApplicationEngine engine;
    TextEdit textEdit(&engine);
    textEdit.claim();
    engine.addImageProvider(QStringLiteral("icon"), new IconProvider);
    engine.rootContext()->setContextProperty(QStringLiteral("textEdit"), &textEdit);
    // WAVEOS_APPEARANCE=dark (or light) draws TextEdit so whatever the system's is: for
    // checking both appearances.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));

    if (urls.isEmpty()) {
        textEdit.openDocument();
    } else {
        for (const QString &url : std::as_const(urls)) {
            textEdit.openDocument(url);
        }
    }
    if (textEdit.windowCount() == 0) {
        return 1;
    }
    return app.exec();
}
