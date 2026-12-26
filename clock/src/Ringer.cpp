#include "Ringer.h"
#include "Schedule.h"
#include "Timers.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QJsonArray>
#include <QLocale>
#include <QStandardPaths>
#include <QTime>

namespace
{
const QString service = QStringLiteral("org.freedesktop.Notifications");
const QString path = QStringLiteral("/org/freedesktop/Notifications");
// Snooze: nine minutes.
const int snoozeMinutes = 9;
// Unanswered, it stops after this long.
const int ringMinutes = 15;
// A quiet moment between one playing of the sound and the next.
const int pauseMs = 400;

QString timeText(int hour, int minute)
{
    QString text = QLocale::system().toString(QTime(hour, minute), QLocale::ShortFormat);
    text.replace(QChar(0x202F), QLatin1Char(' '));
    return text;
}
}

Ringer::Ringer(const QString &what, QObject *parent)
    : QObject(parent)
{
    const QString kind = what.section(QLatin1Char(':'), 0, 0);
    const QString id = what.section(QLatin1Char(':'), 1);
    m_alarm = kind == QLatin1String("alarm");
    if (m_alarm) {
        for (const QJsonValue &each : Schedule::read(QStringLiteral("alarms"))) {
            if (each.toObject().value(QStringLiteral("id")).toString() == id) {
                m_item = each.toObject();
            }
        }
    } else {
        m_item = Timers::finish(id);
    }
    m_sound = Schedule::soundFile(m_item.value(QStringLiteral("sound")).toString());

    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(service, path, service, QStringLiteral("ActionInvoked"), this, SLOT(actionInvoked(uint, QString)));
    bus.connect(service, path, service, QStringLiteral("NotificationClosed"), this, SLOT(notificationClosed(uint, uint)));

    m_player.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    connect(&m_player, &QProcess::finished, this, [this] {
        if (m_ringing) {
            QTimer::singleShot(pauseMs, this, &Ringer::playOnce);
        }
    });
    m_snooze.setSingleShot(true);
    m_snooze.setInterval(snoozeMinutes * 60 * 1000);
    connect(&m_snooze, &QTimer::timeout, this, &Ringer::ring);
    m_giveUp.setSingleShot(true);
    m_giveUp.setInterval(ringMinutes * 60 * 1000);
    connect(&m_giveUp, &QTimer::timeout, this, &Ringer::finish);

    if (valid()) {
        QTimer::singleShot(0, this, &Ringer::ring);
    }
}

bool Ringer::valid() const
{
    return !m_item.isEmpty();
}

void Ringer::ring()
{
    const QString label = m_item.value(QStringLiteral("label")).toString();
    QString title;
    QString body;
    QStringList actions;
    if (m_alarm) {
        title = label.isEmpty() ? QStringLiteral("Alarm") : label;
        body = timeText(m_item.value(QStringLiteral("hour")).toInt(), m_item.value(QStringLiteral("minute")).toInt());
        actions << QStringLiteral("default") << QStringLiteral("Stop") << QStringLiteral("stop") << QStringLiteral("Stop");
        if (m_item.value(QStringLiteral("snooze")).toBool(true)) {
            actions << QStringLiteral("snooze") << QStringLiteral("Snooze");
        }
    } else {
        title = QStringLiteral("Timer");
        body = label.isEmpty() ? QStringLiteral("Timer Done") : label;
        actions << QStringLiteral("default") << QStringLiteral("Stop") << QStringLiteral("stop") << QStringLiteral("Stop")
                << QStringLiteral("repeat") << QStringLiteral("Repeat");
    }
    const QVariantMap hints{
        {QStringLiteral("desktop-entry"), QStringLiteral("org.waveos.Clock")},
        // Critical: it stays on the screen until answered.
        {QStringLiteral("urgency"), QVariant::fromValue(uchar(2))},
        {QStringLiteral("category"), QStringLiteral("x-waveos.alarm")},
        // The sound is this program's own, played until the alarm is answered.
        {QStringLiteral("suppress-sound"), true},
    };
    QDBusMessage notify = QDBusMessage::createMethodCall(service, path, service, QStringLiteral("Notify"));
    notify.setArguments({QStringLiteral("Clock"), m_notification, QStringLiteral("org.waveos.Clock"), title, body, actions, hints, 0});
    const QDBusReply<uint> reply = QDBusConnection::sessionBus().call(notify, QDBus::Block, 10000);
    m_notification = reply.isValid() ? reply.value() : 0;

    m_ringing = true;
    m_giveUp.start();
    if (m_player.state() == QProcess::NotRunning) {
        playOnce();
    }
}

void Ringer::playOnce()
{
    if (!m_ringing || m_sound.isEmpty() || m_player.state() != QProcess::NotRunning) {
        return;
    }
    // PipeWire's player; PulseAudio's where there is no PipeWire.
    const QString player = QStandardPaths::findExecutable(QStringLiteral("pw-play")).isEmpty() ? QStringLiteral("paplay") : QStringLiteral("pw-play");
    m_player.start(player, {m_sound});
}

void Ringer::silence()
{
    m_ringing = false;
    m_giveUp.stop();
    if (m_player.state() != QProcess::NotRunning) {
        m_player.terminate();
        m_player.waitForFinished(1000);
    }
}

void Ringer::actionInvoked(uint id, const QString &action)
{
    if (id != m_notification || id == 0) {
        return;
    }
    silence();
    m_notification = 0;
    if (action == QLatin1String("snooze")) {
        m_snooze.start();
    } else if (action == QLatin1String("repeat")) {
        Timers::repeat(m_item);
        finish();
    } else {
        finish();
    }
}

void Ringer::notificationClosed(uint id, uint reason)
{
    Q_UNUSED(reason)
    // Closed without an answer (dismissed, or cleared from the Notification Centre):
    // the same as Stop.
    if (id != m_notification || id == 0) {
        return;
    }
    m_notification = 0;
    silence();
    if (!m_snooze.isActive()) {
        finish();
    }
}

void Ringer::finish()
{
    silence();
    if (m_notification != 0) {
        QDBusMessage close = QDBusMessage::createMethodCall(service, path, service, QStringLiteral("CloseNotification"));
        close.setArguments({m_notification});
        m_notification = 0;
        QDBusConnection::sessionBus().call(close, QDBus::Block, 5000);
    }
    QCoreApplication::quit();
}
