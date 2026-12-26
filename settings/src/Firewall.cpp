#include "Firewall.h"

#include <QFile>
#include <QProcess>
#include <QRegularExpression>

namespace
{
const QString settings = QStringLiteral("/etc/ufw/ufw.conf");
}

Firewall::Firewall(QObject *parent)
    : QObject(parent)
{
    read();
}

bool Firewall::installed() const
{
    return QFile::exists(settings);
}

bool Firewall::enabled() const
{
    return m_enabled;
}

bool Firewall::busy() const
{
    return m_busy;
}

QString Firewall::problem() const
{
    return m_problem;
}

void Firewall::read()
{
    QFile file(settings);
    m_enabled = false;
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        static const QRegularExpression line(QStringLiteral("^\\s*ENABLED\\s*=\\s*yes\\s*$"), QRegularExpression::MultilineOption | QRegularExpression::CaseInsensitiveOption);
        m_enabled = line.match(QString::fromUtf8(file.readAll())).hasMatch();
    }
    Q_EMIT changed();
}

void Firewall::setEnabled(bool on)
{
    if (m_busy || on == m_enabled) {
        return;
    }
    m_busy = true;
    m_problem.clear();
    Q_EMIT changed();
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process](int code, QProcess::ExitStatus status) {
        process->deleteLater();
        m_busy = false;
        // 126: the administrator's password was not given.
        if (status != QProcess::NormalExit || (code != 0 && code != 126)) {
            m_problem = QStringLiteral("The firewall could not be changed.");
        }
        read();
    });
    process->start(QStringLiteral("pkexec"), {QStringLiteral("/usr/sbin/ufw"), on ? QStringLiteral("enable") : QStringLiteral("disable")});
}
