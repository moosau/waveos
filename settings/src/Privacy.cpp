#include "Privacy.h"

#include <KService>

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusVariant>
#include <QDateTime>
#include <QFile>
#include <QProcess>
#include <QVariantMap>

namespace
{
const QString store = QStringLiteral("org.freedesktop.impl.portal.PermissionStore");
const QString storePath = QStringLiteral("/org/freedesktop/impl/portal/PermissionStore");
using Permissions = QMap<QString, QStringList>;

// The kinds the portal asks about, as WaveOS names them, and where it keeps each answer
// (its table and the entry in it).
struct Kind {
    const char *key;
    const char *title;
    const char *table;
    const char *id;
};
const QList<Kind> &kindList()
{
    static const QList<Kind> list = {
        {"location", "Location Services", "location", "location"},
        {"camera", "Camera", "devices", "camera"},
        {"screen", "Screen & System Audio Recording", "screenshot", "screenshot"},
        {"background", "Background Activity", "background", "background"},
    };
    return list;
}

QDBusMessage call(const QString &method, const QVariantList &arguments)
{
    QDBusMessage message = QDBusMessage::createMethodCall(store, storePath, store, method);
    message.setArguments(arguments);
    return QDBusConnection::sessionBus().call(message, QDBus::Block, 2000);
}

// The geoclue settings that switch every source of the location off.
const QString locationOff = QStringLiteral("/etc/geoclue/conf.d/90-waveos-location-off.conf");
}

Privacy::Privacy(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<Permissions>();
    refresh();
}

QVariantList Privacy::kinds() const
{
    return m_kinds;
}

bool Privacy::locationOn() const
{
    return m_locationOn;
}

bool Privacy::diskEncrypted() const
{
    // The device the system is mounted from and those it sits on: one of them is a
    // dm-crypt mapping when the disk is encrypted.
    QProcess source;
    source.start(QStringLiteral("findmnt"), {QStringLiteral("-no"), QStringLiteral("SOURCE"), QStringLiteral("/")});
    if (!source.waitForFinished(2000)) {
        return false;
    }
    const QString device = QString::fromUtf8(source.readAllStandardOutput()).trimmed();
    QProcess types;
    types.start(QStringLiteral("lsblk"), {QStringLiteral("-s"), QStringLiteral("-no"), QStringLiteral("TYPE"), device});
    if (!types.waitForFinished(2000)) {
        return false;
    }
    return QString::fromUtf8(types.readAllStandardOutput()).split(QLatin1Char('\n')).contains(QStringLiteral("crypt"));
}

void Privacy::refresh()
{
    m_locationOn = !QFile::exists(locationOff);
    QVariantList list;
    for (const Kind &kind : kindList()) {
        QVariantList apps;
        const QDBusMessage reply = call(QStringLiteral("Lookup"), {QString::fromLatin1(kind.table), QString::fromLatin1(kind.id)});
        if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
            const Permissions permissions = qdbus_cast<Permissions>(reply.arguments().constFirst());
            for (auto it = permissions.cbegin(); it != permissions.cend(); ++it) {
                const QString app = it.key();
                const QString answer = it.value().value(0);
                const bool allowed = kind.key == QLatin1String("location") ? answer != QLatin1String("NONE") : answer == QLatin1String("yes");
                // The app by the name it gives itself; one with no desktop file by its id.
                KService::Ptr service = KService::serviceByDesktopName(app);
                apps.append(QVariantMap{
                    {QStringLiteral("app"), app},
                    {QStringLiteral("name"), service ? service->name() : (app.isEmpty() ? QStringLiteral("Other apps") : app)},
                    {QStringLiteral("icon"), service ? service->icon() : QStringLiteral("application-x-executable")},
                    {QStringLiteral("allowed"), allowed},
                });
            }
        }
        list.append(QVariantMap{
            {QStringLiteral("key"), QString::fromLatin1(kind.key)},
            {QStringLiteral("title"), QString::fromLatin1(kind.title)},
            {QStringLiteral("apps"), apps},
        });
    }
    m_kinds = list;
    Q_EMIT changed();
}

void Privacy::setAllowed(const QString &kindKey, const QString &app, bool allowed)
{
    for (const Kind &kind : kindList()) {
        if (kindKey != QLatin1String(kind.key)) {
            continue;
        }
        // The location's answer is how exactly the app may know it, and since when.
        const QStringList answer = kindKey == QLatin1String("location")
            ? QStringList{allowed ? QStringLiteral("EXACT") : QStringLiteral("NONE"), QString::number(QDateTime::currentSecsSinceEpoch())}
            : QStringList{allowed ? QStringLiteral("yes") : QStringLiteral("no")};
        call(QStringLiteral("SetPermission"), {QString::fromLatin1(kind.table), true, QString::fromLatin1(kind.id), app, answer});
    }
    refresh();
}

void Privacy::setLocationOn(bool on)
{
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process] {
        process->deleteLater();
        refresh();
    });
    process->start(QStringLiteral("pkexec"), {QStringLiteral("/usr/libexec/waveos-location"), on ? QStringLiteral("on") : QStringLiteral("off")});
}
