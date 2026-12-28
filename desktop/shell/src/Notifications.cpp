#include "FocusSchedule.h"
#include "Notifications.h"

#include "CrashNotice.h"

#include <KConfigGroup>
#include <KService>
#include <KWaylandExtras>
#include <KWindowSystem>

#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QScreen>
#include <QGuiApplication>
#include <QFileInfo>
#include <QFuture>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <QWindow>

#include <limits>
#include <memory>

namespace
{
const QString serviceName = QStringLiteral("org.freedesktop.Notifications");
const QString objectPath = QStringLiteral("/org/freedesktop/Notifications");
const QString settingsFile = QStringLiteral("plasmanotifyrc");

// Why a notification closed, as the specification numbers them.
enum Reason : uint {
    Expired = 1,
    Dismissed = 2,
    Closed = 3,
};

// The most kept in the list; older ones go first. WaveOS keeps a week's at most, and no
// one reads back further than a screenful or two.
const int listKept = 100;

// How long a click waits for the window manager's token before the app is told without one.
const int tokenWait = 300;

// The list, kept from one start of the shell to the next, and the pictures notifications
// came with.
QString listPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/waveos/notifications.json");
}
QString picturesFolder()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos/notifications");
}

// An icon as the interface shows it: a file's URL, or a name from the icon theme.
QString iconUrl(const QString &icon)
{
    if (icon.isEmpty()) {
        return {};
    }
    if (icon.startsWith(QLatin1String("file://"))) {
        return icon;
    }
    if (icon.startsWith(QLatin1Char('/'))) {
        return QUrl::fromLocalFile(icon).toString();
    }
    return QStringLiteral("image://icon/") + icon;
}

// A picture sent with the notification as its pixels, (iiibiiay): width, height, bytes a
// row, alpha, bits a sample, samples a pixel, the bytes.
QImage pictureOf(const QVariant &value)
{
    if (!value.canConvert<QDBusArgument>()) {
        return {};
    }
    const QDBusArgument argument = value.value<QDBusArgument>();
    int width = 0;
    int height = 0;
    int stride = 0;
    bool alpha = false;
    int bits = 0;
    int channels = 0;
    QByteArray bytes;
    argument.beginStructure();
    argument >> width >> height >> stride >> alpha >> bits >> channels >> bytes;
    argument.endStructure();
    if (width <= 0 || height <= 0 || width > 4096 || height > 4096 || bits != 8 || (channels != 3 && channels != 4)
        || stride < width * channels || bytes.size() < qint64(stride) * (height - 1) + qint64(width) * channels) {
        return {};
    }
    const QImage::Format format = channels == 4 ? QImage::Format_RGBA8888 : QImage::Format_RGB888;
    return QImage(reinterpret_cast<const uchar *>(bytes.constData()), width, height, stride, format).copy();
}

// The body as the list and banners show it: the few tags the specification allows (bold,
// italic, underline, links) kept, pictures left out, line breaks as breaks.
QString bodyOf(QString body)
{
    body.remove(QRegularExpression(QStringLiteral("<img[^>]*>"), QRegularExpression::CaseInsensitiveOption));
    // Plain text with a lone & would end up half shown.
    body.replace(QRegularExpression(QStringLiteral("&(?![a-zA-Z]+;|#[0-9]+;|#x[0-9a-fA-F]+;)")), QStringLiteral("&amp;"));
    body.replace(QLatin1Char('\n'), QStringLiteral("<br>"));
    return body;
}
}

// org.freedesktop.Notifications, as version 1.2 of the specification has it.
class NotificationsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.Notifications")
    Q_PROPERTY(bool Inhibited READ inhibited)

public:
    explicit NotificationsAdaptor(Notifications *parent)
        : QDBusAbstractAdaptor(parent)
        , m_server(parent)
    {
        connect(parent, &Notifications::NotificationClosed, this, &NotificationsAdaptor::NotificationClosed);
        connect(parent, &Notifications::ActionInvoked, this, &NotificationsAdaptor::ActionInvoked);
        connect(parent, &Notifications::ActivationToken, this, &NotificationsAdaptor::ActivationToken);
    }

    bool inhibited() const
    {
        return m_server->inhibited();
    }

