/***************************************************************************
* Copyright (c) 2026 WaveOS contributors
*
* This program is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
***************************************************************************/

#include "PowerStatus.h"

#include "DBusProperties.h"

namespace SDDM {
    static const QString Service = QStringLiteral("org.freedesktop.UPower");
    static const QString DisplayDevice = QStringLiteral("/org/freedesktop/UPower/devices/DisplayDevice");
    static const QString DeviceInterface = QStringLiteral("org.freedesktop.UPower.Device");

    // org.freedesktop.UPower.Device: Type and State.
    static const uint TypeBattery = 2;
    static const uint StateCharging = 1;
    static const uint StatePendingCharge = 5;

    PowerStatus::PowerStatus(QObject *parent)
        : QObject(parent) {
        DBusProperties::watch(Service, DisplayDevice, this, SLOT(refresh()));
        refresh();
    }

    bool PowerStatus::present() const {
        return m_present;
    }

    int PowerStatus::percentage() const {
        return m_percentage;
    }

    bool PowerStatus::charging() const {
        return m_charging;
    }

    void PowerStatus::refresh() {
        const QVariantMap device = DBusProperties::all(Service, DisplayDevice, DeviceInterface);
        const uint state = device.value(QStringLiteral("State")).toUInt();

        const bool present = device.value(QStringLiteral("IsPresent")).toBool()
                && device.value(QStringLiteral("Type")).toUInt() == TypeBattery;
        const int percentage = qRound(device.value(QStringLiteral("Percentage")).toDouble());
        const bool charging = state == StateCharging || state == StatePendingCharge;

        if (present == m_present && percentage == m_percentage && charging == m_charging)
            return;

        m_present = present;
        m_percentage = percentage;
        m_charging = charging;
        Q_EMIT changed();
    }
}
