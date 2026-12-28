#include "Leaving.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QProcess>
#include <QtConcurrent/QtConcurrentRun>
#include <QSet>

#include <unistd.h>

namespace
{
const QString promptName = QStringLiteral("org.kde.LogoutPrompt");
const QString promptPath = QStringLiteral("/LogoutPrompt");
// Ends the session, having asked each app to close.
const QString shutdownName = QStringLiteral("org.kde.Shutdown");
const QString shutdownPath = QStringLiteral("/Shutdown");
// Where the session keeps whether its windows come back.
const QString sessionSettings = QStringLiteral("ksmserverrc");
const char modeKey[] = "loginMode";
const QString modeReopen = QStringLiteral("restorePreviousLogout");
const QString modeEmpty = QStringLiteral("emptySession");
const int toolTimeout = 1500;
// Accounts of people start here; under it are the system's own.
const uint firstPerson = 1000;
const uint lastPerson = 60000;

KConfigGroup session()
{
    return KSharedConfig::openConfig(sessionSettings)->group(QStringLiteral("General"));
}

// The other people logged in.
int othersLoggedIn()
{
    QProcess list;
    list.start(QStringLiteral("loginctl"), {QStringLiteral("list-users"), QStringLiteral("--no-legend")});
    if (!list.waitForFinished(toolTimeout)) {
        return 0;
    }
    QSet<uint> people;
    const QList<QByteArray> lines = list.readAllStandardOutput().split('\n');
    for (const QByteArray &line : lines) {
        bool known = false;
        const uint id = line.trimmed().split(' ').constFirst().toUInt(&known);
        // "closing" and "lingering" ones have no session any more.
        if (known && id >= firstPerson && id < lastPerson && id != getuid() && !line.contains("closing") && !line.contains("lingering")) {
            people.insert(id);
        }
    }
    return int(people.size());
}
}

Leaving::Leaving(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.registerObject(promptPath, this, QDBusConnection::ExportScriptableSlots);
    bus.registerService(promptName);
}

bool Leaving::reopen() const
{
    return session().readEntry(modeKey, modeReopen) == modeReopen;
}

void Leaving::setReopen(bool reopen)
{
    if (reopen == this->reopen()) {
        return;
    }
    KConfigGroup group = session();
    group.writeEntry(modeKey, reopen ? modeReopen : modeEmpty);
    group.sync();
    Q_EMIT reopenChanged();
}

void Leaving::promptLogout()
{
    ask(QStringLiteral("logout"));
}

void Leaving::promptShutDown()
{
    ask(QStringLiteral("shutdown"));
}

void Leaving::promptReboot()
{
    ask(QStringLiteral("restart"));
}

void Leaving::promptAll()
{
    ask(QStringLiteral("power"));
}

void Leaving::ask(const QString &what)
{
    // Asked again while it is up, the first question stands.
    if (!m_asking.isEmpty()) {
        return;
    }
    if (m_checking) return;
    m_checking = true;
    const auto request = ++m_request;
    QtConcurrent::run(othersLoggedIn).then(this, [this, request, what](int others) {
        if (request != m_request) return;
        m_checking = false;
        m_others = others;
        m_asking = what;
        Q_EMIT askingChanged();
    });
}

void Leaving::cancel()
{
    m_checking = false;
    ++m_request;
    if (m_asking.isEmpty()) {
        return;
    }
    m_asking.clear();
    Q_EMIT askingChanged();
}

void Leaving::logOut()
{
    leave(QStringLiteral("logout"));
}

void Leaving::restart()
{
    leave(QStringLiteral("logoutAndReboot"));
}

void Leaving::shutDown()
{
    leave(QStringLiteral("logoutAndShutdown"));
}

void Leaving::leave(const QString &method)
{
    cancel();
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(shutdownName, shutdownPath, shutdownName, method));
}
