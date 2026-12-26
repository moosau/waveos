#include "Network.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QHash>
#include <QMap>
#include <QProcess>
#include <QRandomGenerator>
#include <QSet>
#include <QVariantMap>

#include <algorithm>
#include <functional>

namespace
{
// The system's tool for its network service. -t has it answer one thing a line, the
// parts of it with colons between them.
const QString tool = QStringLiteral("nmcli");
const QString terse = QStringLiteral("-t");
const QString fields = QStringLiteral("-f");
const QString get = QStringLiteral("-g");

const QString wifiKind = QStringLiteral("wifi");
const QString cableKind = QStringLiteral("ethernet");
const QString wifiProfile = QStringLiteral("802-11-wireless");
const QString connectedState = QStringLiteral("connected");
const QString hotspotProfile = QStringLiteral("Hotspot");

// How often what is shown is read again, in milliseconds, and how long joining a network
// is given, in seconds, before the tool gives up on it.
const int refreshInterval = 5000;
const QString joinTimeout = QStringLiteral("30");

// What the tool says when a join fails for want of the right password.
const QStringList passwordTrouble{
    QStringLiteral("Secrets were required"),
    QStringLiteral("802-11-wireless-security"),
    QStringLiteral("password"),
    QStringLiteral("No secrets"),
};

// A line of the tool's terse answer, as its parts. A colon or a backslash inside a part
// has a backslash before it.
QStringList parts(const QString &line)
{
    QStringList found;
    QString part;
    for (int i = 0; i < line.size(); ++i) {
        const QChar c = line.at(i);
        if (c == QLatin1Char('\\') && i + 1 < line.size()) {
            part.append(line.at(++i));
        } else if (c == QLatin1Char(':')) {
            found.append(part);
            part.clear();
        } else {
            part.append(c);
        }
    }
    found.append(part);
    return found;
}

// Runs the tool and hands what it said, and whether it succeeded, to `then`.
template<typename Then>
void ask(QObject *owner, const QStringList &arguments, Then then)
{
    auto *process = new QProcess(owner);
    QObject::connect(process, &QProcess::finished, owner, [process, then](int code, QProcess::ExitStatus status) {
        const bool worked = status == QProcess::NormalExit && code == 0;
        const QString said = QString::fromUtf8(worked ? process->readAllStandardOutput() : process->readAllStandardError()).trimmed();
        process->deleteLater();
        then(worked, said);
    });
    QObject::connect(process, &QProcess::errorOccurred, owner, [process, then](QProcess::ProcessError error) {
        // Only when it could not be started is nothing else going to be heard of it.
        if (error == QProcess::FailedToStart) {
            process->deleteLater();
            then(false, QString());
        }
    });
    process->start(tool, arguments);
}

QStringList lines(const QString &said)
{
    return said.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
}

QString randomPassword()
{
    static const char alphabet[] = "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    QString password;
    password.reserve(10);
    auto *rng = QRandomGenerator::global();
    for (int i = 0; i < 10; ++i) {
        password.append(QLatin1Char(alphabet[rng->bounded(int(sizeof(alphabet) - 1))]));
    }
    return password;
}

// Settings for a new connection, handed to the system's network service over D-Bus. A password
// given to a tool as an argument can be read by every account of the computer while the tool
// runs; over the service's own connection it goes only to the service, which keeps it.
QMap<QString, QVariantMap> wifiProfileSettings(const QString &name, const QString &password, bool hidden)
{
    QMap<QString, QVariantMap> settings;
    settings.insert(QStringLiteral("connection"), {
        {QStringLiteral("id"), name},
        {QStringLiteral("type"), QStringLiteral("802-11-wireless")},
        {QStringLiteral("autoconnect"), true},
    });
    QVariantMap wifi{
        {QStringLiteral("mode"), QStringLiteral("infrastructure")},
        {QStringLiteral("ssid"), name.toUtf8()},
    };
    if (hidden) {
        wifi.insert(QStringLiteral("hidden"), true);
    }
    settings.insert(QStringLiteral("802-11-wireless"), wifi);
    settings.insert(QStringLiteral("802-11-wireless-security"), {
        {QStringLiteral("key-mgmt"), QStringLiteral("wpa-psk")},
        {QStringLiteral("psk"), password},
    });
    settings.insert(QStringLiteral("ipv4"), {{QStringLiteral("method"), QStringLiteral("auto")}});
    settings.insert(QStringLiteral("ipv6"), {{QStringLiteral("method"), QStringLiteral("auto")}});
    return settings;
}

QMap<QString, QVariantMap> hotspotProfileSettings(const QString &interface, const QString &ssid, const QString &password)
{
    QMap<QString, QVariantMap> settings;
    QVariantMap connection{
        {QStringLiteral("id"), hotspotProfile},
        {QStringLiteral("type"), QStringLiteral("802-11-wireless")},
        {QStringLiteral("autoconnect"), false},
    };
    if (!interface.isEmpty()) {
        connection.insert(QStringLiteral("interface-name"), interface);
    }
    settings.insert(QStringLiteral("connection"), connection);
    settings.insert(QStringLiteral("802-11-wireless"), {
        {QStringLiteral("mode"), QStringLiteral("ap")},
        {QStringLiteral("ssid"), ssid.toUtf8()},
    });
    settings.insert(QStringLiteral("802-11-wireless-security"), {
        {QStringLiteral("key-mgmt"), QStringLiteral("wpa-psk")},
        {QStringLiteral("psk"), password},
    });
    settings.insert(QStringLiteral("ipv4"), {{QStringLiteral("method"), QStringLiteral("shared")}});
    settings.insert(QStringLiteral("ipv6"), {{QStringLiteral("method"), QStringLiteral("ignore")}});
    return settings;
}

// Adds a connection to the system's network service. `then` says whether it was made, with
// the service's reason when it was not.
void addProfile(QObject *owner, const QMap<QString, QVariantMap> &settings, const std::function<void(bool, const QString &)> &then)
{
    QDBusMessage call = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.NetworkManager"),
        QStringLiteral("/org/freedesktop/NetworkManager/Settings"),
        QStringLiteral("org.freedesktop.NetworkManager.Settings"),
        QStringLiteral("AddConnection"));
    call << QVariant::fromValue(settings);
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(call), owner);
    QObject::connect(watcher, &QDBusPendingCallWatcher::finished, owner, [watcher, then](QDBusPendingCallWatcher *self) {
        const QDBusMessage reply = self->reply();
        watcher->deleteLater();
        if (reply.type() != QDBusMessage::ReplyMessage) {
            then(false, reply.errorMessage().isEmpty() ? QStringLiteral("The connection could not be made") : reply.errorMessage());
            return;
        }
        then(true, QString());
    });
}
}

