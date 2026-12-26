// Gives the second desktop's window manager the keyboard, pointer and pen of its own
// screen as real input devices, read by libinput the way the main desktop reads its own.
// A pen keeps its pressure and tilt this way; KWin's fake-input channel, the fallback,
// has nothing to carry them in.
//
// Loaded by every KWin, it does nothing unless WAVEOS_SCREENS_RUNDIR is set, which only
// waveos-screens-session sets, for the KWin of the second desktop. That KWin's libinput is
// handed every input device of the machine and opens only the ones the second screen was
// given: each is opened and grabbed by waveos-screens-input, which has the input group and
// this does not, and the grab is what keeps the main desktop from hearing it too.
//
// $WAVEOS_SCREENS_RUNDIR/devices says which they are, one line each: a name under
// /dev/input (by-id/..., by-path/... or event7), or "group:" and a sysfs directory, for
// every device below it (a tablet's pen, pad and buttons). When it changes the devices
// are all let go and opened again, so a new choice in Settings takes effect at once.
//
// It is built against this KWin's own headers and refuses any other KWin, whose insides
// may differ; waveos-screens-session then falls back to fake input.
#include <core/inputbackend.h>
#include <core/session.h>
#include <input.h>
#include <keyboard_input.h>
#include <main.h>
#include <pointer_input.h>
#include <tablet_input.h>
#include <touch_input.h>
#include <plugin.h>

#include "libinputbackend.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QMutex>
#include <QSaveFile>
#include <QStringList>

#include <cerrno>
#include <fcntl.h>
#include <spawn.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

namespace
{
const char helper[] = "/usr/libexec/waveos-screens-input";

// Asks waveos-screens-input for the device, opened and grabbed, over a socket pair: it
// sends the descriptor back and ends. -1 if it could not.
int fetchGrabbed(const QString &node)
{
    int pair[2];
    if (socketpair(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0, pair) < 0) {
        return -1;
    }
    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    // The helper's end becomes its standard input; dup2 clears close-on-exec.
    posix_spawn_file_actions_adddup2(&actions, pair[1], STDIN_FILENO);
    const QByteArray name = node.toLatin1();
    char *argv[] = {const_cast<char *>(helper), const_cast<char *>("--give"), const_cast<char *>(name.constData()), nullptr};
    pid_t pid = 0;
    const int spawned = posix_spawn(&pid, helper, &actions, nullptr, argv, environ);
    posix_spawn_file_actions_destroy(&actions);
    close(pair[1]);
    if (spawned != 0) {
        close(pair[0]);
        return -1;
    }

    char byte = 0;
    char control[CMSG_SPACE(sizeof(int))] = {};
    iovec io{&byte, 1};
    msghdr message{};
    message.msg_iov = &io;
    message.msg_iovlen = 1;
    message.msg_control = control;
    message.msg_controllen = sizeof control;
    int fd = -1;
    ssize_t got;
    do {
        got = recvmsg(pair[0], &message, MSG_CMSG_CLOEXEC);
    } while (got < 0 && errno == EINTR);
    if (got > 0) {
        for (cmsghdr *header = CMSG_FIRSTHDR(&message); header; header = CMSG_NXTHDR(&message, header)) {
            if (header->cmsg_level == SOL_SOCKET && header->cmsg_type == SCM_RIGHTS) {
                memcpy(&fd, CMSG_DATA(header), sizeof fd);
            }
        }
    }
    close(pair[0]);
    int status = 0;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {
    }
    return fd;
}

class SecondScreenSession : public KWin::Session
{
    Q_OBJECT

public:
    explicit SecondScreenSession(const QString &listFile)
        : m_listFile(listFile)
    {
        reload();
    }

    bool isActive() const override
    {
        return m_active;
    }
    Capabilities capabilities() const override
    {
        return {};
    }
    QString seat() const override
    {
        return QStringLiteral("seat0");
    }
    uint terminal() const override
    {
        return 0;
    }