public Q_SLOTS:
    QStringList GetCapabilities() const
    {
        return m_server->capabilities();
    }
    uint Notify(const QString &app_name, uint replaces_id, const QString &app_icon, const QString &summary, const QString &body,
                const QStringList &actions, const QVariantMap &hints, int expire_timeout)
    {
        return m_server->notify(app_name, replaces_id, app_icon, summary, body, actions, hints, expire_timeout);
    }
    void CloseNotification(uint id)
    {
        m_server->closeNotification(id);
    }
    QString GetServerInformation(QString &vendor, QString &version, QString &spec_version) const
    {
        vendor = QStringLiteral("WaveOS");
        version = QCoreApplication::applicationVersion().isEmpty() ? QStringLiteral("1.0") : QCoreApplication::applicationVersion();
        spec_version = QStringLiteral("1.2");
        return QStringLiteral("WaveOS");
    }
    uint Inhibit(const QString &desktop_entry, const QString &reason, const QVariantMap &hints, const QDBusMessage &call)
    {
        return m_server->inhibit(call.service(), desktop_entry, reason, hints);
    }
    void UnInhibit(uint cookie, const QDBusMessage &call)
    {
        m_server->unInhibit(cookie, call.service());
    }

Q_SIGNALS:
    void NotificationClosed(uint id, uint reason);
    void ActionInvoked(uint id, const QString &action_key);
    void ActivationToken(uint id, const QString &activation_token);

private:
    Notifications *m_server;
};

// WaveOS's own: Do Not Disturb, for anything that turns it on and off from outside the
// shell, and the list emptied (the screenshot test starts from an empty one).
class WaveOSNotificationsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Notifications")
    Q_PROPERTY(bool DoNotDisturb READ doNotDisturb WRITE setDoNotDisturb)

public:
    explicit WaveOSNotificationsAdaptor(Notifications *parent)
        : QDBusAbstractAdaptor(parent)
        , m_server(parent)
    {
    }
    bool doNotDisturb() const
    {
        return m_server->doNotDisturb();
    }
    void setDoNotDisturb(bool on)
    {
        m_server->setDoNotDisturb(on);
    }

public Q_SLOTS:
    void ClearAll()
    {
        m_server->clearAll();
    }

private:
    Notifications *m_server;
};

Notifications::Notifications(bool keepList, QObject *parent)
    : QObject(parent)
    , m_keepList(keepList)
    , m_config(KSharedConfig::openConfig(settingsFile))
{
    m_watcher = KConfigWatcher::create(m_config);
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, &Notifications::readSettings);
    // Do Not Disturb set until a time ends at that time.
    m_quietEnd.setSingleShot(true);
    connect(&m_quietEnd, &QTimer::timeout, this, &Notifications::readSettings);
    readSettings();

    m_saving.setSingleShot(true);
    m_saving.setInterval(1000);
    connect(&m_saving, &QTimer::timeout, this, &Notifications::save);

    m_inhibitors.setConnection(QDBusConnection::sessionBus());
    m_inhibitors.setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
    connect(&m_inhibitors, &QDBusServiceWatcher::serviceUnregistered, this, [this](const QString &gone) {
        const bool before = inhibited();
        for (auto it = m_inhibitions.begin(); it != m_inhibitions.end();) {
            it = it.value() == gone ? m_inhibitions.erase(it) : std::next(it);
        }
        m_inhibitors.removeWatchedService(gone);
        if (before != inhibited()) {
            Q_EMIT inhibitedChanged();
            Q_EMIT doNotDisturbChanged();
        }
    });

    if (m_keepList) {
        load();
    }
}

bool Notifications::serve(bool queue)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    new NotificationsAdaptor(this);
    new WaveOSNotificationsAdaptor(this);
    if (!bus.registerObject(objectPath, this)) {
        qWarning("waveos-shell: the notifications object could not be put on the bus");
        return false;
    }
    // Nothing else should have the name: KDE's server lives only in a system tray WaveOS
    // has not got. Its activation file starts only something that waits for the name,
    // which this then answers. Queued, the name comes here as soon as any other lets go.
    const auto reply = bus.interface()->registerService(serviceName,
                                                        queue ? QDBusConnectionInterface::QueueService : QDBusConnectionInterface::DontQueueService,
                                                        QDBusConnectionInterface::DontAllowReplacement);
    if (!reply.isValid() || reply.value() == QDBusConnectionInterface::ServiceNotRegistered) {
        qWarning("waveos-shell: another program is the notification server");
        return false;
    }
    if (reply.value() == QDBusConnectionInterface::ServiceQueued) {
        qWarning("waveos-shell: another program is the notification server; waiting for it to stop");
    }
    return true;
}