Network::Network(QObject *parent)
    : QObject(parent)
{
    m_refresh.setInterval(refreshInterval);
    connect(&m_refresh, &QTimer::timeout, this, &Network::read);
    m_refresh.start();
    read();
}

void Network::read()
{
    if (m_reading > 0) {
        return;
    }
    m_reading = 5;
    m_different = false;
    const auto answered = [this] {
        if (--m_reading == 0 && m_different) {
            Q_EMIT changed();
        }
    };

    // "enabled" or "disabled"
    ask(this, {terse, QStringLiteral("networking")}, [this, answered](bool worked, const QString &said) {
        const bool on = !worked || said == QStringLiteral("enabled");
        m_different = m_different || on != m_networkingOn;
        m_networkingOn = on;
        answered();
    });

    // "enabled" or "disabled"
    ask(this, {terse, fields, QStringLiteral("WIFI"), QStringLiteral("radio")}, [this, answered](bool worked, const QString &said) {
        const bool on = worked && said == QStringLiteral("enabled");
        m_different = m_different || on != m_wifiOn;
        m_wifiOn = on;
        answered();
    });

    // "wlp1s0:wifi:connected:Home"
    ask(this, {terse, fields, QStringLiteral("DEVICE,TYPE,STATE,CONNECTION"), QStringLiteral("device")}, [this, answered](bool, const QString &said) {
        QString wifiDevice;
        QString wifiName;
        bool wired = false;
        QString wiredName;
        bool hotspot = false;
        for (const QString &line : lines(said)) {
            const QStringList device = parts(line);
            if (device.size() < 4) {
                continue;
            }
            const bool connected = device.at(2) == connectedState;
            if (device.at(1) == wifiKind && wifiDevice.isEmpty()) {
                wifiDevice = device.at(0);
                if (connected) {
                    if (device.at(3) == hotspotProfile) {
                        hotspot = true;
                    } else {
                        wifiName = device.at(3);
                    }
                }
            } else if (device.at(1) == cableKind) {
                if (connected && !wired) {
                    wiredName = device.at(3);
                }
                wired = wired || connected;
            }
        }
        m_different = m_different || wifiDevice != m_wifiDevice || wifiName != m_wifiName || wired != m_wired || wiredName != m_wiredName || hotspot != m_hotspotOn;
        m_wifiPresent = !wifiDevice.isEmpty();
        m_wifiDevice = wifiDevice;
        m_wifiName = wifiName;
        m_wired = wired;
        m_wiredName = wiredName;
        m_hotspotOn = hotspot;
        if (!hotspot) {
            m_hotspotName.clear();
            m_hotspotPassword.clear();
        }
        answered();

        // Addresses of the connection that is up, if any.
        const QString active = hotspot ? hotspotProfile : wifiName;
        if (active.isEmpty() && !wired) {
            if (!m_address.isEmpty() || !m_gateway.isEmpty()) {
                m_address.clear();
                m_gateway.clear();
                m_different = true;
            }
            return;
        }
        const QString profile = !active.isEmpty() ? active : QString();
        if (profile.isEmpty()) {
            return;
        }
        ask(this, {terse, get, QStringLiteral("IP4.ADDRESS,IP4.GATEWAY"), QStringLiteral("connection"), QStringLiteral("show"), profile},
            [this](bool worked, const QString &said) {
                QString address;
                QString gateway;
                if (worked) {
                    const QStringList rows = lines(said);
                    if (!rows.isEmpty()) {
                        address = rows.at(0).section(QLatin1Char('/'), 0, 0);
                    }
                    if (rows.size() > 1) {
                        gateway = rows.at(1);
                    }
                }
                if (address != m_address || gateway != m_gateway) {
                    m_address = address;
                    m_gateway = gateway;
                    Q_EMIT changed();
                }
            });

        if (hotspot) {
            ask(this, {terse, get, QStringLiteral("802-11-wireless.ssid,802-11-wireless-security.psk"), QStringLiteral("connection"), QStringLiteral("show"), hotspotProfile},
                [this](bool worked, const QString &said) {
                    QString name = hotspotProfile;
                    QString password;
                    if (worked) {
                        const QStringList rows = lines(said);
                        if (!rows.isEmpty() && !rows.at(0).isEmpty()) {
                            name = rows.at(0);
                        }
                        if (rows.size() > 1) {
                            password = rows.at(1);
                        }
                    }
                    if (name != m_hotspotName || password != m_hotspotPassword) {
                        m_hotspotName = name;
                        m_hotspotPassword = password;
                        Q_EMIT changed();
                    }
                });
        }
    });

    // "Home:802-11-wireless"
    ask(this, {terse, fields, QStringLiteral("NAME,TYPE"), QStringLiteral("connection"), QStringLiteral("show")}, [this, answered](bool, const QString &said) {
        QStringList known;
        for (const QString &line : lines(said)) {
            const QStringList profile = parts(line);
            if (profile.size() >= 2 && profile.at(1) == wifiProfile && profile.at(0) != hotspotProfile) {
                known.append(profile.at(0));
            }
        }
        m_different = m_different || known != m_known;
        m_known = known;
        answered();
    });

    // "*:Home:72:WPA2", one line for every transmitter; a network may have several.
    ask(this, {terse, fields, QStringLiteral("IN-USE,SSID,SIGNAL,SECURITY"), QStringLiteral("device"), wifiKind, QStringLiteral("list"), QStringLiteral("--rescan"), QStringLiteral("no")},
        [this, answered](bool, const QString &said) {
            QHash<QString, QVariantMap> strongest;
            for (const QString &line : lines(said)) {
                const QStringList network = parts(line);
                if (network.size() < 4 || network.at(1).isEmpty()) {
                    continue;
                }
                const QString name = network.at(1);
                const int strength = network.at(2).toInt();
                const bool joined = network.at(0) == QStringLiteral("*");
                const QVariantMap seen = strongest.value(name);
                strongest.insert(name, QVariantMap{
                    {QStringLiteral("name"), name},
                    {QStringLiteral("strength"), qMax(strength, seen.value(QStringLiteral("strength")).toInt())},
                    {QStringLiteral("secure"), !network.at(3).isEmpty() && network.at(3) != QStringLiteral("--")},
                    {QStringLiteral("joined"), joined || seen.value(QStringLiteral("joined")).toBool()},
                });
            }
            QList<QVariantMap> sorted = strongest.values();
            std::sort(sorted.begin(), sorted.end(), [](const QVariantMap &a, const QVariantMap &b) {
                const bool aJoined = a.value(QStringLiteral("joined")).toBool();
                const bool bJoined = b.value(QStringLiteral("joined")).toBool();
                if (aJoined != bJoined) {
                    return aJoined;
                }
                const int aStrength = a.value(QStringLiteral("strength")).toInt();
                const int bStrength = b.value(QStringLiteral("strength")).toInt();
                return aStrength != bStrength ? aStrength > bStrength : a.value(QStringLiteral("name")).toString() < b.value(QStringLiteral("name")).toString();
            });
            QVariantList networks;
            for (const QVariantMap &network : std::as_const(sorted)) {
                networks.append(network);
            }
            m_different = m_different || networks != m_networks;
            m_networks = networks;
            answered();
        });
}

