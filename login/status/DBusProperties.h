/***************************************************************************
* Copyright (c) 2026 WaveOS contributors
*
* This program is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
***************************************************************************/

#ifndef DBUSPROPERTIES_H
#define DBUSPROPERTIES_H

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QVariantMap>

namespace SDDM {
    // Reading and watching the properties of objects on the system bus.
    namespace DBusProperties {
        const QString Interface = QStringLiteral("org.freedesktop.DBus.Properties");
        // The greeter draws on this thread: a service that is slow or missing must not hold it.
        const int TimeoutMs = 500;

        // Every property of one interface, or nothing if the object does not answer.
        inline QVariantMap all(const QString &service, const QString &path, const QString &interface) {
            QDBusMessage call = QDBusMessage::createMethodCall(service, path, Interface, QStringLiteral("GetAll"));
            call << interface;
            const QDBusReply<QVariantMap> reply = QDBusConnection::systemBus().call(call, QDBus::Block, TimeoutMs);
            return reply.isValid() ? reply.value() : QVariantMap();
        }

        // Calls slot whenever any property of the object changes.
        inline bool watch(const QString &service, const QString &path, QObject *receiver, const char *slot) {
            return QDBusConnection::systemBus().connect(service, path, Interface, QStringLiteral("PropertiesChanged"), receiver, slot);
        }
    }
}

#endif // DBUSPROPERTIES_H
