#include "SystemControls.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDateTime>
#include <QTimer>
#include <QVariantMap>

namespace
{
// KWin's night light, which keeps its settings in kwinrc's [NightColor]: Active, and Mode,
// which since Plasma 6.5 is Constant (always on) or DarkLight (from dusk to dawn, by the
// schedule knighttimed keeps in knighttimerc); the Automatic, Location and Times of
// earlier versions are no more, and KWin takes them for Constant. It tells how it stands
// over the bus: `running` while it is on at all, `daylight` while a schedule has it off.
const QString kwin = QStringLiteral("org.kde.KWin");
const QString nightPath = QStringLiteral("/org/kde/KWin/NightLight");
const QString nightInterface = QStringLiteral("org.kde.KWin.NightLight");
const auto nightWrite = KConfigBase::Persistent | KConfigBase::Notify;
// Turned on by hand while a schedule (or nothing) had it off, Night Shift stays on until
// the next morning, as the design reference's "Turn On Until Tomorrow": till then [NightColor] keeps
// WaveOSUntil, when it ends, and WaveOSFrom, what it goes back to ("schedule" or "off").
// Settings' Night Shift page writes the same.
const QString untilKey = QStringLiteral("WaveOSUntil");
const QString fromKey = QStringLiteral("WaveOSFrom");
// How often the shell looks whether that morning has come.
const int untilCheckTime = 60 * 1000;
// KWin is given a moment to take a change in before it is asked again how it stands.
const int nightSettleTime = 1500;
// KWin's effects, and the global shortcuts that work them.
const QString effectsPath = QStringLiteral("/Effects");
const QString effectsInterface = QStringLiteral("org.kde.kwin.Effects");
const QString shortcuts = QStringLiteral("org.kde.kglobalaccel");
const QString kwinShortcuts = QStringLiteral("/component/kwin");
const QString shortcutInterface = QStringLiteral("org.kde.kglobalaccel.Component");
// An effect loaded just now takes a moment to make its shortcuts.
const int effectLoadTime = 400;
// UPower's keyboard backlight.
const QString upower = QStringLiteral("org.freedesktop.UPower");
const QString keyboardPath = QStringLiteral("/org/freedesktop/UPower/KbdBacklight");
const QString keyboardInterface = QStringLiteral("org.freedesktop.UPower.KbdBacklight");
// The display manager's seat this session is on.
const QString displayManager = QStringLiteral("org.freedesktop.DisplayManager");

void invokeShortcut(const QString &name)
{
    QDBusMessage call = QDBusMessage::createMethodCall(shortcuts, kwinShortcuts, shortcutInterface, QStringLiteral("invokeShortcut"));
    call.setArguments({name});
    QDBusConnection::sessionBus().asyncCall(call);
}

// Loads one of KWin's effects (it does nothing if it is loaded already), then works its
// shortcut.
void withEffect(const QString &effect, const QString &shortcut)
{
    QDBusMessage load = QDBusMessage::createMethodCall(kwin, effectsPath, effectsInterface, QStringLiteral("loadEffect"));
    load.setArguments({effect});
    QDBusConnection::sessionBus().asyncCall(load);
    QTimer::singleShot(effectLoadTime, [shortcut] {
        invokeShortcut(shortcut);
    });
}
}

SystemControls::SystemControls(QObject *parent)
    : QObject(parent)
{
    QDBusConnection::sessionBus().connect(kwin, nightPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("PropertiesChanged"),
                                          this, SLOT(nightLightChanged(QString, QVariantMap, QStringList)));
    const QDBusConnectionInterface *system = QDBusConnection::systemBus().interface();
    m_loginWindow = !qEnvironmentVariable("XDG_SEAT_PATH").isEmpty() && system && system->isServiceRegistered(displayManager);
    refresh();

    // Night Shift turned on by hand goes back as it was in the morning.
    auto *untilCheck = new QTimer(this);
    untilCheck->setInterval(untilCheckTime);
    connect(untilCheck, &QTimer::timeout, this, &SystemControls::checkManual);
    untilCheck->start();
    checkManual();
}

void SystemControls::refresh()
{
    readNightLight();
    readKeyboardLight();
}

void SystemControls::readNightLight()
{
    QDBusMessage call = QDBusMessage::createMethodCall(kwin, nightPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("GetAll"));
    call.setArguments({nightInterface});
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        const QDBusPendingReply<QVariantMap> reply = *watcher;
        if (!reply.isError()) {
            nightLightChanged(nightInterface, reply.value(), {});
        }
    });
}

