#include "Search.h"

#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QVariantList>
#include <QVariantMap>

namespace
{
const QString busName = QStringLiteral("org.waveos.Shell");
const QString busPath = QStringLiteral("/Shell");
// Where Plasma's desktop hands what is typed on it (its DesktopView::handleKRunnerTextInput).
const QString launcherName = QStringLiteral("org.kde.krunner");
const QString launcherPath = QStringLiteral("/org/kde/krunner");
}

// KRunner's place on the bus, as a program with a D-Bus activated entry has it.
class LauncherAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.Application")

public:
    LauncherAdaptor(QObject *place, Search *search)
        : QDBusAbstractAdaptor(place)
        , m_search(search)
    {
    }

public Q_SLOTS:
    // KRunner started by hand finds itself running already, and asks for this.
    void Activate(const QVariantMap &)
    {
        m_search->setApps(false);
        m_search->setOpen(true);
    }
    void Open(const QStringList &, const QVariantMap &platform)
    {
        Activate(platform);
    }
    void ActivateAction(const QString &action, const QVariantList &parameter, const QVariantMap &platform)
    {
        if (action == QLatin1String("Query") && !parameter.isEmpty()) {
            m_search->type(parameter.constFirst().toString());
        } else {
            Activate(platform);
        }
    }

private:
    Search *m_search;
};

// And as KDE's programs ask one of theirs that is up already: `krunner some words` opens Search
// with the words.
class CommandAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.KDBusService")

public:
    CommandAdaptor(QObject *place, Search *search)
        : QDBusAbstractAdaptor(place)
        , m_search(search)
    {
    }

public Q_SLOTS:
    int CommandLine(const QStringList &arguments, const QString &, const QVariantMap &)
    {
        // Past the program's own name and its options.
        QStringList words = arguments.mid(1);
        words.removeIf([](const QString &word) {
            return word.startsWith(QLatin1Char('-'));
        });
        if (words.isEmpty()) {
            m_search->setApps(false);
            m_search->setOpen(true);
        } else {
            m_search->type(words.join(QLatin1Char(' ')));
        }
        return 0;
    }

private:
    Search *m_search;
};

Search::Search(QObject *parent)
    : QObject(parent)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.registerService(busName);
    bus.registerObject(busPath, this, QDBusConnection::ExportScriptableSlots);

    auto *place = new QObject(this);
    new LauncherAdaptor(place, this);
    new CommandAdaptor(place, this);
    bus.registerObject(launcherPath, place, QDBusConnection::ExportAdaptors);
    // KRunner has the name if something was typed before the shell was there: the bus starts it
    // for that. It is asked to quit, as KDE's kquitapp6 asks a program, and the name, waited for,
    // comes here. No file keeps KRunner from being started, which would outlive this shell when an
    // older WaveOS is put back: typing on the desktop would then do nothing at all.
    const QDBusReply<QDBusConnectionInterface::RegisterServiceReply> given =
        bus.interface()->registerService(launcherName, QDBusConnectionInterface::QueueService, QDBusConnectionInterface::DontAllowReplacement);
    if (given.isValid() && given.value() == QDBusConnectionInterface::ServiceQueued) {
        bus.asyncCall(QDBusMessage::createMethodCall(launcherName, QStringLiteral("/MainApplication"),
                                                     QStringLiteral("org.qtproject.Qt.QCoreApplication"), QStringLiteral("quit")));
    }
}

bool Search::open() const
{
    return m_open;
}

void Search::setOpen(bool open)
{
    if (open != m_open) {
        m_open = open;
        Q_EMIT openChanged();
    }
}

bool Search::apps() const
{
    return m_apps;
}

void Search::setApps(bool apps)
{
    if (apps != m_apps) {
        m_apps = apps;
        Q_EMIT appsChanged();
    }
}

void Search::type(const QString &text)
{
    if (text.isEmpty()) {
        return;
    }
    if (!m_open) {
        setApps(false);
        setOpen(true);
    }
    Q_EMIT typed(text);
}

void Search::toggleSearch()
{
    if (m_open) {
        setOpen(false);
        return;
    }
    setApps(false);
    setOpen(true);
}

void Search::toggleApps()
{
    if (m_open && m_apps) {
        setOpen(false);
        return;
    }
    setApps(true);
    setOpen(true);
}

#include "Search.moc"