bool Network::networkingOn() const
{
    return m_networkingOn;
}

void Network::setNetworkingOn(bool on)
{
    if (on == m_networkingOn) {
        return;
    }
    m_networkingOn = on;
    if (!on) {
        m_wifiName.clear();
        m_networks.clear();
        m_hotspotOn = false;
    }
    Q_EMIT changed();
    tell({QStringLiteral("networking"), on ? QStringLiteral("on") : QStringLiteral("off")});
}

bool Network::wifiPresent() const
{
    return m_wifiPresent;
}

bool Network::wifiOn() const
{
    return m_wifiOn;
}

void Network::setWifiOn(bool on)
{
    if (on == m_wifiOn) {
        return;
    }
    // Shown at once; the next reading says what came of it.
    m_wifiOn = on;
    if (!on) {
        m_wifiName.clear();
        m_networks.clear();
        m_hotspotOn = false;
        m_hotspotName.clear();
        m_hotspotPassword.clear();
    }
    Q_EMIT changed();
    tell({QStringLiteral("radio"), wifiKind, on ? QStringLiteral("on") : QStringLiteral("off")});
}

QString Network::wifiName() const
{
    return m_wifiName;
}

bool Network::wired() const
{
    return m_wired;
}

QString Network::wiredName() const
{
    return m_wiredName;
}

