#include "Screenshot.h"

#include "Clipboard.h"
#include "ScreenRecorder.h"

#include <QBuffer>
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusUnixFileDescriptor>
#include <QDateTime>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QPointer>
#include <QProcess>
#include <QRandomGenerator>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>

#include <cerrno>
#include <fcntl.h>
#include <memory>
#include <thread>
#include <unistd.h>

namespace
{
const QString busPath = QStringLiteral("/Screenshot");
// How long the bar, the crosshair or the countdown is given to leave the screen before the
// picture is taken: a few frames, so that nothing of theirs is in it.
const int leaveTime = 200;

const QString portalService = QStringLiteral("org.freedesktop.portal.Desktop");
const QString portalPath = QStringLiteral("/org/freedesktop/portal/desktop");

const QString kwinService = QStringLiteral("org.kde.KWin");
const QString screenshotPath = QStringLiteral("/org/kde/KWin/ScreenShot2");
const QString screenshotInterface = QStringLiteral("org.kde.KWin.ScreenShot2");
// The script the window manager is given to say what windows there are.
const QString windowsScript = QStringLiteral("waveos-screenshot-windows");

// Where pictures and films wait while their thumbnail is up; one dragged elsewhere stays
// there a while, marked, for whatever it was dropped on to copy it.
QString waitingFolder()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos-screenshots");
}

// Where a picture handed straight to Mail or Preview is put: in the account's own run folder
// when there is one, so that no other account can look inside it or have put a link there
// first. The folder is ours only: a real folder, the account's own, opened to nobody else.
QString handOffFolder()
{
    QString base = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (base.isEmpty()) {
        base = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation);
    }
    if (base.isEmpty()) {
        base = QDir::homePath() + QStringLiteral("/.cache");
    }
    return base + QStringLiteral("/waveos-screenshots");
}

bool makePrivateFolder(const QString &dir)
{
    const QFileInfo info(dir);
    const auto privateBits = QFileDevice::ReadGroup | QFileDevice::WriteGroup | QFileDevice::ExeGroup
        | QFileDevice::ReadOther | QFileDevice::WriteOther | QFileDevice::ExeOther;
    if (info.exists() || info.isSymLink()) {
        // Something of that name is already there: ours only, a folder, and shut to others.
        return info.isDir() && !info.isSymLink() && info.ownerId() == ::getuid() && (info.permissions() & privateBits) == 0;
    }
    if (!QDir().mkpath(info.absolutePath())) {
        return false;
    }
    // mkdir, not mkpath: it fails when something was put there between the look and now.
    if (!QDir().mkdir(dir)) {
        return false;
    }
    return QFile::setPermissions(dir, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
}
QString droppedMark(const QString &file)
{
    const QFileInfo info(file);
    return info.path() + QStringLiteral("/.dropped-") + info.fileName();
}
const int droppedTime = 120000;

bool savesToFolder(const QString &where)
{
    return where == QLatin1String("desktop") || where == QLatin1String("documents") || where == QLatin1String("folder");
}

// The window manager's script: every window on the desktop in use that can be seen, from
// the back to the front, said to the shell as JSON. Its own windows (the crosshair's among
// them) are left out.
const char windowsScriptText[] = R"JS(
const found = [];
for (const w of workspace.stackingOrder) {
    if (w.deleted || w.minimized || w.hidden || w.resourceClass === "waveos-shell"
        || w.popupWindow || w.notification || w.criticalNotification || w.onScreenDisplay || w.appletPopup) {
        continue;
    }
    if (!w.onAllDesktops && w.desktops.indexOf(workspace.currentDesktop) < 0) {
        continue;
    }
    const g = w.frameGeometry;
    if (g.width < 1 || g.height < 1) {
        continue;
    }
    found.push({id: w.internalId.toString(), x: g.x, y: g.y, width: g.width, height: g.height,
                desktop: w.desktopWindow === true});
}
callDBus("org.waveos.Shell", "/Screenshot", "org.waveos.Screenshot", "windowsFound", JSON.stringify(found));
)JS";
}

