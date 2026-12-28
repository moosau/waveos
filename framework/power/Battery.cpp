#include "Battery.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDateTime>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QFileInfo>
#include <QProcess>
#include <QSettings>
#include <QTimer>
#include <QVariantMap>

namespace
{
const QString upower = QStringLiteral("org.freedesktop.UPower");
const QString displayPath = QStringLiteral("/org/freedesktop/UPower/devices/DisplayDevice");
const QString deviceIface = QStringLiteral("org.freedesktop.UPower.Device");
const QString settingsGroup = QStringLiteral("Battery");
const int refreshInterval = 15000;

// UPower device state: 1 charging, 2 discharging, 4 fully charged, …
QString stateLabel(uint state, bool charging)
{
    switch (state) {
    case 1:
        return QStringLiteral("Charging");
    case 2:
        return QStringLiteral("On battery");
    case 3:
        return QStringLiteral("Empty");
    case 4:
        return QStringLiteral("Charged");
    case 5:
        return QStringLiteral("Pending charge");
    case 6:
        return QStringLiteral("Pending discharge");
    default:
        return charging ? QStringLiteral("Charging") : QStringLiteral("Battery");
    }
}

QString formatSeconds(qlonglong seconds)
{
    if (seconds <= 0) {
        return {};
    }
    const int hours = int(seconds / 3600);
    const int minutes = int((seconds % 3600) / 60);
    if (hours > 0) {
        return QStringLiteral("%1 hr %2 min").arg(hours).arg(minutes);
    }
    return QStringLiteral("%1 min").arg(minutes);
}
}

Battery::Battery(QObject *parent)
    : QObject(parent)
{
    QSettings settings(QStringLiteral("waveos"), QStringLiteral("shell"));
    m_showPercent = settings.value(settingsGroup + QStringLiteral("/showPercent"), true).toBool();
    m_lowPowerMode = settings.value(settingsGroup + QStringLiteral("/lowPowerMode"), QStringLiteral("never")).toString();
    // Settings writes the same file from its own Battery; the folder is watched, as the
    // file is replaced whole when it is written.
    const QString file = settings.fileName();
    m_choices.addPath(QFileInfo(file).absolutePath());
    connect(&m_choices, &QFileSystemWatcher::directoryChanged, this, &Battery::readChoices);
    m_refresh.setInterval(refreshInterval);
    connect(&m_refresh, &QTimer::timeout, this, &Battery::read);
    m_refresh.start();
    read();
}

