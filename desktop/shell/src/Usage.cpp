#include "Usage.h"

#include "FrontWindow.h"

#include <KService>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusPendingCallWatcher>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QSaveFile>
#include <QStandardPaths>

namespace
{
const int minute = 60 * 1000;
const int keptDays = 31;
}

Usage::Usage(FrontWindow *front, QObject *parent)
    : QObject(parent)
    , m_front(front)
{
    QFile saved(file());
    if (saved.open(QIODevice::ReadOnly)) {
        m_hours = QJsonDocument::fromJson(saved.readAll()).object();
    }
    m_timer.setInterval(minute);
    connect(&m_timer, &QTimer::timeout, this, &Usage::tick);
    m_timer.start();
}

QString Usage::file() const
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/waveos/usage.json");
}

void Usage::tick()
{
    // A locked screen is not in use (and is off soon after).
    QDBusMessage ask = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("/ScreenSaver"),
                                                      QStringLiteral("org.freedesktop.ScreenSaver"), QStringLiteral("GetActive"));
    auto *watch = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(ask, 1000), this);
    connect(watch, &QDBusPendingCallWatcher::finished, this, [this, watch] {
        watch->deleteLater();
        const QDBusReply<bool> locked(watch->reply());
        if (!locked.isValid() || !locked.value()) recordMinute();
    });
}

void Usage::recordMinute()
{
    const QDateTime now = QDateTime::currentDateTime();
    const QString hour = now.toString(QStringLiteral("yyyy-MM-ddTHH"));
    QJsonObject entry = m_hours.value(hour).toObject();
    entry.insert(QStringLiteral("screen"), entry.value(QStringLiteral("screen")).toInt() + 1);
    // An app counts when it is one the launcher shows: not a password prompt or the like.
    const KService::Ptr service = m_front && m_front->known() && !m_front->desktop() ? KService::serviceByDesktopName(m_front->desktopFile()) : KService::Ptr();
    if (service && !service->noDisplay()) {
        QJsonObject apps = entry.value(QStringLiteral("apps")).toObject();
        const QString app = m_front->desktopFile();
        apps.insert(app, apps.value(app).toInt() + 1);
        entry.insert(QStringLiteral("apps"), apps);
    }
    m_hours.insert(hour, entry);

    // What is older than the days kept goes.
    const QString oldest = now.addDays(-keptDays).toString(QStringLiteral("yyyy-MM-ddTHH"));
    for (const QString &key : m_hours.keys()) {
        if (key < oldest) {
            m_hours.remove(key);
        }
    }

    QDir().mkpath(QFileInfo(file()).absolutePath());
    QSaveFile out(file());
    if (out.open(QIODevice::WriteOnly)) {
        out.write(QJsonDocument(m_hours).toJson(QJsonDocument::Compact));
        out.commit();
    }
}