void SystemControls::nightLightChanged(const QString &interface, const QVariantMap &changed, const QStringList &)
{
    if (interface != nightInterface) {
        return;
    }
    const bool available = changed.value(QStringLiteral("available"), m_nightAvailable).toBool();
    const bool running = changed.value(QStringLiteral("running"), m_nightRunning).toBool();
    const bool inhibited = changed.value(QStringLiteral("inhibited"), m_nightInhibited).toBool();
    const bool daylight = changed.value(QStringLiteral("daylight"), m_nightDaylight).toBool();
    if (available != m_nightAvailable || running != m_nightRunning || inhibited != m_nightInhibited || daylight != m_nightDaylight) {
        m_nightAvailable = available;
        m_nightRunning = running;
        m_nightInhibited = inhibited;
        m_nightDaylight = daylight;
        Q_EMIT nightShiftChanged();
    }
}

bool SystemControls::nightShiftAvailable() const
{
    return m_nightAvailable;
}

bool SystemControls::nightShift() const
{
    // Warming the screen now: on, not held off, and not in a schedule's day.
    return m_nightRunning && !m_nightInhibited && !m_nightDaylight;
}

namespace
{
// The next morning: when knighttimerc's own schedule has the sun rise, else at six.
QDateTime nextMorning()
{
    const KSharedConfigPtr times = KSharedConfig::openConfig(QStringLiteral("knighttimerc"), KConfig::NoGlobals);
    const KConfigGroup general(times, QStringLiteral("General"));
    QTime rise(6, 0);
    if (general.readEntry("Source", QString()) == QLatin1String("Times")) {
        const QTime written = KConfigGroup(times, QStringLiteral("Times")).readEntry("SunriseStart", QTime(6, 0));
        if (written.isValid()) {
            rise = written;
        }
    }
    QDateTime morning(QDate::currentDate(), rise);
    if (morning <= QDateTime::currentDateTime()) {
        morning = morning.addDays(1);
    }
    return morning;
}
}

void SystemControls::endManual()
{
    KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration();
    KConfigGroup night(config, QStringLiteral("NightColor"));
    if (!night.hasKey(untilKey)) {
        return;
    }
    if (night.readEntry(fromKey, QString()) == QLatin1String("off")) {
        night.writeEntry("Active", false, nightWrite);
    } else {
        night.writeEntry("Mode", QStringLiteral("DarkLight"), nightWrite);
    }
    night.deleteEntry(untilKey, nightWrite);
    night.deleteEntry(fromKey, nightWrite);
    config->sync();
}

void SystemControls::checkManual()
{
    KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration();
    const KConfigGroup night(config, QStringLiteral("NightColor"));
    const QDateTime until = QDateTime::fromString(night.readEntry(untilKey, QString()), Qt::ISODate);
    if (until.isValid() && until <= QDateTime::currentDateTime()) {
        endManual();
        QTimer::singleShot(nightSettleTime, this, &SystemControls::readNightLight);
    }
}

void SystemControls::holdOff()
{
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(
        QDBusMessage::createMethodCall(kwin, nightPath, nightInterface, QStringLiteral("inhibit"))), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        const QDBusPendingReply<uint> reply = *watcher;
        if (!reply.isError()) {
            m_inhibitCookie = reply.value();
        }
    });
}

void SystemControls::setNightShift(bool on)
{
    if (on == nightShift()) {
        return;
    }
    KSharedConfigPtr config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration();
    KConfigGroup night(config, QStringLiteral("NightColor"));
    const bool active = night.readEntry("Active", false);
    const bool constant = night.readEntry("Mode", QStringLiteral("DarkLight")) == QLatin1String("Constant");
    if (on) {
        const bool heldOff = m_inhibitCookie != 0;
        if (heldOff) {
            // Held off by Control Center in the night of a schedule: let go.
            QDBusMessage call = QDBusMessage::createMethodCall(kwin, nightPath, nightInterface, QStringLiteral("uninhibit"));
            call.setArguments({m_inhibitCookie});
            QDBusConnection::sessionBus().asyncCall(call);
            m_inhibitCookie = 0;
        }
        if (!active || (!constant && !heldOff)) {
            // Off, or in a schedule's day: on until the next morning, then back as it was.
            night.writeEntry(fromKey, active ? QStringLiteral("schedule") : QStringLiteral("off"), nightWrite);
            night.writeEntry(untilKey, nextMorning().toString(Qt::ISODate), nightWrite);
            night.writeEntry("Active", true, nightWrite);
            night.writeEntry("Mode", QStringLiteral("Constant"), nightWrite);
            config->sync();
        }
    } else if (constant && night.hasKey(untilKey)) {
        // On by hand until the morning: back as it was now. Back to a schedule in its
        // night, it is held off as well.
        const bool toSchedule = night.readEntry(fromKey, QString()) != QLatin1String("off");
        endManual();
        if (toSchedule) {
            QTimer::singleShot(2 * nightSettleTime, this, [this] {
                if (nightShift()) {
                    holdOff();
                }
            });
        }
    } else if (constant) {
        // Always on: turned off.
        night.writeEntry("Active", false, nightWrite);
        config->sync();
    } else {
        // On by its schedule: held off until it is turned on again, or the shell ends.
        holdOff();
    }
    // Shown at once; KWin's word follows, and is asked for in case it says nothing.
    m_nightRunning = on;
    m_nightInhibited = false;
    m_nightDaylight = false;
    Q_EMIT nightShiftChanged();
    QTimer::singleShot(nightSettleTime, this, &SystemControls::readNightLight);
}