    // Called by libinput, on its own thread, for every input device there is.
    std::expected<int, Error> openRestricted(const QString &fileName) override
    {
        if (!isAssigned(fileName)) {
            return std::unexpected(Error::Other);
        }
        const int fd = fetchGrabbed(QFileInfo(fileName).fileName());
        if (fd < 0) {
            return std::unexpected(Error::Other);
        }
        return fd;
    }
    void closeRestricted(int fileDescriptor) override
    {
        // Closing it ends the grab: the main desktop hears the device again.
        close(fileDescriptor);
    }
    void switchTo(uint) override
    {
    }
    KWin::FileDescriptor delaySleep(const QString &) override
    {
        return {};
    }

    // The input devices there are now that the list names, as /dev/input/eventN.
    QStringList assignedNodes()
    {
        reload();
        QStringList nodes;
        const QDir dir(QStringLiteral("/dev/input"));
        for (const QString &name : dir.entryList({QStringLiteral("event*")}, QDir::System, QDir::Name)) {
            const QString node = dir.filePath(name);
            if (isAssigned(node)) {
                nodes << node;
            }
        }
        return nodes;
    }

    // Lets every device go and opens the assigned ones again.
    void reopen()
    {
        reload();
        m_active = false;
        Q_EMIT activeChanged(false);
        m_active = true;
        Q_EMIT activeChanged(true);
    }

private:
    void reload()
    {
        QStringList lines;
        QFile file(m_listFile);
        if (file.open(QIODevice::ReadOnly)) {
            lines = QString::fromUtf8(file.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        }
        QMutexLocker locker(&m_mutex);
        m_lines = lines;
    }

    // The names are looked up each time: a device plugged in again has a new eventN,
    // and its by-id name now leads there.
    bool isAssigned(const QString &fileName)
    {
        const QString node = QFileInfo(fileName).canonicalFilePath();
        if (!node.startsWith(QLatin1String("/dev/input/event"))) {
            return false;
        }
        // /sys/class/input/event7 links to where the device is.
        const QString where = QFileInfo(QStringLiteral("/sys/class/input/") + QFileInfo(node).fileName()).canonicalFilePath();
        QMutexLocker locker(&m_mutex);
        for (const QString &line : std::as_const(m_lines)) {
            if (line.contains(QLatin1String(".."))) {
                continue;
            }
            if (line.startsWith(QLatin1String("group:"))) {
                const QString group = QFileInfo(line.mid(6)).canonicalFilePath();
                if (!group.isEmpty() && !where.isEmpty() && where.startsWith(group + QLatin1Char('/'))) {
                    return true;
                }
            } else if (QFileInfo(QStringLiteral("/dev/input/") + line).canonicalFilePath() == node) {
                return true;
            }
        }
        return false;
    }

    const QString m_listFile;
    bool m_active = true;
    QMutex m_mutex;
    QStringList m_lines;
};

class SecondScreenInput : public KWin::Plugin
{
    Q_OBJECT

public:
    SecondScreenInput()
    {
        const QString runDir = qEnvironmentVariable("WAVEOS_SCREENS_RUNDIR");
        if (runDir.isEmpty() || !KWin::input()) {
            return;
        }
        const QString listFile = runDir + QStringLiteral("/devices");
        // Never deleted: the libinput backend keeps using it until KWin ends, and KWin
        // may end the plugins first.
        m_session = new SecondScreenSession(listFile);
        auto backend = std::make_unique<KWin::LibinputBackend>(m_session);
        connect(backend.get(), &KWin::InputBackend::deviceAdded, this, [this](KWin::InputDevice *device) {
            m_own.append(device);
            settle();
        });
        connect(backend.get(), &KWin::InputBackend::deviceRemoved, this, [this](KWin::InputDevice *device) {
            m_own.removeAll(device);
            settle();
        });
        KWin::input()->addInputBackend(std::move(backend));
        connect(KWin::input(), &KWin::InputRedirection::deviceAdded, this, &SecondScreenInput::settle);

        // The list is replaced, never written in place, so the directory is what changes.
        m_watcher.addPath(runDir);
        connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &SecondScreenInput::listChanged);
        m_seen = m_session->assignedNodes();
        settle();

