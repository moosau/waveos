#pragma once

#include <QDBusConnection>
#include <QDBusMessage>
#include <QString>
#include <QVariantList>

// Plasma's audio shortcut service draws its own volume bubble in the middle of the
// screen whenever the sink volume changes, including when WaveOS changes it. WaveOS has its
// own volume control, so that service is not kept loaded.
inline void silenceKdeVolumeOsd()
{
    static bool done = false;
    if (done) {
        return;
    }
    done = true;

    const QString service = QStringLiteral("org.kde.kded6");
    const QString path = QStringLiteral("/kded");
    const QString interface = QStringLiteral("org.kde.kded6");
    const QString module = QStringLiteral("audioshortcutsservice");

    auto call = [&](const QString &method, const QVariantList &arguments) {
        QDBusMessage message = QDBusMessage::createMethodCall(service, path, interface, method);
        message.setArguments(arguments);
        QDBusConnection::sessionBus().call(message);
    };
    call(QStringLiteral("setModuleAutoloading"), {module, false});
    call(QStringLiteral("unloadModule"), {module});
}
