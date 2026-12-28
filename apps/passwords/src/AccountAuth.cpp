#include "AccountAuth.h"

#include <QDir>
#include <QDeadlineTimer>
#include <QProcess>

bool authenticateAccount(const QString &password, const std::atomic_bool &cancelled)
{
    if (cancelled || password.isEmpty() || password.contains(QChar::Null)) {
        return false;
    }
    // unix_chkpwd checks the password of the account running it, and only that one: the
    // helper pam_unix uses itself when it cannot read the shadow file. It reads the
    // password from its input, ended by a nul.
    QProcess check;
    check.start(QStringLiteral("/usr/sbin/unix_chkpwd"), {qEnvironmentVariable("USER", QDir::home().dirName()), QStringLiteral("nonull")});
    QDeadlineTimer startup(5000);
    while (check.state() == QProcess::Starting && !cancelled && !startup.hasExpired())
        check.waitForStarted(50);
    if (cancelled || check.state() != QProcess::Running) {
        check.kill();
        return false;
    }
    QByteArray typed = password.toUtf8();
    typed.append('\0');
    const bool written = check.write(typed) == typed.size();
    typed.fill('\0');
    check.closeWriteChannel();
    QDeadlineTimer deadline(10000);
    while (written && !cancelled && !deadline.hasExpired() && check.state() == QProcess::Running)
        check.waitForFinished(50);
    if (!written || cancelled || check.state() != QProcess::NotRunning) {
        check.kill();
        check.waitForFinished();
        return false;
    }
    if (check.exitStatus() != QProcess::NormalExit || check.exitCode() != 0) {
        return false;
    }
    return true;
}
