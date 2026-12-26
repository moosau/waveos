#include "Controllers.h"

#include <QFile>
#include <QRegularExpression>
#include <QVariantMap>

Controllers::Controllers(QObject *parent)
    : QObject(parent)
{
    m_poll.setInterval(1500);
    connect(&m_poll, &QTimer::timeout, this, &Controllers::refresh);
    refresh();
}

QVariantList Controllers::connected() const
{
    return m_connected;
}

bool Controllers::active() const
{
    return m_poll.isActive();
}

void Controllers::setActive(bool active)
{
    if (active == m_poll.isActive()) {
        return;
    }
    if (active) {
        refresh();
        m_poll.start();
    } else {
        m_poll.stop();
    }
    Q_EMIT activeChanged();
}

void Controllers::refresh()
{
    // One block a device: "N: Name=\"...\"" and "H: Handlers=event12 js0".
    QFile file(QStringLiteral("/proc/bus/input/devices"));
    QVariantList found;
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        static const QRegularExpression name(QStringLiteral("^N: Name=\"(.*)\"$"));
        static const QRegularExpression joystick(QStringLiteral("\\b(js\\d+)\\b"));
        const QStringList blocks = QString::fromUtf8(file.readAll()).split(QStringLiteral("\n\n"), Qt::SkipEmptyParts);
        for (const QString &block : blocks) {
            QString deviceName;
            QString handle;
            bool pointer = false;
            for (const QString &line : block.split(QLatin1Char('\n'))) {
                const auto named = name.match(line);
                if (named.hasMatch()) {
                    deviceName = named.captured(1);
                }
                if (line.startsWith(QLatin1String("H: Handlers="))) {
                    const auto js = joystick.match(line);
                    if (js.hasMatch()) {
                        handle = js.captured(1);
                    }
                    static const QRegularExpression mouse(QStringLiteral("\\bmouse\\d+\\b"));
                    pointer = mouse.match(line).hasMatch();
                }
            }
            // A tablet or a virtual machine's pointer has a joystick handle too, beside its
            // mouse one; a game controller has no mouse handle.
            if (!handle.isEmpty() && !pointer) {
                found.append(QVariantMap{{QStringLiteral("name"), deviceName}, {QStringLiteral("handle"), handle}});
            }
        }
    }
    if (found != m_connected) {
        m_connected = found;
        Q_EMIT changed();
    }
}