Screenshot::Screenshot(QObject *parent)
    : QObject(parent)
    , m_recorder(new ScreenRecorder(this))
{
    QSettings settings(QStringLiteral("waveos"), QStringLiteral("screenshot"));
    m_mode = qBound(int(Screen), settings.value(QStringLiteral("mode"), m_mode).toInt(), int(RecordSelection));
    m_saveTo = settings.value(QStringLiteral("saveTo"), m_saveTo).toString();
    m_folder = settings.value(QStringLiteral("folder")).toString();
    m_timer = settings.value(QStringLiteral("timer"), m_timer).toInt();
    m_thumbnail = settings.value(QStringLiteral("thumbnail"), m_thumbnail).toBool();
    m_rememberSelection = settings.value(QStringLiteral("rememberSelection"), m_rememberSelection).toBool();
    m_pointer = settings.value(QStringLiteral("pointer"), m_pointer).toBool();
    m_selection = settings.value(QStringLiteral("selection")).toRect();
    if (m_saveTo == QLatin1String("folder") && m_folder.isEmpty()) {
        m_saveTo = QStringLiteral("desktop");
    }

    m_countdownTimer.setInterval(1000);
    connect(&m_countdownTimer, &QTimer::timeout, this, &Screenshot::tick);

    connect(m_recorder, &ScreenRecorder::started, this, [this] {
        m_recording = true;
        Q_EMIT recordingChanged();
    });
    connect(m_recorder, &ScreenRecorder::failed, this, [this](const QString &why) {
        qWarning() << "waveos-shell: screen recording failed:" << why;
        if (m_recorder->busy()) {
            return;
        }
        m_recording = false;
        Q_EMIT recordingChanged();
    });
    connect(m_recorder, &ScreenRecorder::finished, this, [this](const QString &file) {
        m_recording = false;
        Q_EMIT recordingChanged();
        if (QFileInfo(file).size() > 0) {
            deliver({{}, file, m_recordingStill});
        } else {
            QFile::remove(file);
        }
        m_recordingStill = QImage();
    });

    // What was waiting behind a thumbnail when the shell last stopped is saved, as its
    // thumbnail would have done; what was dropped elsewhere has been copied by now.
    const QDir waiting(waitingFolder());
    for (const QFileInfo &left : waiting.entryInfoList(QDir::Files)) {
        if (left.fileName().startsWith(QLatin1Char('.'))) {
            continue;
        }
        if (QFileInfo::exists(droppedMark(left.filePath()))) {
            QFile::remove(left.filePath());
            continue;
        }
        const QString to = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation) + QLatin1Char('/') + left.fileName();
        if (!QFileInfo::exists(to)) {
            QFile::rename(left.filePath(), to);
        }
    }
    // The marks, and the stills of films' thumbnails.
    for (const QString &name : waiting.entryList({QStringLiteral(".dropped-*"), QStringLiteral(".still-*")}, QDir::Files | QDir::Hidden)) {
        QFile::remove(waiting.filePath(name));
    }

    QDBusConnection::sessionBus().registerObject(busPath, this, QDBusConnection::ExportScriptableSlots);
}

Screenshot::~Screenshot()
{
    // A thumbnail still up when the shell stops: its picture is saved, as it would have been.
    keepShot();
}

void Screenshot::setClipboard(Clipboard *clipboard)
{
    m_clipboard = clipboard;
}

void Screenshot::setEngine(QQmlEngine *engine)
{
    m_recorder->setEngine(engine);
}

void Screenshot::save()
{
    QSettings settings(QStringLiteral("waveos"), QStringLiteral("screenshot"));
    settings.setValue(QStringLiteral("mode"), m_mode);
    settings.setValue(QStringLiteral("saveTo"), m_saveTo);
    settings.setValue(QStringLiteral("folder"), m_folder);
    settings.setValue(QStringLiteral("timer"), m_timer);
    settings.setValue(QStringLiteral("thumbnail"), m_thumbnail);
    settings.setValue(QStringLiteral("rememberSelection"), m_rememberSelection);
    settings.setValue(QStringLiteral("pointer"), m_pointer);
    settings.setValue(QStringLiteral("selection"), m_selection);
    Q_EMIT settingsChanged();
}

bool Screenshot::open() const
{
    return m_open;
}

void Screenshot::setOpen(bool open)
{
    if (open && m_selecting) {
        cancelSelecting();
    }
    if (open != m_open) {
        m_open = open;
        Q_EMIT openChanged();
    }
}

int Screenshot::mode() const
{
    return m_mode;
}

void Screenshot::setMode(int mode)
{
    mode = qBound(int(Screen), mode, int(RecordSelection));
    if (mode != m_mode) {
        m_mode = mode;
        save();
    }
}

QString Screenshot::saveTo() const
{
    return m_saveTo;
}

void Screenshot::setSaveTo(const QString &saveTo)
{
    if (saveTo != m_saveTo && (saveTo != QLatin1String("folder") || !m_folder.isEmpty())) {
        m_saveTo = saveTo;
        save();
    }
}

QString Screenshot::folder() const
{
    return m_folder;
}

