#include "Files.h"

#include "FileOps.h"

#include <KWindowSystem>

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDeadlineTimer>
#include <QDir>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQuickWindow>
#include <QSettings>
#include <QThread>
#include <QCoreApplication>
#include <QTimer>
#include <QUrl>

namespace
{
const QString busName = QStringLiteral("org.waveos.Files");
const QString busPath = QStringLiteral("/Files");
// How many folders' views are remembered; the oldest are forgotten.
const int rememberedFolders = 400;

QString folderKey(const QString &url)
{
    return QString::fromLatin1(QUrl::toPercentEncoding(QUrl(url).adjusted(QUrl::StripTrailingSlash).toString()));
}
}

Files::Files(QQmlApplicationEngine *engine, QObject *parent)
    : QObject(parent)
    , m_engine(engine)
{
}

bool Files::claim(bool replace)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    // Another Files may take the name over, as a new start does when this one stops answering.
    const auto registered = bus.interface()->registerService(busName,
                                                             replace ? QDBusConnectionInterface::ReplaceExistingService
                                                                     : QDBusConnectionInterface::DontQueueService,
                                                             QDBusConnectionInterface::AllowReplacement);
    if (registered.value() != QDBusConnectionInterface::ServiceRegistered) {
        return false;
    }
    bus.registerObject(busPath, this, QDBusConnection::ExportScriptableSlots);
    // The system's file manager, for "Show in Folder" elsewhere; another file manager may
    // hold it already, in which case that one answers.
    auto *fileManager = new FileManager1(this);
    bus.registerObject(QStringLiteral("/org/freedesktop/FileManager1"), fileManager, QDBusConnection::ExportScriptableSlots);
    bus.interface()->registerService(QStringLiteral("org.freedesktop.FileManager1"), QDBusConnectionInterface::ReplaceExistingService,
                                     QDBusConnectionInterface::AllowReplacement);
    return true;
}

namespace
{
// What came of asking the Files that has the name: it answered; it is gone or going
// (it quit, or was killed, while being asked, or said it is quitting); or it said nothing
// in all the time given (stopped, or stuck).
enum class Answer { Answered, Gone, Silent };

Answer ask(const QDBusMessage &request, int timeout)
{
    QElapsedTimer elapsed;
    elapsed.start();
    const QDBusMessage reply = QDBusConnection::sessionBus().call(request, QDBus::Block, timeout);
    if (reply.type() == QDBusMessage::ReplyMessage) {
        return Answer::Answered;
    }
    // A Files that goes before answering gets the same error as one that never answers,
    // but at once.
    return elapsed.elapsed() >= timeout - 100 ? Answer::Silent : Answer::Gone;
}
}

bool Files::claimOrHandOver(const QStringList &urls, bool newWindow, const QStringList &select, bool service)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        // No session bus: a Files of its own.
        return true;
    }
    // Whoever takes the name first is the Files; any other start asks it. A Files that
    // has the name and is starting answers once it has its first window, so it is given a
    // few seconds. One that is going gives the name up as it goes, and is asked again
    // until it has; past the deadline this start keeps its windows to itself, off the bus.
    QDeadlineTimer deadline(10000);
    for (;;) {
        if (claim(false)) {
            return true;
        }
        // As a service there is nothing to hand over: only whether the Files that has
        // the name is alive, which its answering the bus's standard question shows.
        QDBusMessage request = service
            ? QDBusMessage::createMethodCall(busName, busPath, QStringLiteral("org.freedesktop.DBus.Introspectable"), QStringLiteral("Introspect"))
            : QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Open"));
        if (!service) {
            request.setArguments({urls, newWindow, select, qEnvironmentVariable("XDG_ACTIVATION_TOKEN")});
        }
        switch (ask(request, 5000)) {
        case Answer::Answered:
            return false;
        case Answer::Silent:
            if (claim(true)) {
                return true;
            }
            break;
        case Answer::Gone:
            break;
        }
        if (deadline.hasExpired()) {
            return !service;
        }
        QThread::msleep(50);
    }
}

QString Files::urlFromArgument(const QString &argument)
{
    if (argument.isEmpty()) {
        return {};
    }
    // trash:/, recents:/, smb://host/share are URLs; anything else is a path.
    const QUrl asUrl(argument);
    if (asUrl.isValid() && !asUrl.scheme().isEmpty() && asUrl.scheme().size() > 1) {
        return asUrl.toString();
    }
    QString path = argument;
    if (path == QLatin1String("~") || path.startsWith(QLatin1String("~/"))) {
        path.replace(0, 1, QDir::homePath());
    }
    return QUrl::fromLocalFile(QFileInfo(path).absoluteFilePath()).toString();
}

QString Files::defaultUrl() const
{
    QSettings settings;
    return settings.value(QStringLiteral("General/newWindowTarget"), QUrl::fromLocalFile(QDir::homePath()).toString()).toString();
}

int Files::windowCount() const
{
    int count = 0;
    for (const auto &window : m_windows) {
        count += window ? 1 : 0;
    }
    return count;
}

void Files::newWindow(const QString &url, const QStringList &select)
{
    QString target = url.isEmpty() ? defaultUrl() : url;
    QStringList selection = select;
    // A file is shown selected in its folder.
    const QUrl asked(target);
    if (asked.isLocalFile() && QFileInfo(asked.toLocalFile()).isFile()) {
        selection = {target};
        target = QUrl::fromLocalFile(QFileInfo(asked.toLocalFile()).absolutePath()).toString();
    }
    makeWindow({
        {QStringLiteral("startUrl"), target},
        {QStringLiteral("startSelection"), selection},
    });
}