void Battery::read()
{
    bool present = false;
    int percent = 0;
    bool charging = false;
    bool onBattery = false;
    qlonglong seconds = 0;
    uint state = 0;

    QDBusInterface props(upower, displayPath, QStringLiteral("org.freedesktop.DBus.Properties"), QDBusConnection::systemBus());
    QDBusReply<QVariantMap> device = props.call(QStringLiteral("GetAll"), deviceIface);
    if (device.isValid()) {
        const QVariantMap raw = device.value();
        present = raw.value(QStringLiteral("IsPresent")).toBool();
        percent = qRound(raw.value(QStringLiteral("Percentage")).toDouble());
        state = raw.value(QStringLiteral("State")).toUInt();
        charging = state == 1 || state == 5;
        onBattery = state == 2 || state == 3 || state == 6;
        seconds = charging ? raw.value(QStringLiteral("TimeToFull")).toLongLong()
                           : raw.value(QStringLiteral("TimeToEmpty")).toLongLong();
    }

    // The battery itself, the first of UPower's devices that is one (Type 2) and powers the
    // computer: its health, and the history Settings charts.
    QString batteryPath;
    int capacity = 0;
    if (present) {
        QDBusInterface manager(upower, QStringLiteral("/org/freedesktop/UPower"), upower, QDBusConnection::systemBus());
        const QDBusReply<QList<QDBusObjectPath>> devices = manager.call(QStringLiteral("EnumerateDevices"));
        if (devices.isValid()) {
            for (const QDBusObjectPath &path : devices.value()) {
                QDBusInterface each(upower, path.path(), deviceIface, QDBusConnection::systemBus());
                if (each.property("Type").toUInt() == 2 && each.property("PowerSupply").toBool()) {
                    batteryPath = path.path();
                    capacity = qRound(each.property("Capacity").toDouble());
                    break;
                }
            }
        }
    }

    QString profile;
    QStringList profiles;
    QProcess active;
    active.start(QStringLiteral("powerprofilesctl"), {QStringLiteral("get")});
    if (active.waitForFinished(2000) && active.exitCode() == 0) {
        profile = QString::fromUtf8(active.readAllStandardOutput()).trimmed();
    }
    QProcess listed;
    listed.start(QStringLiteral("powerprofilesctl"), {QStringLiteral("list")});
    if (listed.waitForFinished(2000) && listed.exitCode() == 0) {
        for (const QString &line : QString::fromUtf8(listed.readAllStandardOutput()).split(QLatin1Char('\n'))) {
            // "  power-saver:" or "* balanced:"
            const QString trimmed = line.trimmed();
            if (trimmed.endsWith(QLatin1Char(':'))) {
                QString name = trimmed.left(trimmed.size() - 1);
                if (name.startsWith(QLatin1Char('*'))) {
                    name = name.mid(1).trimmed();
                }
                if (!name.isEmpty()) {
                    profiles.append(name);
                }
            }
        }
    }
    if (profiles.isEmpty()) {
        profiles = {QStringLiteral("power-saver"), QStringLiteral("balanced"), QStringLiteral("performance")};
    }

    if (present == m_present && percent == m_percent && charging == m_charging && onBattery == m_onBattery
        && seconds == m_seconds && profile == m_profile && profiles == m_profiles
        && capacity == m_capacity && batteryPath == m_batteryPath) {
        return;
    }
    m_capacity = capacity;
    m_batteryPath = batteryPath;
    const bool sourceChanged = present && onBattery != m_onBattery;
    m_present = present;
    m_percent = percent;
    m_charging = charging;
    m_onBattery = onBattery;
    m_seconds = seconds;
    m_profile = profile;
    m_profiles = profiles;
    Q_EMIT changed();
    if (sourceChanged) {
        applyLowPower();
    }
}

QString Battery::lowPowerMode() const
{
    return m_lowPowerMode;
}

void Battery::setLowPowerMode(const QString &mode)
{
    if (mode == m_lowPowerMode) {
        return;
    }
    m_lowPowerMode = mode;
    QSettings settings(QStringLiteral("waveos"), QStringLiteral("shell"));
    settings.setValue(settingsGroup + QStringLiteral("/lowPowerMode"), mode);
    m_appliedOnBattery = -1;
    applyLowPower(true);
    Q_EMIT changed();
}

// Low Power while the mode says so for the power source now, and back to balanced when it
// stops; another choice made meanwhile (the Control Center's) stands until the source
// changes again, and with Never it stands (only choosing Never itself ends Low Power).
void Battery::applyLowPower(bool chosen)
{
    // Settings and the shell each run one: the mode chosen in either is read afresh.
    QSettings settings(QStringLiteral("waveos"), QStringLiteral("shell"));
    m_lowPowerMode = settings.value(settingsGroup + QStringLiteral("/lowPowerMode"), QStringLiteral("never")).toString();
    if (m_appliedOnBattery == int(m_onBattery) || !m_profiles.contains(QStringLiteral("power-saver"))) {
        return;
    }
    m_appliedOnBattery = int(m_onBattery);
    const bool low = m_lowPowerMode == QLatin1String("always")
        || (m_lowPowerMode == QLatin1String("battery") && m_present && m_onBattery)
        || (m_lowPowerMode == QLatin1String("adapter") && (!m_present || !m_onBattery));
    if (low) {
        setProfile(QStringLiteral("power-saver"));
    } else if (m_profile == QLatin1String("power-saver") && (chosen || m_lowPowerMode != QLatin1String("never"))) {
        setProfile(QStringLiteral("balanced"));
    }
}

bool Battery::present() const
{
    return m_present;
}

int Battery::percent() const
{
    return m_percent;
}

bool Battery::charging() const
{
    return m_charging;
}

bool Battery::onBattery() const
{
    return m_onBattery;
}