QString Screenshot::folderName() const
{
    return m_folder.isEmpty() ? QString() : QFileInfo(m_folder).fileName();
}

int Screenshot::timer() const
{
    return m_timer;
}

void Screenshot::setTimer(int timer)
{
    timer = qMax(0, timer);
    if (timer != m_timer) {
        m_timer = timer;
        save();
    }
}

bool Screenshot::thumbnail() const
{
    return m_thumbnail;
}

void Screenshot::setThumbnail(bool on)
{
    if (on != m_thumbnail) {
        m_thumbnail = on;
        save();
    }
}

bool Screenshot::rememberSelection() const
{
    return m_rememberSelection;
}

void Screenshot::setRememberSelection(bool on)
{
    if (on != m_rememberSelection) {
        m_rememberSelection = on;
        save();
    }
}

bool Screenshot::pointer() const
{
    return m_pointer;
}

void Screenshot::setPointer(bool on)
{
    if (on != m_pointer) {
        m_pointer = on;
        save();
    }
}

QRect Screenshot::selection() const
{
    return m_selection;
}

void Screenshot::setSelection(const QRect &selection)
{
    const QRect normal = selection.normalized();
    if (normal != m_selection) {
        m_selection = normal;
        save();
    }
}

bool Screenshot::selecting() const
{
    return m_selecting;
}

bool Screenshot::windowMode() const
{
    return m_windowMode;
}

void Screenshot::setWindowMode(bool on)
{
    if (on != m_windowMode) {
        m_windowMode = on;
        Q_EMIT selectingChanged();
    }
    if (on) {
        askForWindows();
    }
}

QVariantList Screenshot::windows() const
{
    return m_windows;
}

int Screenshot::countdown() const
{
    return m_countdown;
}

QRect Screenshot::countdownArea() const
{
    return m_countdownArea;
}

bool Screenshot::recording() const
{
    return m_recording;
}

QVariantMap Screenshot::shot() const
{
    return m_shot;
}

void Screenshot::toggleScreenshot()
{
    setOpen(!m_open);
}

void Screenshot::showScreenshotOptions()
{
    setOpen(true);
    Q_EMIT optionsRequested();
}

void Screenshot::captureEntireScreen()
{
    if (m_countdown > 0) {
        return;
    }
    const bool wasUp = m_open || m_selecting;
    setOpen(false);
    if (m_selecting) {
        cancelSelecting();
    }
    QTimer::singleShot(wasUp ? leaveTime : 0, this, [this] {
        takeScreens(false);
    });
}

void Screenshot::captureSelection()
{
    if (m_countdown > 0 || m_selecting) {
        return;
    }
    setOpen(false);
    m_windows.clear();
    m_timedPick = false;
    setSelecting(true, false);
    // Asked now, so that the windows are known by the time Space is pressed.
    askForWindows();
}

void Screenshot::setSelecting(bool on, bool windows)
{
    if (on != m_selecting || windows != m_windowMode) {
        m_selecting = on;
        m_windowMode = windows;
        Q_EMIT selectingChanged();
    }
    if (on && windows) {
        askForWindows();
    }
}

void Screenshot::cancelSelecting()
{
    setSelecting(false, false);
}

// The bar's Capture or Record, for what its mode says.
void Screenshot::capture()
{
    const int mode = m_mode;
    setOpen(false);
    QTimer::singleShot(leaveTime, this, [this, mode] {
        QScreen *screen = QGuiApplication::primaryScreen();
        const QRect whole = screen ? screen->geometry() : QRect();
        const QRect part = m_selection.isValid() ? m_selection : whole;
        switch (mode) {
        case Screen:
            takeScreens(true);
            break;
        case Window:
            // The camera, for the window to be clicked; the timer runs after the click.
            m_timedPick = true;
            setSelecting(true, true);
            break;
        case Selection:
            afterTimer(true, part, [this, part] {
                grab(QStringLiteral("CaptureArea"), {part.x(), part.y(), uint(part.width()), uint(part.height())}, m_pointer, false, [this](const QImage &picture) {
                    if (!picture.isNull()) {
                        deliver({{picture}, {}, {}});
                    }
                });
            });
            break;
        case RecordScreen:
            afterTimer(true, whole, [this, whole] {
                startRecording(whole);
            });
            break;
        case RecordSelection:
            afterTimer(true, part, [this, part] {
                startRecording(part);
            });
            break;
        }
    });
}