QVariantList Notifications::delivered() const
{
    return m_delivered;
}

bool Notifications::doNotDisturb() const
{
    return m_focusActive || inhibited();
}

void Notifications::setDoNotDisturb(bool on)
{
    KConfigGroup group = m_config->group(QStringLiteral("DoNotDisturb"));
    FocusSchedule::setManual(group, QDateTime::currentDateTime(), on ? -1 : 0);
    if (!on) {
        // Quiet asked for by programs ends too, as Plasma's switch ends it.
        if (!m_inhibitions.isEmpty()) {
            m_inhibitions.clear();
            Q_EMIT inhibitedChanged();
        }
    }
    readSettings();
}

int Notifications::bannerTime() const
{
    return m_bannerTime;
}

int Notifications::bannerPosition() const
{
    return m_bannerPosition;
}

void Notifications::readSettings()
{
    m_config->reparseConfiguration();
    const bool wasQuiet = doNotDisturb();
    const int time = m_bannerTime;
    const int position = m_bannerPosition;

    const auto focus = m_config->group(QStringLiteral("DoNotDisturb"));
    const auto now = QDateTime::currentDateTime();
    m_focusActive = FocusSchedule::active(focus, now);
    const KConfigGroup banners = m_config->group(QStringLiteral("Notifications"));
    m_bannerTime = qMax(0, banners.readEntry("PopupTimeout", 5000));
    m_bannerPosition = banners.readEntry("PopupPosition", 3);
    if (m_bannerPosition < 1 || m_bannerPosition > 6) {
        m_bannerPosition = 3;
    }

    m_quietEnd.stop();
    const auto remaining = now.msecsTo(focus.readEntry("Until", QDateTime()));
    if (focus.readEntry("WaveSchedule", false) || remaining > 0) {
        const int nextMinute = 60000 - now.time().msecsSinceStartOfDay() % 60000;
        m_quietEnd.setTimerType(Qt::PreciseTimer);
        m_quietEnd.start(remaining > 0 ? int(qMin<qint64>(remaining, nextMinute)) : nextMinute);
    }
    if (wasQuiet != doNotDisturb()) {
        Q_EMIT doNotDisturbChanged();
    }
    if (time != m_bannerTime || position != m_bannerPosition) {
        Q_EMIT settingsChanged();
    }
}

QStringList Notifications::capabilities() const
{
    return {
        QStringLiteral("body"),
        QStringLiteral("body-markup"),
        QStringLiteral("body-hyperlinks"),
        QStringLiteral("actions"),
        QStringLiteral("icon-static"),
        QStringLiteral("persistence"),
        QStringLiteral("sound"),
        QStringLiteral("inhibitions"),
        QStringLiteral("x-kde-display-appname"),
        QStringLiteral("x-kde-origin-name"),
    };
}

Notifications::App Notifications::appFor(const QString &appName, const QVariantMap &hints) const
{
    KService::Ptr service;
    const QString entry = hints.value(QStringLiteral("desktop-entry")).toString().remove(QLatin1String(".desktop"));
    if (!entry.isEmpty()) {
        service = KService::serviceByDesktopName(entry);
        if (!service) {
            service = KService::serviceByStorageId(entry);
        }
    }
    // Without the hint, the app as it calls itself: its entry's name ("firefox"), or the
    // name it shows ("Firefox").
    if (!service && !appName.isEmpty()) {
        const QString lower = appName.toLower();
        for (const QString &guess : {lower, QString(lower).replace(QLatin1Char(' '), QLatin1Char('-')), lower + QLatin1Char('_') + lower}) {
            service = KService::serviceByDesktopName(guess);
            if (service) {
                break;
            }
        }
        if (!service) {
            const KService::List all = KService::allServices();
            for (const KService::Ptr &each : all) {
                if (!each->noDisplay() && each->name().compare(appName, Qt::CaseInsensitive) == 0) {
                    service = each;
                    break;
                }
            }
        }
    }

    App app;
    if (service) {
        app.entry = service->desktopEntryName();
        app.name = service->name();
        app.icon = service->icon();
        app.path = service->entryPath();
    }
    const QString shown = hints.value(QStringLiteral("x-kde-display-appname")).toString();
    if (!shown.isEmpty()) {
        app.name = shown;
    }
    if (app.name.isEmpty()) {
        app.name = appName;
    }
    return app;
}