QString Network::address() const
{
    return m_address;
}

QString Network::gateway() const
{
    return m_gateway;
}

bool Network::hotspotOn() const
{
    return m_hotspotOn;
}

void Network::setHotspotOn(bool on)
{
    if (on == m_hotspotOn || m_wifiDevice.isEmpty()) {
        return;
    }
    if (!on) {
        m_hotspotOn = false;
        Q_EMIT changed();
        tell({QStringLiteral("connection"), QStringLiteral("down"), hotspotProfile});
        return;
    }
    if (!m_wifiOn) {
        setWifiOn(true);
    }
    const QString password = randomPassword();
    m_hotspotOn = true;
    m_hotspotName = QStringLiteral("WaveOS");
    m_hotspotPassword = password;
    Q_EMIT changed();
    // The old hotspot's profile goes first, then one with this password is made over D-Bus
    // and brought up without the password on any command line.
    ask(this, {QStringLiteral("connection"), QStringLiteral("delete"), QStringLiteral("id"), hotspotProfile}, [this, password](bool, const QString &) {
        addProfile(this, hotspotProfileSettings(m_wifiDevice, QStringLiteral("WaveOS"), password), [this](bool worked, const QString &) {
            if (!worked) {
                m_hotspotOn = false;
                m_hotspotName.clear();
                m_hotspotPassword.clear();
                Q_EMIT changed();
                return;
            }
            tell({QStringLiteral("connection"), QStringLiteral("up"), QStringLiteral("id"), hotspotProfile});
        });
    });
}