void Screenshot::takeArea(const QRect &area)
{
    setSelecting(false, false);
    const QRect part = area.normalized();
    if (part.width() < 1 || part.height() < 1) {
        return;
    }
    setSelection(part);
    QTimer::singleShot(leaveTime, this, [this, part] {
        grab(QStringLiteral("CaptureArea"), {part.x(), part.y(), uint(part.width()), uint(part.height())}, m_pointer, false, [this](const QImage &picture) {
            if (!picture.isNull()) {
                deliver({{picture}, {}, {}});
            }
        });
    });
}

void Screenshot::takeWindow(const QString &id, bool shadow)
{
    // The bar's Window mode waits out its timer after the click; Meta+Shift+4 has none.
    const bool timed = m_timedPick;
    m_timedPick = false;
    QRect area;
    for (const QVariant &each : std::as_const(m_windows)) {
        const QVariantMap window = each.toMap();
        if (window.value(QStringLiteral("id")).toString() == id) {
            area = QRect(window.value(QStringLiteral("x")).toInt(), window.value(QStringLiteral("y")).toInt(), window.value(QStringLiteral("width")).toInt(),
                         window.value(QStringLiteral("height")).toInt());
        }
    }
    setSelecting(false, false);
    QTimer::singleShot(leaveTime, this, [this, id, shadow, timed, area] {
        afterTimer(timed, area, [this, id, shadow] {
            grab(QStringLiteral("CaptureWindow"), {id}, m_pointer, shadow, [this](const QImage &picture) {
                if (!picture.isNull()) {
                    deliver({{picture}, {}, {}});
                }
            });
        });
    });
}

void Screenshot::pictureOf(const QString &window, const std::function<void(QImage)> &done)
{
    grab(QStringLiteral("CaptureWindow"), {window}, false, false, done);
}

// Every screen, one after another, each into its own picture.
void Screenshot::takeScreens(bool timed)
{
    QScreen *main = QGuiApplication::primaryScreen();
    afterTimer(timed, main ? main->geometry() : QRect(), [this] {
        QStringList names;
        for (QScreen *screen : QGuiApplication::screens()) {
            names.append(screen->name());
        }
        auto pictures = std::make_shared<QList<QImage>>();
        auto next = std::make_shared<std::function<void()>>();
        *next = [this, names, pictures, next] {
            if (pictures->size() == names.size()) {
                QList<QImage> taken;
                for (const QImage &picture : std::as_const(*pictures)) {
                    if (!picture.isNull()) {
                        taken.append(picture);
                    }
                }
                if (!taken.isEmpty()) {
                    deliver({taken, {}, {}});
                }
                // The step holds itself; it lets go once it has finished running.
                QTimer::singleShot(0, this, [next] {
                    *next = nullptr;
                });
                return;
            }
            grab(QStringLiteral("CaptureScreen"), {names.at(pictures->size())}, m_pointer, false, [pictures, next](const QImage &picture) {
                pictures->append(picture);
                if (*next) {
                    (*next)();
                }
            });
        };
        (*next)();
    });
}

void Screenshot::afterTimer(bool timed, const QRect &area, const std::function<void()> &then)
{
    if (!timed || m_timer <= 0) {
        then();
        return;
    }
    m_afterCountdown = then;
    m_countdownArea = area;
    m_countdown = m_timer;
    Q_EMIT countdownChanged();
    m_countdownTimer.start();
}

void Screenshot::tick()
{
    m_countdown = qMax(0, m_countdown - 1);
    Q_EMIT countdownChanged();
    if (m_countdown > 0) {
        return;
    }
    m_countdownTimer.stop();
    const auto then = m_afterCountdown;
    m_afterCountdown = nullptr;
    if (then) {
        QTimer::singleShot(leaveTime, this, then);
    }
}