QString Notifications::keepImage(uint id, const QVariantMap &hints) const
{
    for (const char *key : {"image-data", "image_data", "icon_data"}) {
        const QImage picture = pictureOf(hints.value(QLatin1String(key)));
        if (picture.isNull()) {
            continue;
        }
        QDir().mkpath(picturesFolder());
        const QString path = QStringLiteral("%1/%2-%3.png").arg(picturesFolder()).arg(QDateTime::currentMSecsSinceEpoch()).arg(id);
        // Twice the largest it is drawn at is plenty.
        const QImage small = picture.width() > 128 || picture.height() > 128
            ? picture.scaled(128, 128, Qt::KeepAspectRatio, Qt::SmoothTransformation) : picture;
        if (small.save(path, "PNG")) {
            return QUrl::fromLocalFile(path).toString();
        }
    }
    for (const char *key : {"image-path", "image_path"}) {
        // A picture's file; a name from the icon theme is an icon (libnotify's
        // notify-send names its -i icon here as well as as the app's icon).
        const QString path = hints.value(QLatin1String(key)).toString();
        if (path.startsWith(QLatin1Char('/')) || path.startsWith(QLatin1String("file://"))) {
            return iconUrl(path);
        }
    }
    return {};
}

uint Notifications::notify(const QString &appName, uint replacesId, const QString &appIcon, const QString &summary,
                           const QString &body, const QStringList &actions, const QVariantMap &hints, int expireTimeout)
{
    App app = appFor(appName, hints);
    const std::optional<CrashNotice> crash = CrashNotice::from(body, hints);
    if (crash && !crash->icon.isEmpty()) {
        app.icon = crash->icon;
    }
    const int replacing = replacesId ? indexOf(replacesId) : -1;
    const uint id = replacing >= 0 ? replacesId : m_next++;

    // The app's own icon at the start, as WaveOS always shows; a picture of the
    // notification's own (an avatar, a thumbnail) at the end.
    QString image = keepImage(id, hints);
    QString icon = iconUrl(app.icon);
    const bool iconIsPicture = appIcon.startsWith(QLatin1Char('/')) || appIcon.startsWith(QLatin1String("file://"));
    if (icon.isEmpty()) {
        icon = iconUrl(appIcon.isEmpty() ? hints.value(QStringLiteral("image-path")).toString() : appIcon);
    } else if (iconIsPicture && image.isEmpty()) {
        image = iconUrl(appIcon);
    }
    if (icon.isEmpty() && !image.isEmpty()) {
        icon = image;
        image.clear();
    }
    if (icon.isEmpty()) {
        icon = iconUrl(QStringLiteral("preferences-desktop-notification"));
    }

    QVariantList actionList;
    bool hasDefault = false;
    for (int i = 0; i + 1 < actions.size(); i += 2) {
        if (actions.at(i) == QLatin1String("default")) {
            hasDefault = true;
            continue;
        }
        actionList.append(QVariantMap{{QStringLiteral("key"), actions.at(i)}, {QStringLiteral("label"), actions.at(i + 1)}});
    }

    const int urgency = hints.value(QStringLiteral("urgency"), 1).toInt();
    const bool transient = hints.value(QStringLiteral("transient")).toBool();
    const bool resident = hints.value(QStringLiteral("resident")).toBool();

    // The app's switches in Settings > Notifications, under its launcher entry. An app
    // is put there the first time it notifies, as Plasma's server does, so it can be
    // switched off.
    bool showBanner = true;
    bool keep = !transient;
    // Its sound, and its banner kept until dismissed (WaveOS's Persistent alert style).
    bool sound = true;
    bool persistent = false;
    if (!app.entry.isEmpty()) {
        KConfigGroup group = m_config->group(QStringLiteral("Applications")).group(app.entry);
        if (!group.hasKey("Seen")) {
            group.writeEntry("Seen", true, KConfigBase::Persistent | KConfigBase::Notify);
            m_config->sync();
        }
        showBanner = group.readEntry("ShowPopups", true);
        keep = keep && group.readEntry("ShowInHistory", true);
        sound = group.readEntry("PlaySound", true);
        persistent = group.readEntry("Persistent", false);
    }

    // How long its banner stays: the user's choice, or as long as the app asks for when
    // it asks for a time of its own; until dismissed when critical, when the app asks
    // for that, or when the user has chosen it.
    int time = m_bannerTime;
    if (expireTimeout > 0 && time > 0) {
        time = expireTimeout;
    } else if (expireTimeout == 0 || urgency >= 2 || persistent) {
        time = 0;
    }

    QVariantMap notification{
        {QStringLiteral("id"), id},
        {QStringLiteral("app"), app.entry.isEmpty() ? appName : app.entry},
        {QStringLiteral("appName"), app.name},
        {QStringLiteral("entryPath"), app.path},
        {QStringLiteral("icon"), icon},
        {QStringLiteral("image"), image},
        {QStringLiteral("title"), crash ? crash->title : summary},
        {QStringLiteral("body"), bodyOf(crash ? crash->body : body)},
        {QStringLiteral("time"), QDateTime::currentMSecsSinceEpoch()},
        {QStringLiteral("actions"), actionList},
        {QStringLiteral("hasDefault"), hasDefault},
        {QStringLiteral("urgency"), urgency},
        {QStringLiteral("resident"), resident},
        {QStringLiteral("keep"), keep},
        {QStringLiteral("bannerTime"), time},
        {QStringLiteral("live"), true},
    };

    if (replacing >= 0) {
        // Its old picture goes; the notification comes back to the top.
        const QString old = m_delivered.at(replacing).toMap().value(QStringLiteral("image")).toString();
        if (old != image && old.startsWith(QUrl::fromLocalFile(picturesFolder()).toString())) {
            QFile::remove(QUrl(old).toLocalFile());
        }
        m_delivered.removeAt(replacing);
    }
    m_delivered.prepend(notification);
    // The oldest go once there are too many.
    while (m_delivered.size() > listKept) {
        const QVariantMap last = m_delivered.takeLast().toMap();
        const QString old = last.value(QStringLiteral("image")).toString();
        if (old.startsWith(QUrl::fromLocalFile(picturesFolder()).toString())) {
            QFile::remove(QUrl(old).toLocalFile());
        }
    }
    Q_EMIT deliveredChanged();
    if (keep) {
        m_saving.start();
    }

    if (showBanner && !doNotDisturb() && !quietForScreen()) {
        Q_EMIT banner(notification);
        if (sound && !hints.value(QStringLiteral("suppress-sound")).toBool()) {
            playSound(hints);
        }
    } else if (!keep) {
        // Neither shown nor kept: it is over at once.
        QTimer::singleShot(0, this, [this, id] {
            remove(id, Expired);
        });
    }
    return id;
}