QString Battery::stateText() const
{
    if (!m_present) {
        return QStringLiteral("Power Adapter");
    }
    return stateLabel(m_charging ? 1u : (m_onBattery ? 2u : 4u), m_charging);
}

QString Battery::timeText() const
{
    const QString time = formatSeconds(m_seconds);
    if (time.isEmpty()) {
        return {};
    }
    return m_charging ? (time + QStringLiteral(" until full")) : (time + QStringLiteral(" remaining"));
}

QString Battery::profile() const
{
    return m_profile;
}

void Battery::setProfile(const QString &profile)
{
    if (profile.isEmpty() || profile == m_profile) {
        return;
    }
    QProcess::startDetached(QStringLiteral("powerprofilesctl"), {QStringLiteral("set"), profile});
    m_profile = profile;
    Q_EMIT changed();
    QTimer::singleShot(400, this, &Battery::read);
}

QStringList Battery::profiles() const
{
    return m_profiles;
}

bool Battery::showPercent() const
{
    return m_showPercent;
}

void Battery::setShowPercent(bool show)
{
    if (show == m_showPercent) {
        return;
    }
    m_showPercent = show;
    QSettings settings(QStringLiteral("waveos"), QStringLiteral("shell"));
    settings.setValue(settingsGroup + QStringLiteral("/showPercent"), show);
    Q_EMIT changed();
}

QString Battery::icon() const
{
    if (!m_present) {
        return QStringLiteral("ac-adapter-symbolic");
    }
    if (m_charging) {
        return m_percent >= 90 ? QStringLiteral("battery-full-charging-symbolic")
            : m_percent >= 50 ? QStringLiteral("battery-good-charging-symbolic")
            : m_percent >= 20 ? QStringLiteral("battery-low-charging-symbolic")
            : QStringLiteral("battery-caution-charging-symbolic");
    }
    return m_percent >= 90 ? QStringLiteral("battery-full-symbolic")
        : m_percent >= 50 ? QStringLiteral("battery-good-symbolic")
        : m_percent >= 20 ? QStringLiteral("battery-low-symbolic")
        : QStringLiteral("battery-caution-symbolic");
}

int Battery::capacity() const
{
    return m_capacity;
}

QVariantList Battery::history(int hours) const
{
    QVariantList points;
    if (m_batteryPath.isEmpty() || hours <= 0) {
        return points;
    }
    // GetHistory("charge", how far back in seconds, how many points at most) gives
    // a(udu): when, the percentage, and UPower's state then, newest first.
    QDBusMessage call = QDBusMessage::createMethodCall(upower, m_batteryPath, deviceIface, QStringLiteral("GetHistory"));
    call << QStringLiteral("charge") << uint(hours * 3600) << uint(hours * 12);
    const QDBusMessage reply = QDBusConnection::systemBus().call(call, QDBus::Block, 2000);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
        return points;
    }
    const QDBusArgument list = reply.arguments().constFirst().value<QDBusArgument>();
    const qint64 since = QDateTime::currentSecsSinceEpoch() - qint64(hours) * 3600;
    list.beginArray();
    while (!list.atEnd()) {
        uint time = 0;
        double value = 0;
        uint state = 0;
        list.beginStructure();
        list >> time >> value >> state;
        list.endStructure();
        if (time == 0 || qint64(time) < since) {
            continue;
        }
        points.prepend(QVariantMap{{QStringLiteral("time"), qint64(time)},
                                   {QStringLiteral("percent"), value},
                                   {QStringLiteral("charging"), state == 1 || state == 5}});
    }
    list.endArray();
    return points;
}

void Battery::readChoices()
{
    QSettings settings(QStringLiteral("waveos"), QStringLiteral("shell"));
    const bool showPercent = settings.value(settingsGroup + QStringLiteral("/showPercent"), true).toBool();
    const QString mode = settings.value(settingsGroup + QStringLiteral("/lowPowerMode"), QStringLiteral("never")).toString();
    if (showPercent == m_showPercent && mode == m_lowPowerMode) {
        return;
    }
    m_showPercent = showPercent;
    if (mode != m_lowPowerMode) {
        m_lowPowerMode = mode;
        m_appliedOnBattery = -1;
        applyLowPower(true);
    }
    Q_EMIT changed();
}