        // Tells waveos-screens-session the fake-input fallback is not needed.
        QSaveFile marker(runDir + QStringLiteral("/seat"));
        if (marker.open(QIODevice::WriteOnly)) {
            marker.write("libinput\n");
            marker.commit();
        }
    }

private:
    // Devices are let go and taken again only when the list names other ones: letting
    // go of a key that is held leaves it held, on one desktop or the other.
    void listChanged()
    {
        const QStringList now = m_session->assignedNodes();
        if (now != m_seen) {
            m_seen = now;
            m_session->reopen();
        }
    }

    // The main desktop's pointer and keyboard reach this one as well, through the window
    // it is shown in, whenever the main pointer is over that screen. Once this desktop
    // has a keyboard of its own the main one no longer types here, and once it has a
    // pointer or a pen the main pointer no longer clicks here. With nothing of a kind
    // assigned, the main one still works here, so the screen is never left unusable.
    void settle()
    {
        bool ownKeyboard = false;
        bool ownPointer = false;
        for (const KWin::InputDevice *device : std::as_const(m_own)) {
            ownKeyboard = ownKeyboard || device->isKeyboard();
            ownPointer = ownPointer || device->isPointer() || device->isTabletTool() || device->isTouch();
        }
        // The window manager's own devices, from the main desktop, are the ones with no
        // name; libinput's and fake input's all have one.
        QList<KWin::InputDevice *> host;
        for (KWin::InputDevice *device : KWin::input()->devices()) {
            if (device->name().isEmpty() && !m_own.contains(device)) {
                host.append(device);
            }
        }
        for (KWin::InputDevice *device : std::as_const(m_detached)) {
            if (!host.contains(device)) {
                host.append(device);
            }
        }
        for (KWin::InputDevice *device : std::as_const(host)) {
            const bool detach = (device->isKeyboard() && ownKeyboard) || (device->isPointer() && ownPointer);
            const bool detached = m_detached.contains(device);
            if (detach && !detached) {
                // removeInputDevice leaves the device's events connected to where
                // addInputDevice sent them; they are cut here, and addInputDevice makes
                // them again.
                KWin::InputRedirection *input = KWin::input();
                for (QObject *receiver : {static_cast<QObject *>(input), static_cast<QObject *>(input->keyboard()),
                                          static_cast<QObject *>(input->pointer()), static_cast<QObject *>(input->touch()),
                                          static_cast<QObject *>(input->tablet())}) {
                    disconnect(device, nullptr, receiver, nullptr);
                }
                input->removeInputDevice(device);
                m_detached.append(device);
                connect(device, &QObject::destroyed, this, [this, device]() {
                    m_detached.removeAll(device);
                });
            } else if (!detach && detached) {
                m_detached.removeAll(device);
                KWin::input()->addInputDevice(device);
            }
        }
    }

    SecondScreenSession *m_session = nullptr;
    QFileSystemWatcher m_watcher;
    QStringList m_seen;
    QList<KWin::InputDevice *> m_own;
    QList<KWin::InputDevice *> m_detached;
};

} // namespace

class KWIN_EXPORT SecondScreenInputFactory : public KWin::PluginFactory
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID PluginFactory_iid FILE "metadata.json")
    Q_INTERFACES(KWin::PluginFactory)

public:
    std::unique_ptr<KWin::Plugin> create() const override
    {
        // The layout of KWin's classes is only known for the KWin this was built with.
        if (QCoreApplication::applicationVersion() != QStringLiteral(WAVEOS_KWIN_VERSION)) {
            return nullptr;
        }
        if (qEnvironmentVariableIsEmpty("WAVEOS_SCREENS_RUNDIR")) {
            return nullptr;
        }
        return std::make_unique<SecondScreenInput>();
    }
};

#include "main.moc"