bool SystemControls::inverted() const
{
    return m_inverted;
}

bool SystemControls::zoomed() const
{
    return m_zoomed;
}

void SystemControls::setInverted(bool on)
{
    if (on == m_inverted) {
        return;
    }
    m_inverted = on;
    withEffect(QStringLiteral("invert"), QStringLiteral("Invert"));
    Q_EMIT effectsChanged();
}

void SystemControls::setZoomed(bool on)
{
    if (on == m_zoomed) {
        return;
    }
    m_zoomed = on;
    withEffect(QStringLiteral("zoom"), on ? QStringLiteral("view_zoom_in") : QStringLiteral("view_actual_size"));
    Q_EMIT effectsChanged();
}

void SystemControls::showDesktop()
{
    invokeShortcut(QStringLiteral("Show Desktop"));
}

// WaveOS's own Overview (windows/overview), loaded if it is not yet, then its
// shortcut worked, as ⌃↑ does.
void SystemControls::overview()
{
    withEffect(QStringLiteral("waveos_overview"), QStringLiteral("WaveOS Overview"));
}

bool SystemControls::loginWindowAvailable() const
{
    return m_loginWindow;
}

void SystemControls::loginWindow()
{
    if (!m_loginWindow) {
        return;
    }
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("/ScreenSaver"),
                                                                         QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("Lock")));
    QDBusConnection::systemBus().asyncCall(QDBusMessage::createMethodCall(displayManager, qEnvironmentVariable("XDG_SEAT_PATH"),
                                                                        QStringLiteral("org.freedesktop.DisplayManager.Seat"), QStringLiteral("SwitchToGreeter")));
}

void SystemControls::readKeyboardLight()
{
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(
        QDBusMessage::createMethodCall(upower, keyboardPath, keyboardInterface, QStringLiteral("GetMaxBrightness"))), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher] {
        watcher->deleteLater();
        const QDBusPendingReply<int> most = *watcher;
        // No lit keyboard: UPower has no backlight to give, and answers with an error.
        if (most.isError() || most.value() <= 0) {
            return;
        }
        auto *level = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(
            QDBusMessage::createMethodCall(upower, keyboardPath, keyboardInterface, QStringLiteral("GetBrightness"))), this);
        const int max = most.value();
        connect(level, &QDBusPendingCallWatcher::finished, this, [this, level, max] {
            level->deleteLater();
            const QDBusPendingReply<int> now = *level;
            m_keyboardMax = max;
            m_keyboardLevel = now.isError() ? 0 : now.value();
            Q_EMIT keyboardLightChanged();
        });
    });
}

bool SystemControls::keyboardLightAvailable() const
{
    return m_keyboardMax > 0;
}

qreal SystemControls::keyboardLight() const
{
    return m_keyboardMax > 0 ? qreal(m_keyboardLevel) / m_keyboardMax : 0;
}

void SystemControls::setKeyboardLight(qreal level)
{
    if (m_keyboardMax <= 0) {
        return;
    }
    const int wanted = qRound(qBound(0.0, level, 1.0) * m_keyboardMax);
    if (wanted == m_keyboardLevel) {
        return;
    }
    m_keyboardLevel = wanted;
    QDBusMessage call = QDBusMessage::createMethodCall(upower, keyboardPath, keyboardInterface, QStringLiteral("SetBrightness"));
    call.setArguments({wanted});
    QDBusConnection::systemBus().asyncCall(call);
    Q_EMIT keyboardLightChanged();
}