void Notifications::closeNotification(uint id)
{
    if (indexOf(id) < 0) {
        return;
    }
    remove(id, Closed);
}

int Notifications::indexOf(uint id) const
{
    for (int i = 0; i < m_delivered.size(); ++i) {
        if (m_delivered.at(i).toMap().value(QStringLiteral("id")).toUInt() == id) {
            return i;
        }
    }
    return -1;
}

void Notifications::remove(uint id, uint reason)
{
    const int index = indexOf(id);
    if (index < 0) {
        return;
    }
    const QVariantMap gone = m_delivered.takeAt(index).toMap();
    const QString image = gone.value(QStringLiteral("image")).toString();
    if (image.startsWith(QUrl::fromLocalFile(picturesFolder()).toString())) {
        QFile::remove(QUrl(image).toLocalFile());
    }
    Q_EMIT withdrawn(id);
    Q_EMIT deliveredChanged();
    m_saving.start();
    // Kept from an earlier start of the shell, it is no longer any app's.
    if (gone.value(QStringLiteral("live")).toBool()) {
        Q_EMIT NotificationClosed(id, reason);
    }
}

void Notifications::activate(uint id, const QString &action, QObject *window)
{
    const int index = indexOf(id);
    if (index < 0) {
        return;
    }
    const QVariantMap notification = m_delivered.at(index).toMap();
    const bool live = notification.value(QStringLiteral("live")).toBool();
    const bool answered = live && (action != QLatin1String("default") || notification.value(QStringLiteral("hasDefault")).toBool());
    if (!answered) {
        // Nothing to tell the app (it has no default action, or is no longer running):
        // the click opens the app, as on WaveOS.
        const QString path = notification.value(QStringLiteral("entryPath")).toString();
        if (!path.isEmpty()) {
            if (qEnvironmentVariableIsSet("WAVEOS_SECOND_DESKTOP")) {
                QProcess::startDetached(QStringLiteral("/usr/libexec/waveos-screens-launch"), {path});
            } else {
                QProcess::startDetached(QStringLiteral("gio"), {QStringLiteral("launch"), path});
            }
        }
        if (!notification.value(QStringLiteral("resident")).toBool()) {
            remove(id, Dismissed);
        }
        return;
    }

    // The app is told with a token from the window manager, which lets it bring its
    // window forward; it is asked for with the click that chose the action.
    auto *shown = qobject_cast<QWindow *>(window);
    if (shown && KWindowSystem::isPlatformWayland()) {
        // Whichever comes first, the token or the end of the wait, tells the app.
        auto told = std::make_shared<bool>(false);
        KWaylandExtras::xdgActivationToken(shown, notification.value(QStringLiteral("app")).toString())
            .then(this, [this, id, action, told](const QString &token) {
                if (!*told) {
                    *told = true;
                    tell(id, action, token);
                }
            });
        QTimer::singleShot(tokenWait, this, [this, id, action, told] {
            if (!*told) {
                *told = true;
                tell(id, action, QString());
            }
        });
        return;
    }
    tell(id, action, QString());
}