// A picture from the window manager. It writes the picture's pixels into the pipe given
// with the call, and answers with their size and layout.
void Screenshot::grab(const QString &method, const QVariantList &arguments, bool pointer, bool shadow, const std::function<void(QImage)> &done)
{
    int ends[2];
    if (pipe2(ends, O_CLOEXEC) != 0) {
        done(QImage());
        return;
    }

    struct Grab {
        QByteArray data;
        QVariantMap answer;
        bool read = false;
        bool answered = false;
        bool failed = false;
    };
    auto state = std::make_shared<Grab>();
    QPointer<Screenshot> self(this);
    auto finish = [state, done, self] {
        if (!state->read || !state->answered || !self) {
            return;
        }
        if (state->failed) {
            done(QImage());
            return;
        }
        const QVariantMap &answer = state->answer;
        const int width = answer.value(QStringLiteral("width")).toInt();
        const int height = answer.value(QStringLiteral("height")).toInt();
        const int stride = answer.value(QStringLiteral("stride")).toInt();
        const auto format = QImage::Format(answer.value(QStringLiteral("format")).toUInt());
        if (width <= 0 || height <= 0 || stride <= 0 || state->data.size() < qsizetype(stride) * height) {
            qWarning() << "waveos-shell: the window manager's picture could not be read" << answer;
            done(QImage());
            return;
        }
        QImage picture = QImage(reinterpret_cast<const uchar *>(state->data.constData()), width, height, stride, format).copy();
        picture.setDevicePixelRatio(answer.value(QStringLiteral("scale"), 1.0).toDouble());
        done(picture);
    };

    {
        QDBusMessage call = QDBusMessage::createMethodCall(kwinService, screenshotPath, screenshotInterface, method);
        QVariantList all = arguments;
        all << QVariantMap{
            {QStringLiteral("include-cursor"), pointer},
            {QStringLiteral("include-decoration"), true},
            {QStringLiteral("include-shadow"), shadow},
            {QStringLiteral("native-resolution"), true},
        };
        all << QVariant::fromValue(QDBusUnixFileDescriptor(ends[1]));
        call.setArguments(all);
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [state, finish](QDBusPendingCallWatcher *watcher) {
            watcher->deleteLater();
            QDBusPendingReply<QVariantMap> reply = *watcher;
            if (reply.isError()) {
                qWarning() << "waveos-shell: the window manager gave no picture:" << reply.error().name() << reply.error().message();
                state->failed = true;
            } else {
                state->answer = reply.value();
            }
            state->answered = true;
            finish();
        });
    }
    // Only the window manager's copy of the writing end is left, so the reading ends when
    // it has written the picture (or closed it without).
    ::close(ends[1]);

    const int readEnd = ends[0];
    std::thread([readEnd, state, finish] {
        QByteArray data;
        char buffer[1 << 16];
        for (;;) {
            const ssize_t got = ::read(readEnd, buffer, sizeof buffer);
            if (got > 0) {
                data.append(buffer, got);
            } else if (got < 0 && errno == EINTR) {
                continue;
            } else {
                break;
            }
        }
        ::close(readEnd);
        QMetaObject::invokeMethod(qApp, [state, finish, data] {
            state->data = data;
            state->read = true;
            finish();
        }, Qt::QueuedConnection);
    }).detach();
}

// The windows, asked of the window manager by a script it runs once.
void Screenshot::askForWindows()
{
    const QString file = waitingFolder() + QStringLiteral("/.") + windowsScript + QStringLiteral(".js");
    QDir().mkpath(waitingFolder());
    QFile script(file);
    if (!script.exists() || script.size() != qint64(sizeof windowsScriptText - 1)) {
        if (!script.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            return;
        }
        script.write(windowsScriptText);
        script.close();
    }
    QDBusConnection bus = QDBusConnection::sessionBus();
    QDBusMessage unload = QDBusMessage::createMethodCall(kwinService, QStringLiteral("/Scripting"), QStringLiteral("org.kde.kwin.Scripting"), QStringLiteral("unloadScript"));
    unload << windowsScript;
    bus.asyncCall(unload, 1000);
    QDBusMessage load = QDBusMessage::createMethodCall(kwinService, QStringLiteral("/Scripting"), QStringLiteral("org.kde.kwin.Scripting"), QStringLiteral("loadScript"));
    load << file << windowsScript;
    auto *watch = new QDBusPendingCallWatcher(bus.asyncCall(load, 1000), this);
    connect(watch, &QDBusPendingCallWatcher::finished, this, [watch, bus] {
        watch->deleteLater();
        const auto loaded = watch->reply();
        if (loaded.type() != QDBusMessage::ReplyMessage || loaded.arguments().isEmpty()) {
            qWarning() << "waveos-shell: the window manager would not list its windows:" << loaded.errorMessage();
            return;
        }
        const int id = loaded.arguments().constFirst().toInt();
        if (id < 0) {
            return;
        }
        QDBusMessage run = QDBusMessage::createMethodCall(kwinService, QStringLiteral("/Scripting/Script%1").arg(id), QStringLiteral("org.kde.kwin.Script"), QStringLiteral("run"));
        bus.asyncCall(run);
    });
}

