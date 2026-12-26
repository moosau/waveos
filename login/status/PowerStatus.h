/***************************************************************************
* Copyright (c) 2026 WaveOS contributors
*
* This program is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
***************************************************************************/

#ifndef POWERSTATUS_H
#define POWERSTATUS_H

#include <QObject>

namespace SDDM {
    // The machine's battery, as UPower sums all batteries up into one.
    // Exposed to the login interface as `power`.
    class PowerStatus : public QObject {
        Q_OBJECT
        Q_DISABLE_COPY(PowerStatus)
        // False on a machine with no battery.
        Q_PROPERTY(bool present READ present NOTIFY changed)
        Q_PROPERTY(int percentage READ percentage NOTIFY changed)
        Q_PROPERTY(bool charging READ charging NOTIFY changed)
    public:
        explicit PowerStatus(QObject *parent = nullptr);

        bool present() const;
        int percentage() const;
        bool charging() const;

    Q_SIGNALS:
        void changed();

    private Q_SLOTS:
        void refresh();

    private:
        bool m_present { false };
        int m_percentage { 0 };
        bool m_charging { false };
    };
}

#endif // POWERSTATUS_H