void Notifications::tell(uint id, const QString &action, const QString &token)
{
    const int index = indexOf(id);
    if (index < 0) {
        return;
    }
    if (!token.isEmpty()) {
        Q_EMIT ActivationToken(id, token);
    }
    Q_EMIT ActionInvoked(id, action);
    if (!m_delivered.at(index).toMap().value(QStringLiteral("resident")).toBool()) {
        remove(id, Dismissed);
    }
}

void Notifications::dismiss(uint id)
{
    remove(id, Dismissed);
}

void Notifications::dismissApp(const QString &app)
{
    QList<uint> ids;
    for (const QVariant &each : std::as_const(m_delivered)) {
        const QVariantMap notification = each.toMap();
        if (notification.value(QStringLiteral("app")).toString() == app) {
            ids.append(notification.value(QStringLiteral("id")).toUInt());
        }
    }
    for (uint id : std::as_const(ids)) {
        remove(id, Dismissed);
    }
}

void Notifications::clearAll()
{
    QList<uint> ids;
    for (const QVariant &each : std::as_const(m_delivered)) {
        ids.append(each.toMap().value(QStringLiteral("id")).toUInt());
    }
    for (uint id : std::as_const(ids)) {
        remove(id, Dismissed);
    }
}

void Notifications::bannerGone(uint id)
{
    const int index = indexOf(id);
    if (index >= 0 && !m_delivered.at(index).toMap().value(QStringLiteral("keep")).toBool()) {
        remove(id, Expired);
    }
}

uint Notifications::inhibit(const QString &caller, const QString &desktopEntry, const QString &reason, const QVariantMap &hints)
{
    Q_UNUSED(desktopEntry)
    Q_UNUSED(reason)
    Q_UNUSED(hints)
    const bool before = inhibited();
    const uint cookie = m_nextCookie++;
    m_inhibitions.insert(cookie, caller);
    if (!caller.isEmpty()) {
        m_inhibitors.addWatchedService(caller);
    }
    if (!before) {
        Q_EMIT inhibitedChanged();
        Q_EMIT doNotDisturbChanged();
    }
    return cookie;
}

void Notifications::unInhibit(uint cookie, const QString &caller)
{
    if (!m_inhibitions.contains(cookie) || m_inhibitions.value(cookie) != caller)
        return;
    const bool before = inhibited();
    m_inhibitions.remove(cookie);
    if (!m_inhibitions.values().contains(caller))
        m_inhibitors.removeWatchedService(caller);
    if (before != inhibited()) {
        Q_EMIT inhibitedChanged();
        Q_EMIT doNotDisturbChanged();
    }
}

bool Notifications::inhibited() const
{
    return !m_inhibitions.isEmpty();
}

bool Notifications::quietForScreen() const
{
    const KConfigGroup group = m_config->group(QStringLiteral("DoNotDisturb"));
    if (m_fullScreen && group.readEntry("WhenFullscreen", true)) {
        return true;
    }
    if (!group.readEntry("WhenScreensMirrored", true)) {
        return false;
    }
    // Mirrored screens show the same part of the desktop: two of them in the same place.
    const QList<QScreen *> screens = QGuiApplication::screens();
    for (int i = 0; i < screens.size(); ++i) {
        for (int j = i + 1; j < screens.size(); ++j) {
            if (screens.at(i)->geometry() == screens.at(j)->geometry()) {
                return true;
            }
        }
    }
    return false;
}

