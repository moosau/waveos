#pragma once

#include <QJsonArray>
#include <QString>
#include <QStringList>
#include <QVariantList>

// What the Clock's windows and its alarms share, kept where both find it: the alarms and
// the timers, each a JSON list in ~/.local/share/waveos/waveos-clock/, written whole by
// whichever changes them (the window, or the program ringing an alarm that has gone off),
// and watched by the other. And the system's user manager (systemd), which starts the
// program that rings at the right moment, whether the Clock is open or not.
namespace Schedule
{
QString folder();
QJsonArray read(const QString &name);
void write(const QString &name, const QJsonArray &list);
QString path(const QString &name);

// The sounds an alarm or a timer can make, those of the system's sounds that are there:
// [{name, file}], the first the one they make unless another is chosen.
QVariantList sounds();
QString soundFile(const QString &name);

// The program itself, to be started by the user manager.
QString program();
// systemctl --user, and systemd-run --user: what they print is not wanted.
bool systemctl(const QStringList &arguments);
bool systemdRun(const QStringList &arguments);

// A new id for an alarm or a timer: eight hexadecimal digits.
QString newId();
}