QString Network::hotspotName() const
{
    return m_hotspotName;
}

QString Network::hotspotPassword() const
{
    return m_hotspotPassword;
}

QVariantList Network::networks() const
{
    // Whether a network's password is kept is known apart from the list of them.
    // Networks kept but not in reach follow, so the menu can show them under the rest.
    QVariantList networks;
    QSet<QString> inReach;
    for (const QVariant &entry : m_networks) {
        QVariantMap network = entry.toMap();
        const QString name = network.value(QStringLiteral("name")).toString();
        inReach.insert(name);
        network.insert(QStringLiteral("known"), m_known.contains(name));
        network.insert(QStringLiteral("away"), false);
        networks.append(network);
    }
    for (const QString &name : m_known) {
        if (inReach.contains(name) || name == m_wifiName) {
            continue;
        }
        networks.append(QVariantMap{
            {QStringLiteral("name"), name},
            {QStringLiteral("strength"), 0},
            {QStringLiteral("secure"), true},
            {QStringLiteral("known"), true},
            {QStringLiteral("joined"), false},
            {QStringLiteral("away"), true},
        });
    }
    return networks;
}

QVariantList Network::savedAway() const
{
    QSet<QString> inReach;
    for (const QVariant &entry : m_networks) {
        inReach.insert(entry.toMap().value(QStringLiteral("name")).toString());
    }
    QVariantList away;
    for (const QString &name : m_known) {
        if (inReach.contains(name) || name == m_wifiName) {
            continue;
        }
        away.append(QVariantMap{
            {QStringLiteral("name"), name},
            {QStringLiteral("strength"), 0},
            {QStringLiteral("secure"), true},
            {QStringLiteral("known"), true},
            {QStringLiteral("joined"), false},
            {QStringLiteral("away"), true},
        });
    }
    return away;
}

QString Network::joining() const
{
    return m_joining;
}

QString Network::strengthIcon(int strength)
{
    return strength >= 75 ? QStringLiteral("network-wireless-signal-excellent-symbolic")
        : strength >= 50 ? QStringLiteral("network-wireless-signal-good-symbolic")
        : strength >= 25 ? QStringLiteral("network-wireless-signal-ok-symbolic")
        : strength > 0 ? QStringLiteral("network-wireless-signal-weak-symbolic")
        : QStringLiteral("network-wireless-symbolic");
}

QString Network::icon() const
{
    if (m_hotspotOn) {
        return QStringLiteral("network-wireless-hotspot-symbolic");
    }
    if (!m_networkingOn) {
        return QStringLiteral("network-offline-symbolic");
    }
    if (!m_wifiName.isEmpty()) {
        for (const QVariant &entry : m_networks) {
            const QVariantMap network = entry.toMap();
            if (network.value(QStringLiteral("joined")).toBool()) {
                return strengthIcon(network.value(QStringLiteral("strength")).toInt());
            }
        }
        return strengthIcon(100);
    }
    if (m_wired) {
        return QStringLiteral("network-wired-symbolic");
    }
    if (!m_wifiPresent) {
        return QStringLiteral("network-offline-symbolic");
    }
    return m_wifiOn ? QStringLiteral("network-wireless-signal-none-symbolic") : QStringLiteral("network-wireless-disabled-symbolic");
}

void Network::tell(const QStringList &arguments)
{
    ask(this, arguments, [this](bool, const QString &) {
        read();
    });
}