void Screenshot::windowsFound(const QString &json)
{
    const QJsonArray list = QJsonDocument::fromJson(json.toUtf8()).array();
    QVariantList windows;
    // The frontmost first, as the crosshair looks for the one under it.
    for (qsizetype i = list.size() - 1; i >= 0; i--) {
        windows.append(list.at(i).toObject().toVariantMap());
    }
    m_windows = windows;
    Q_EMIT windowsChanged();
    // Done with: the window manager forgets the script.
    QDBusMessage unload = QDBusMessage::createMethodCall(kwinService, QStringLiteral("/Scripting"), QStringLiteral("org.kde.kwin.Scripting"), QStringLiteral("unloadScript"));
    unload << windowsScript;
    QDBusConnection::sessionBus().asyncCall(unload);
}

void Screenshot::startRecording(const QRect &area)
{
    if (m_recorder->busy() || !area.isValid()) {
        return;
    }
    m_recordingArea = area;
    QDir().mkpath(waitingFolder());
    m_recorder->start(area, m_pointer, target(QStringLiteral("waiting"), QStringLiteral("Screen Recording"), QStringLiteral("mov"), QDateTime::currentDateTime()));
}

void Screenshot::stopRecording()
{
    if (!m_recorder->busy()) {
        return;
    }
    // The thumbnail's picture: the recorded part as it is when the film ends.
    const QRect area = m_recordingArea;
    grab(QStringLiteral("CaptureArea"), {area.x(), area.y(), uint(area.width()), uint(area.height())}, false, false, [this](const QImage &picture) {
        m_recordingStill = picture;
        m_recorder->stop();
    });
}

void Screenshot::shutter() const
{
    const QString theme = QSettings(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/kdeglobals"), QSettings::IniFormat)
                              .value(QStringLiteral("Sound/Theme"), QStringLiteral("ocean"))
                              .toString();
    for (const QString &each : {theme, QStringLiteral("ocean"), QStringLiteral("freedesktop")}) {
        for (const QString &kind : {QStringLiteral(".oga"), QStringLiteral(".ogg"), QStringLiteral(".wav")}) {
            const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("sounds/%1/stereo/camera-shutter%2").arg(each, kind));
            if (!path.isEmpty()) {
                QProcess::startDetached(QStringLiteral("pw-play"), {QStringLiteral("--media-role"), QStringLiteral("Notification"), path});
                return;
            }
        }
    }
}

// What was taken goes where the bar says: on the clipboard, or into a file that waits
// behind the floating thumbnail (if it is on, and the file goes into a folder), or is
// saved (and handed to Mail or Preview) at once.
void Screenshot::deliver(const Taken &taken)
{
    const bool video = !taken.video.isEmpty();
    // A film cannot be put on the clipboard; it goes to the desktop, as WaveOS's does.
    const QString where = video && m_saveTo == QLatin1String("clipboard") ? QStringLiteral("desktop") : m_saveTo;
    const QDateTime now = QDateTime::currentDateTime();

    // The thumbnail of the one before goes at once, its picture kept, as on the reference desktop.
    keepShot();

    if (!video) {
        shutter();
        if (where == QLatin1String("clipboard")) {
            QByteArray png;
            QBuffer buffer(&png);
            buffer.open(QIODevice::WriteOnly);
            taken.pictures.constFirst().save(&buffer, "PNG");
            if (m_clipboard) {
                m_clipboard->copyData(png, QStringLiteral("image/png"));
            }
            return;
        }
    }

    const bool withThumbnail = m_thumbnail && savesToFolder(where);
    if (video) {
        QString file = taken.video;
        QString still;
        if (withThumbnail && !taken.still.isNull()) {
            still = waitingFolder() + QStringLiteral("/.still-%1.png").arg(++m_shotSerial);
            taken.still.save(still, "PNG");
        }
        if (!withThumbnail || still.isEmpty()) {
            m_shot = {{QStringLiteral("file"), file}};
            m_shotWhere = where;
            file = settleShot(where);
            m_shot.clear();
            handOver(file, where, true);
            return;
        }
        m_shotWhere = where;
        m_shot = {
            {QStringLiteral("file"), file},
            {QStringLiteral("url"), QUrl::fromLocalFile(file).toString()},
            {QStringLiteral("still"), still},
            {QStringLiteral("picture"), QUrl::fromLocalFile(still).toString()},
            {QStringLiteral("video"), true},
            {QStringLiteral("width"), taken.still.width()},
            {QStringLiteral("height"), taken.still.height()},
            {QStringLiteral("serial"), m_shotSerial},
        };
        Q_EMIT shotChanged();
        return;
    }

    QDir().mkpath(waitingFolder());
    const int count = taken.pictures.size();
    for (int i = 0; i < count; i++) {
        const QImage &picture = taken.pictures.at(i);
        const int number = count > 1 ? i + 1 : 0;
        const bool last = i == count - 1;
        if (withThumbnail && last) {
            const QString file = target(QStringLiteral("waiting"), QStringLiteral("Screenshot"), QStringLiteral("png"), now, number);
            if (!picture.save(file, "PNG")) {
                continue;
            }
            m_shotWhere = where;
            m_shot = {
                {QStringLiteral("file"), file},
                {QStringLiteral("url"), QUrl::fromLocalFile(file).toString()},
                {QStringLiteral("picture"), QUrl::fromLocalFile(file).toString()},
                {QStringLiteral("video"), false},
                {QStringLiteral("width"), qRound(picture.width() / picture.devicePixelRatio())},
                {QStringLiteral("height"), qRound(picture.height() / picture.devicePixelRatio())},
                {QStringLiteral("serial"), ++m_shotSerial},
            };
            Q_EMIT shotChanged();
        } else {
            const QString file = target(where, QStringLiteral("Screenshot"), QStringLiteral("png"), now, number);
            if (picture.save(file, "PNG")) {
                handOver(file, where, false);
            }
        }
    }
}

