#include "Access.h"
#include "Appearance.h"
#include "Network.h"
#include "ThemeIcons.h"
#include "TimeZones.h"
#include "Wallpapers.h"

#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>

#include <pwd.h>
#include <unistd.h>

namespace
{
// Left behind when Setup has been gone through, so that it is shown to an account once.
const QString doneFolder = QStringLiteral("waveos");
const QString doneMark = QStringLiteral("setup-done");

QString markPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QLatin1Char('/') + doneFolder + QLatin1Char('/') + doneMark;
}
}

// What the interface asks of the program: who it is greeting, and to be done.
class Setup : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString firstName READ firstName CONSTANT)

public:
    using QObject::QObject;

    // The first word of the account's full name, or its login name if it has none.
    QString firstName() const
    {
        const passwd *account = getpwuid(getuid());
        if (!account) {
            return {};
        }
        const QString full = QString::fromUtf8(account->pw_gecos).section(QLatin1Char(','), 0, 0).trimmed();
        return full.isEmpty() ? QString::fromUtf8(account->pw_name) : full.section(QLatin1Char(' '), 0, 0);
    }

    Q_INVOKABLE void finish()
    {
        QDir().mkpath(QFileInfo(markPath()).absolutePath());
        QFile mark(markPath());
        mark.open(QIODevice::WriteOnly);
        QCoreApplication::quit();
    }
};

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("waveos-setup"));
    app.setApplicationDisplayName(QStringLiteral("Setup"));
    app.setDesktopFileName(QStringLiteral("waveos-setup"));

    // Shown once: started with every session, it has nothing to do after the first.
    // "--again" shows it regardless, to look at it, and "--step N" opens it at its Nth
    // step (0 is the greeting).
    const QStringList arguments = app.arguments();
    if (QFile::exists(markPath()) && !arguments.contains(QStringLiteral("--again"))) {
        return 0;
    }
    const qsizetype stepAt = arguments.indexOf(QStringLiteral("--step"));
    const int firstStep = stepAt >= 0 ? arguments.value(stepAt + 1).toInt() : 0;
    // Every control here is the design system's (WaveOS.Design), drawn from its own tokens;
    // none is borrowed from a desktop's style.
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    Setup setup;
    Appearance appearance;
    Wallpapers wallpapers;
    Access access;
    Network network;
    TimeZones timeZones;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("setup"), &setup);
    engine.rootContext()->setContextProperty(QStringLiteral("appearance"), &appearance);
    engine.rootContext()->setContextProperty(QStringLiteral("wallpapers"), &wallpapers);
    engine.rootContext()->setContextProperty(QStringLiteral("access"), &access);
    engine.rootContext()->setContextProperty(QStringLiteral("network"), &network);
    engine.rootContext()->setContextProperty(QStringLiteral("timeZones"), &timeZones);
    engine.rootContext()->setContextProperty(QStringLiteral("firstStep"), firstStep);
    engine.addImageProvider(QStringLiteral("icon"), new ThemeIcons);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] {
        QCoreApplication::exit(1);
    }, Qt::QueuedConnection);
    engine.loadFromModule("WaveOSSetup", "Setup");
    return app.exec();
}

#include "main.moc"