void Files::newWindowWithTabs(const QVariantList &tabs, int current)
{
    if (tabs.isEmpty()) {
        return;
    }
    current = qBound(0, current, int(tabs.size()) - 1);
    QQuickWindow *window = makeWindow({
        {QStringLiteral("startUrl"), tabs.at(current).toMap().value(QStringLiteral("url"))},
        {QStringLiteral("startTabs"), tabs},
        {QStringLiteral("startTabIndex"), current},
    });
    if (window) {
        QPointer<QQuickWindow> shown = window;
        QTimer::singleShot(0, this, [this, shown] {
            activate(shown, QString());
        });
    }
}

QVariantList Files::windows() const
{
    QVariantList list;
    for (const auto &window : m_windows) {
        if (window) {
            list.append(QVariant::fromValue<QObject *>(window.data()));
        }
    }
    return list;
}

QQuickWindow *Files::makeWindow(const QVariantMap &properties)
{
    QQmlComponent component(m_engine, QStringLiteral("WaveOSFiles"), QStringLiteral("FilesWindow"));
    QObject *made = component.createWithInitialProperties(properties);
    auto *window = qobject_cast<QQuickWindow *>(made);
    if (!window) {
        qWarning() << component.errors();
        delete made;
        return nullptr;
    }
    m_windows.append(window);
    connect(window, &QQuickWindow::closing, window, &QObject::deleteLater);
    connect(window, &QObject::destroyed, this, &Files::quitWhenDone, Qt::QueuedConnection);
    return window;
}

void Files::quitWhenDone()
{
    if (windowCount() > 0) {
        return;
    }
    // The last window is closed: Files goes, once what it is copying is copied.
    if (FileOps::runningJobs() > 0) {
        QTimer::singleShot(500, this, &Files::quitWhenDone);
        return;
    }
    // From here on Files takes no requests, and gives its names up at once rather than as
    // the process ends: a start of Files now takes over, rather than asking this one for a
    // window that would go with it.
    m_quitting = true;
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected()) {
        bus.unregisterService(busName);
        bus.unregisterService(QStringLiteral("org.freedesktop.FileManager1"));
    }
    QCoreApplication::quit();
}

void Files::activate(QQuickWindow *window, const QString &token)
{
    if (!window) {
        return;
    }
    if (!token.isEmpty()) {
        KWindowSystem::setCurrentXdgActivationToken(token);
    }
    window->show();
    window->raise();
    KWindowSystem::activateWindow(window);
}

void Files::Open(const QStringList &urls, bool newWindowWanted, const QStringList &select, const QString &activationToken)
{
    Q_UNUSED(newWindowWanted)
    if (m_quitting) {
        // The start that asked opens the window itself.
        if (calledFromDBus()) {
            sendErrorReply(QDBusError::Failed, QStringLiteral("Files is quitting"));
        }
        return;
    }
    if (!activationToken.isEmpty()) {
        KWindowSystem::setCurrentXdgActivationToken(activationToken);
    }
    const int before = m_windows.size();
    if (urls.isEmpty()) {
        newWindow(QString(), select);
    } else {
        for (const QString &url : urls) {
            newWindow(url, select);
        }
    }
    for (int i = before; i < m_windows.size(); ++i) {
        QPointer<QQuickWindow> window = m_windows.at(i);
        QTimer::singleShot(0, this, [this, window, activationToken] {
            activate(window, activationToken);
        });
    }
}

int Files::viewModeFor(const QString &url) const
{
    QSettings settings;
    return settings.value(QStringLiteral("Folders/") + folderKey(url), -1).toInt();
}

void Files::setViewModeFor(const QString &url, int mode)
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("Folders"));
    const QString key = folderKey(url);
    settings.remove(key);
    settings.setValue(key, mode);
    const QStringList keys = settings.childKeys();
    if (keys.size() > rememberedFolders) {
        // QSettings keeps keys sorted, not in the order written: drop some at random
        // rather than letting the file grow for ever.
        for (int i = 0; i < keys.size() - rememberedFolders; ++i) {
            if (keys.at(i) != key) {
                settings.remove(keys.at(i));
            }
        }
    }
}

FileManager1::FileManager1(Files *files)
    : QObject(files)
    , m_files(files)
{
}

bool FileManager1::refused()
{
    if (!m_files->isQuitting()) {
        return false;
    }
    if (calledFromDBus()) {
        sendErrorReply(QDBusError::Failed, QStringLiteral("Files is quitting"));
    }
    return true;
}

void FileManager1::ShowFolders(const QStringList &uris, const QString &startupId)
{
    if (refused()) {
        return;
    }
    m_files->Open(uris, true, {}, startupId);
}

void FileManager1::ShowItems(const QStringList &uris, const QString &startupId)
{
    if (refused()) {
        return;
    }
    // Each item's folder, with the items in it selected: one window a folder.
    QMap<QString, QStringList> byFolder;
    for (const QString &uri : uris) {
        const QUrl url(uri);
        const QString folder = url.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash).toString();
        byFolder[folder].append(url.toString());
    }
    for (auto it = byFolder.constBegin(); it != byFolder.constEnd(); ++it) {
        m_files->Open({it.key()}, true, it.value(), startupId);
    }
}

void FileManager1::ShowItemProperties(const QStringList &uris, const QString &startupId)
{
    ShowItems(uris, startupId);
}