QString Screenshot::folderFor(const QString &where) const
{
    QString dir;
    if (where == QLatin1String("waiting")) {
        dir = waitingFolder();
    } else if (where == QLatin1String("documents")) {
        dir = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    } else if (where == QLatin1String("folder") && QFileInfo(m_folder).isDir()) {
        dir = m_folder;
    } else if (where == QLatin1String("mail") || where == QLatin1String("preview")) {
        // Handed straight to another program, as WaveOS does, and kept nowhere else: in a
        // folder of this account's own, not a shared one another account could fill first.
        dir = handOffFolder();
        return makePrivateFolder(dir) ? dir : QString();
    } else {
        dir = QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
    }
    QDir().mkpath(dir);
    return dir;
}

// "Screenshot 2026-11-16 at 3.04.05 PM.png", with " (2)" after it should there be one of
// that name, and " (1)", " (2)"... for each screen when there are several.
QString Screenshot::target(const QString &where, const QString &kind, const QString &suffix, const QDateTime &when, int number) const
{
    const QString folder = folderFor(where);
    if (folder.isEmpty()) {
        return QString();
    }
    const QString stamp = QLocale::c().toString(when, QStringLiteral("yyyy-MM-dd 'at' h.mm.ss AP"));
    const QString base = folder + QLatin1Char('/') + kind + QLatin1Char(' ') + stamp + (number > 0 ? QStringLiteral(" (%1)").arg(number) : QString());
    QString file = base + QLatin1Char('.') + suffix;
    for (int n = 2; QFileInfo::exists(file); n++) {
        file = base + QStringLiteral(" (%1).").arg(n) + suffix;
    }
    return file;
}

// The waiting file, moved to the folder `where` names, under its own name (or one beside it
// if that is taken).
QString Screenshot::settleShot(const QString &where)
{
    const QString from = m_shot.value(QStringLiteral("file")).toString();
    if (from.isEmpty() || !QFileInfo::exists(from)) {
        return QString();
    }
    const QFileInfo info(from);
    const QString folder = folderFor(where);
    if (folder.isEmpty()) {
        return QString();
    }
    const QString base = folder + QLatin1Char('/') + info.completeBaseName();
    QString to = base + QLatin1Char('.') + info.suffix();
    for (int n = 2; QFileInfo::exists(to); n++) {
        to = base + QStringLiteral(" (%1).").arg(n) + info.suffix();
    }
    if (!QFile::rename(from, to)) {
        if (!QFile::copy(from, to)) {
            return QString();
        }
        QFile::remove(from);
    }
    return to;
}

void Screenshot::handOver(const QString &file, const QString &where, bool video) const
{
    if (file.isEmpty()) {
        return;
    }
    if (where == QLatin1String("mail")) {
        QProcess::startDetached(QStringLiteral("xdg-email"), {QStringLiteral("--attach"), file});
    } else if (where == QLatin1String("preview")) {
        const QString preview = QStandardPaths::findExecutable(QStringLiteral("waveos-preview"));
        if (!video && !preview.isEmpty()) {
            QProcess::startDetached(preview, {file});
        } else {
            QProcess::startDetached(QStringLiteral("xdg-open"), {file});
        }
    }
}

void Screenshot::endShot()
{
    const QString still = m_shot.value(QStringLiteral("still")).toString();
    if (!still.isEmpty()) {
        QFile::remove(still);
    }
    m_shot.clear();
    Q_EMIT shotChanged();
}

void Screenshot::keepShot()
{
    if (m_shot.isEmpty()) {
        return;
    }
    settleShot(m_shotWhere);
    endShot();
}

