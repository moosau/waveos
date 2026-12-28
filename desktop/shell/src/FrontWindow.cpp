#include "FrontWindow.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QtConcurrent/QtConcurrentRun>
#include <QFile>
#include <QProcess>

#include <KService>

namespace
{
// What a program says on its standard output, or nothing if it fails or takes too long.
QString ask(const QString &program, const QStringList &arguments)
{
    QProcess process;
    process.start(program, arguments);
    if (!process.waitForFinished(3000) || process.exitCode() != 0) {
        return {};
    }
    return QString::fromUtf8(process.readAllStandardOutput()).trimmed();
}

// A package's version as people write it: "4:25.08.3-0ubuntu1" is 25.08.3.
QString plainVersion(QString version)
{
    const int epoch = version.indexOf(QLatin1Char(':'));
    if (epoch >= 0) {
        version = version.mid(epoch + 1);
    }
    const int revision = version.lastIndexOf(QLatin1Char('-'));
    if (revision > 0) {
        version = version.left(revision);
    }
    const int plus = version.indexOf(QLatin1Char('+'));
    if (plus > 0) {
        version = version.left(plus);
    }
    return version;
}

const QString busPath = QStringLiteral("/FrontWindow");
const QString script = QStringLiteral("waveos-front-window");
}

FrontWindow::FrontWindow(QObject *parent)
    : QObject(parent)
{
    QDBusConnection::sessionBus().registerObject(busPath, this, QDBusConnection::ExportScriptableSlots);
    askAgain();
}

// The script tells the window in front when it starts; a shell that started after it has
// missed that, so the script is started again to say it once more.
void FrontWindow::askAgain()
{
    const QString kwin = QStringLiteral("org.kde.KWin");
    QDBusMessage unload = QDBusMessage::createMethodCall(kwin, QStringLiteral("/Scripting"), QStringLiteral("org.kde.kwin.Scripting"),
                                                         QStringLiteral("unloadScript"));
    unload << script;
    QDBusConnection::sessionBus().asyncCall(unload, 2000);
    QDBusMessage start = QDBusMessage::createMethodCall(kwin, QStringLiteral("/Scripting"), QStringLiteral("org.kde.kwin.Scripting"),
                                                        QStringLiteral("start"));
    QDBusConnection::sessionBus().asyncCall(start);
}

bool FrontWindow::known() const
{
    return m_known;
}

bool FrontWindow::desktop() const
{
    return m_desktop;
}

QString FrontWindow::desktopFile() const
{
    return m_desktopFile;
}

QString FrontWindow::appClass() const
{
    return m_appClass;
}

void FrontWindow::report(const QString &desktopFile, const QString &appClass, bool desktop)
{
    if (m_known && desktop == m_desktop && desktopFile == m_desktopFile && appClass == m_appClass) {
        return;
    }
    m_known = true;
    m_desktop = desktop;
    m_desktopFile = desktopFile;
    m_appClass = appClass;
    Q_EMIT changed();
}

static QVariantMap aboutEntry(const QString &entry)
{
    QString id = entry;
    if (id.endsWith(QLatin1String(".desktop"))) {
        id.chop(8);
    }
    KService::Ptr service = KService::serviceByDesktopName(id);
    if (!service) {
        service = KService::serviceByStorageId(entry);
    }
    QVariantMap about;
    if (!service) {
        return about;
    }
    about.insert(QStringLiteral("name"), service->name());
    about.insert(QStringLiteral("icon"), service->icon());
    about.insert(QStringLiteral("comment"), service->comment());

    QString version;
    const QString file = service->entryPath();
    const QString owner = ask(QStringLiteral("dpkg-query"), {QStringLiteral("-S"), file});
    if (!owner.isEmpty()) {
        // "konsole: /usr/share/applications/org.kde.konsole.desktop"; a package for one
        // architecture is named with it ("konsole:amd64").
        const QString package = owner.section(QLatin1String(": "), 0, 0).section(QLatin1Char(','), 0, 0).trimmed();
        version = plainVersion(ask(QStringLiteral("dpkg-query"), {QStringLiteral("-W"), QStringLiteral("-f=${Version}"), package}));
    }
    if (version.isEmpty()) {
        QFile system(QStringLiteral("/usr/share/waveos/VERSION"));
        if (system.open(QIODevice::ReadOnly)) {
            version = QString::fromUtf8(system.readAll()).trimmed();
        }
    }
    about.insert(QStringLiteral("version"), version);
    return about;
}

void FrontWindow::requestAbout(const QString &entry)
{
    const auto request = ++m_aboutRequest;
    QtConcurrent::run(aboutEntry, entry).then(this, [this, request](QVariantMap details) {
        if (request == m_aboutRequest) Q_EMIT aboutReady(details);
    });
}
