/***************************************************************************
* Copyright (c) 2026 WaveOS contributors
*
* This program is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
***************************************************************************/

#include "NetworkStatus.h"

#include "DBusProperties.h"

#include <QDBusArgument>
#include <QDBusObjectPath>
#include <QTimer>

namespace SDDM {
    static const QString Service = QStringLiteral("org.freedesktop.NetworkManager");
    static const QString Manager = QStringLiteral("/org/freedesktop/NetworkManager");
    static const QString ManagerInterface = QStringLiteral("org.freedesktop.NetworkManager");
    static const QString ActiveInterface = QStringLiteral("org.freedesktop.NetworkManager.Connection.Active");
    static const QString WirelessInterface = QStringLiteral("org.freedesktop.NetworkManager.Device.Wireless");
    static const QString AccessPointInterface = QStringLiteral("org.freedesktop.NetworkManager.AccessPoint");

    static const QString WirelessType = QStringLiteral("802-11-wireless");
    // NMState: anything from "connected, local only" upwards.
    static const uint StateConnectedLocal = 50;
    // Signal strength changes without the manager object saying so.
    static const int StrengthPollMs = 10000;

    NetworkStatus::NetworkStatus(QObject *parent)
        : QObject(parent) {
        DBusProperties::watch(Service, Manager, this, SLOT(refresh()));

        QTimer *poll = new QTimer(this);
        poll->setInterval(StrengthPollMs);
        connect(poll, &QTimer::timeout, this, &NetworkStatus::refresh);
        poll->start();

        refresh();
    }

    bool NetworkStatus::connected() const {
        return m_connected;
    }

    bool NetworkStatus::wireless() const {
        return m_wireless;
    }

    int NetworkStatus::strength() const {
        return m_strength;
    }

    void NetworkStatus::refresh() {
        const QVariantMap manager = DBusProperties::all(Service, Manager, ManagerInterface);

        const bool connected = manager.value(QStringLiteral("State")).toUInt() >= StateConnectedLocal;
        const bool wireless = connected && manager.value(QStringLiteral("PrimaryConnectionType")).toString() == WirelessType;
        const int strength = wireless
                ? accessPointStrength(manager.value(QStringLiteral("PrimaryConnection")).value<QDBusObjectPath>().path())
                : 0;

        if (connected == m_connected && wireless == m_wireless && strength == m_strength)
            return;

        m_connected = connected;
        m_wireless = wireless;
        m_strength = strength;
        Q_EMIT changed();
    }

    // Active connection -> its device -> the access point that device is on -> strength.
    int NetworkStatus::accessPointStrength(const QString &activeConnection) const {
        const QVariantMap active = DBusProperties::all(Service, activeConnection, ActiveInterface);
        const auto devices = qdbus_cast<QList<QDBusObjectPath>>(active.value(QStringLiteral("Devices")));
        if (devices.isEmpty())
            return 0;

        const QVariantMap device = DBusProperties::all(Service, devices.first().path(), WirelessInterface);
        const QString accessPoint = device.value(QStringLiteral("ActiveAccessPoint")).value<QDBusObjectPath>().path();
        return DBusProperties::all(Service, accessPoint, AccessPointInterface).value(QStringLiteral("Strength")).toInt();
    }
}