void Screenshot::openShot()
{
    if (m_shot.isEmpty()) {
        return;
    }
    const bool video = m_shot.value(QStringLiteral("video")).toBool();
    const QString file = settleShot(m_shotWhere);
    endShot();
    // Into Preview, to be marked up, as clicking the thumbnail does there; a film into
    // the film player.
    handOver(file, QStringLiteral("preview"), video);
}

void Screenshot::moveShot(const QString &where)
{
    if (m_shot.isEmpty()) {
        return;
    }
    if (where == QLatin1String("clipboard")) {
        QFile file(m_shot.value(QStringLiteral("file")).toString());
        if (file.open(QIODevice::ReadOnly) && m_clipboard) {
            m_clipboard->copyData(file.readAll(), QStringLiteral("image/png"));
        }
        file.close();
        file.remove();
        endShot();
        return;
    }
    settleShot(where);
    endShot();
}

void Screenshot::revealShot()
{
    if (m_shot.isEmpty()) {
        return;
    }
    const QString file = settleShot(m_shotWhere);
    endShot();
    if (file.isEmpty()) {
        return;
    }
    QDBusMessage show = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("/org/freedesktop/FileManager1"),
                                                       QStringLiteral("org.freedesktop.FileManager1"), QStringLiteral("ShowItems"));
    show << QStringList{QUrl::fromLocalFile(file).toString()} << QString();
    QDBusConnection::sessionBus().asyncCall(show);
}

void Screenshot::deleteShot()
{
    if (m_shot.isEmpty()) {
        return;
    }
    QFile::remove(m_shot.value(QStringLiteral("file")).toString());
    endShot();
}

// Dropped on another app, in a folder or on the desktop, which copy it from where it
// waits: it is not saved as well, and is let go of a minute later.
void Screenshot::shotDropped()
{
    if (m_shot.isEmpty()) {
        return;
    }
    const QString from = m_shot.value(QStringLiteral("file")).toString();
    // Left where the drag said it was for a while, for whatever it was dropped on to copy:
    // the desktop asks first what to do with a picture, and copies only once answered. A
    // mark beside it says it is not to be saved should the shell start again meanwhile.
    const QString mark = droppedMark(from);
    QFile(mark).open(QIODevice::WriteOnly);
    QTimer::singleShot(droppedTime, [from, mark] {
        QFile::remove(from);
        QFile::remove(mark);
    });
    endShot();
}

// Other Location...: the desktop's own folder chooser, through its portal. The answer
// comes as a signal on a request object whose path is known before asking.
void Screenshot::chooseFolder()
{
    setOpen(false);
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!m_request.isEmpty()) {
        bus.disconnect(portalService, m_request, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"),
                       this, SLOT(folderChosen(uint, QVariantMap)));
    }
    const QString token = QStringLiteral("waveos_screenshot_%1").arg(QRandomGenerator::global()->generate());
    QString sender = bus.baseService().mid(1);
    sender.replace(QLatin1Char('.'), QLatin1Char('_'));
    m_request = portalPath + QStringLiteral("/request/") + sender + QLatin1Char('/') + token;
    bus.connect(portalService, m_request, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"),
                this, SLOT(folderChosen(uint, QVariantMap)));

    QVariantMap options{
        {QStringLiteral("handle_token"), token},
        {QStringLiteral("directory"), true},
        {QStringLiteral("modal"), true},
        {QStringLiteral("accept_label"), QStringLiteral("Choose")},
    };
    if (!m_folder.isEmpty()) {
        options.insert(QStringLiteral("current_folder"), QFile::encodeName(m_folder) + '\0');
    }
    QDBusMessage ask = QDBusMessage::createMethodCall(portalService, portalPath, QStringLiteral("org.freedesktop.portal.FileChooser"), QStringLiteral("OpenFile"));
    ask << QString() << QStringLiteral("Save Screenshots To") << options;
    bus.asyncCall(ask);
}

void Screenshot::folderChosen(uint response, const QVariantMap &results)
{
    QDBusConnection::sessionBus().disconnect(portalService, m_request, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"),
                                             this, SLOT(folderChosen(uint, QVariantMap)));
    m_request.clear();
    const QStringList uris = results.value(QStringLiteral("uris")).toStringList();
    if (response == 0 && !uris.isEmpty()) {
        const QString path = QUrl(uris.first()).toLocalFile();
        if (!path.isEmpty()) {
            m_folder = path;
            m_saveTo = QStringLiteral("folder");
            save();
        }
    }
    setOpen(true);
}
