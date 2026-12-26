/***************************************************************************
* Copyright (c) 2026 WaveOS contributors
*
* This program is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
***************************************************************************/

#ifndef NETWORKSTATUS_H
#define NETWORKSTATUS_H

#include <QObject>

namespace SDDM {
    // The connection NetworkManager is routing through.
    // Exposed to the login interface as `network`.
    class NetworkStatus : public QObject {
        Q_OBJECT
        Q_DISABLE_COPY(NetworkStatus)
        Q_PROPERTY(bool connected READ connected NOTIFY changed)
        // True for Wi-Fi, false for a cable or anything else.
        Q_PROPERTY(bool wireless READ wireless NOTIFY changed)
        // Wi-Fi signal, 0 to 100. Always 0 when not wireless.
        Q_PROPERTY(int strength READ strength NOTIFY changed)
    public:
        explicit NetworkStatus(QObject *parent = nullptr);

        bool connected() const;
        bool wireless() const;
        int strength() const;

    Q_SIGNALS:
        void changed();

    private Q_SLOTS:
        void refresh();

    private:
        int accessPointStrength(const QString &activeConnection) const;

        bool m_connected { false };
        bool m_wireless { false };
        int m_strength { 0 };
    };
}

#endif // NETWORKSTATUS_H