void Network::search()
{
    if (m_wifiOn && m_networkingOn) {
        tell({QStringLiteral("device"), wifiKind, QStringLiteral("rescan")});
    }
}

void Network::endedJoin(const QString &name, bool asKept, bool worked, const QString &said)
{
    m_joining.clear();
    Q_EMIT changed();
    if (worked) {
        Q_EMIT joined(name);
        read();
        return;
    }
    bool passwordWanted = false;
    for (const QString &sign : passwordTrouble) {
        passwordWanted = passwordWanted || said.contains(sign, Qt::CaseInsensitive);
    }
    // A join that failed leaves the network kept with the password it was tried
    // with, which would be tried again without asking.
    if (asKept) {
        read();
    } else {
        tell({QStringLiteral("connection"), QStringLiteral("delete"), QStringLiteral("id"), name});
    }
    Q_EMIT joinFailed(name, passwordWanted, said);
}

void Network::startJoin(const QString &name, const QStringList &arguments, bool asKept)
{
    m_joining = name;
    Q_EMIT changed();
    ask(this, arguments, [this, name, asKept](bool worked, const QString &said) {
        endedJoin(name, asKept, worked, said);
    });
}

// Joins with a password: the connection is made over D-Bus with the password in its settings,
// then brought up by the tool, which has no secret of its own on its command line.
void Network::joinWithPassword(const QString &name, const QString &password, bool hidden)
{
    m_joining = name;
    Q_EMIT changed();
    const auto make = [this, name, password, hidden] {
        addProfile(this, wifiProfileSettings(name, password, hidden), [this, name](bool worked, const QString &said) {
            if (!worked) {
                endedJoin(name, false, false, said);
                return;
            }
            ask(this, {QStringLiteral("-w"), joinTimeout, QStringLiteral("connection"), QStringLiteral("up"), QStringLiteral("id"), name},
                [this, name](bool worked, const QString &said) {
                    endedJoin(name, false, worked, said);
                });
        });
    };
    if (m_known.contains(name)) {
        // A new password for a network that is kept: the old one goes first.
        ask(this, {QStringLiteral("connection"), QStringLiteral("delete"), QStringLiteral("id"), name}, [make](bool, const QString &) {
            make();
        });
    } else {
        make();
    }
}

void Network::join(const QString &name, const QString &password)
{
    if (name.isEmpty() || !m_joining.isEmpty()) {
        return;
    }
    if (!password.isEmpty()) {
        joinWithPassword(name, password, false);
        return;
    }
    // With the password it is kept with, if it is kept and no other is given.
    const bool asKept = m_known.contains(name);
    QStringList arguments{QStringLiteral("-w"), joinTimeout};
    if (asKept) {
        arguments += {QStringLiteral("connection"), QStringLiteral("up"), QStringLiteral("id"), name};
    } else {
        arguments += {QStringLiteral("device"), wifiKind, QStringLiteral("connect"), name};
    }
    startJoin(name, arguments, asKept);
}

void Network::joinHidden(const QString &name, const QString &password)
{
    if (name.isEmpty() || !m_joining.isEmpty()) {
        return;
    }
    if (!password.isEmpty()) {
        joinWithPassword(name, password, true);
        return;
    }
    QStringList arguments{QStringLiteral("-w"), joinTimeout, QStringLiteral("device"), wifiKind, QStringLiteral("connect"), name, QStringLiteral("hidden"), QStringLiteral("yes")};
    if (m_known.contains(name)) {
        ask(this, {QStringLiteral("connection"), QStringLiteral("delete"), QStringLiteral("id"), name}, [this, name, arguments](bool, const QString &) {
            startJoin(name, arguments, false);
        });
    } else {
        startJoin(name, arguments, false);
    }
}

void Network::leave()
{
    if (!m_wifiDevice.isEmpty()) {
        tell({QStringLiteral("device"), QStringLiteral("disconnect"), m_wifiDevice});
    }
}

void Network::forget(const QString &name)
{
    tell({QStringLiteral("connection"), QStringLiteral("delete"), QStringLiteral("id"), name});
}