namespace
{
// The folder a sound theme is in, or empty where there is none of that name.
QString soundTheme(const QString &theme)
{
    for (const QString &data : QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation)) {
        const QString path = data + QStringLiteral("/sounds/") + theme;
        if (QFile::exists(path + QStringLiteral("/index.theme"))) {
            return path;
        }
    }
    return {};
}
}

void Notifications::playSound(const QVariantMap &hints) const
{
    // Settings > Sound's switch for the sounds of events.
    const KConfigGroup sound = KSharedConfig::openConfig(QStringLiteral("kdeglobals"))->group(QStringLiteral("Sound"));
    if (!sound.readEntry("Enable", true)) {
        return;
    }
    QString file = hints.value(QStringLiteral("sound-file")).toString();
    if (!file.isEmpty()) {
        QProcess::startDetached(QStringLiteral("pw-play"), {QUrl(file).isLocalFile() ? QUrl(file).toLocalFile() : file});
        return;
    }

    // The theme chosen as the alert sound, then those it inherits from, then the
    // freedesktop one every theme falls back to, as Settings plays it.
    QStringList chain{sound.readEntry("Theme", QStringLiteral("ocean"))};
    for (int i = 0; i < chain.size() && i < 8; ++i) {
        const QString folder = soundTheme(chain.at(i));
        if (folder.isEmpty()) {
            continue;
        }
        QSettings index(folder + QStringLiteral("/index.theme"), QSettings::IniFormat);
        index.beginGroup(QStringLiteral("Sound Theme"));
        const QStringList inherits = index.value(QStringLiteral("Inherits")).toString().split(QLatin1Char(','), Qt::SkipEmptyParts);
        for (const QString &parent : inherits) {
            if (!chain.contains(parent.trimmed())) {
                chain.append(parent.trimmed());
            }
        }
    }
    if (!chain.contains(QStringLiteral("freedesktop"))) {
        chain.append(QStringLiteral("freedesktop"));
    }
    // The sound the notification names, else the alert sound Settings plays as the
    // theme's own.
    QStringList names;
    const QString named = hints.value(QStringLiteral("sound-name")).toString();
    if (!named.isEmpty()) {
        names.append(named);
    }
    names << QStringLiteral("dialog-warning") << QStringLiteral("bell");
    for (const QString &name : std::as_const(names)) {
        for (const QString &each : std::as_const(chain)) {
            const QString folder = soundTheme(each);
            if (folder.isEmpty()) {
                continue;
            }
            for (const QString &kind : {QStringLiteral("oga"), QStringLiteral("ogg"), QStringLiteral("wav")}) {
                const QString path = QStringLiteral("%1/stereo/%2.%3").arg(folder, name, kind);
                if (QFile::exists(path)) {
                    QProcess::startDetached(QStringLiteral("pw-play"), {path});
                    return;
                }
            }
        }
    }
}

void Notifications::save()
{
    if (!m_keepList) {
        return;
    }
    QJsonArray list;
    for (const QVariant &each : std::as_const(m_delivered)) {
        QVariantMap notification = each.toMap();
        if (!notification.value(QStringLiteral("keep")).toBool()) {
            continue;
        }
        // What an app answers to does not outlive the shell.
        notification.remove(QStringLiteral("actions"));
        notification.remove(QStringLiteral("live"));
        notification.remove(QStringLiteral("id"));
        list.append(QJsonObject::fromVariantMap(notification));
    }
    const QString path = listPath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile file(path);
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.write(QJsonDocument(list).toJson(QJsonDocument::Compact));
    }
}

void Notifications::load()
{
    QFile file(listPath());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonArray list = QJsonDocument::fromJson(file.readAll()).array();
    for (const QJsonValue &each : list) {
        QVariantMap notification = each.toObject().toVariantMap();
        notification.insert(QStringLiteral("id"), m_next++);
        notification.insert(QStringLiteral("live"), false);
        notification.insert(QStringLiteral("actions"), QVariantList());
        notification.insert(QStringLiteral("hasDefault"), false);
        m_delivered.append(notification);
    }
}

#include "Notifications.moc"
