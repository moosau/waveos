#include "ThemeIcons.h"

#include <QApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QSettings>
#include <QUrl>

// WaveOS's Contacts (qml/), its cards those of the address books
// Evolution Data Server keeps (shared/pim): on this computer, or a CardDAV account's, kept
// in step with its server.
//   waveos-contacts [file.vcf | contact:<uid> | --new]
// opens a vCard file to add its cards, shows a contact, or makes a new card (as Search
// asks).
namespace
{
const QString busName = QStringLiteral("org.waveos.Contacts");
const QString busPath = QStringLiteral("/Contacts");

// What a second start, or Search's Actions, hands to the first: a card to show, a file
// to add, or a new card.
class Door : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Contacts")

public:
    using QObject::QObject;

public Q_SLOTS:
    Q_SCRIPTABLE void Open(const QString &what)
    {
        Q_EMIT openRequested(what);
    }
    Q_SCRIPTABLE void NewContact()
    {
        Q_EMIT newContactRequested();
    }

Q_SIGNALS:
    void openRequested(const QString &what);
    void newContactRequested();
};
}

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    // Where its settings are kept: ~/.config/waveos/waveos-contacts.conf.
    app.setOrganizationName(QStringLiteral("waveos"));
    app.setApplicationName(QStringLiteral("waveos-contacts"));
    app.setApplicationDisplayName(QStringLiteral("Contacts"));
    app.setApplicationVersion(QStringLiteral("0.1"));
    app.setDesktopFileName(QStringLiteral("org.waveos.Contacts"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    {
        QSettings defaults(QDir::homePath() + QStringLiteral("/.config/kdedefaults/kdeglobals"), QSettings::IniFormat);
        const QString theme = defaults.value(QStringLiteral("Icons/Theme")).toString();
        QIcon::setThemeName(theme.isEmpty() ? QStringLiteral("WaveOS") : theme);
    }
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("org.waveos.Contacts")));

    // --new asks for a new card; anything else is a vCard file or a contact to show.
    QStringList args = app.arguments();
    const bool startNew = args.removeAll(QStringLiteral("--new")) > 0;
    QString what = args.value(1);
    if (!what.isEmpty() && !what.startsWith(QLatin1String("contact:"))) {
        const QUrl url = QUrl::fromUserInput(what, QDir::currentPath());
        what = url.isLocalFile() ? url.toLocalFile() : QString();
    }

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected() && !bus.registerService(busName)) {
        QDBusMessage request = QDBusMessage::createMethodCall(busName, busPath, busName,
                                                              startNew ? QStringLiteral("NewContact") : QStringLiteral("Open"));
        if (!startNew)
            request.setArguments({what});
        bus.call(request, QDBus::Block, 5000);
        return 0;
    }
    Door door;
    bus.registerObject(busPath, &door, QDBusConnection::ExportScriptableSlots);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("door"), &door);
    engine.rootContext()->setContextProperty(QStringLiteral("startWhat"), what);
    engine.rootContext()->setContextProperty(QStringLiteral("startNew"), startNew);
    // WAVEOS_APPEARANCE=dark (or light) draws it so whatever the system's is.
    engine.rootContext()->setContextProperty(QStringLiteral("forcedAppearance"), qEnvironmentVariable("WAVEOS_APPEARANCE"));
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSContacts", "Main");
    return app.exec();
}

#include "main.moc"
