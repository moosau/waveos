#include "Schedule.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QProcess>
#include <QRandomGenerator>
#include <QSaveFile>
#include <QStandardPaths>
#include <QVariantMap>

namespace Schedule
{
QString folder()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/waveos/waveos-clock");
    QDir().mkpath(dir);
    return dir;
}

QString path(const QString &name)
{
    return folder() + QLatin1Char('/') + name + QStringLiteral(".json");
}

QJsonArray read(const QString &name)
{
    QFile file(path(name));
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    return QJsonDocument::fromJson(file.readAll()).array();
}

void write(const QString &name, const QJsonArray &list)
{
    QSaveFile file(path(name));
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(list).toJson(QJsonDocument::Indented));
        file.commit();
    }
}

QVariantList sounds()
{
    // Named for what they sound like; each where the system keeps it.
    static const QList<QPair<QString, QString>> all{
        {QStringLiteral("Alarm"), QStringLiteral("/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga")},
        {QStringLiteral("Bell"), QStringLiteral("/usr/share/sounds/freedesktop/stereo/bell.oga")},
        {QStringLiteral("Chime"), QStringLiteral("/usr/share/sounds/freedesktop/stereo/complete.oga")},
        {QStringLiteral("Phone"), QStringLiteral("/usr/share/sounds/freedesktop/stereo/phone-incoming-call.oga")},
        {QStringLiteral("Ring"), QStringLiteral("/usr/share/sounds/Oxygen-Im-Phone-Ring.ogg")},
        {QStringLiteral("Signal"), QStringLiteral("/usr/share/sounds/Oxygen-Sys-App-Positive.ogg")},
        {QStringLiteral("Message"), QStringLiteral("/usr/share/sounds/freedesktop/stereo/message-new-instant.oga")},
    };
    QVariantList list;
    for (const auto &each : all) {
        if (QFile::exists(each.second)) {
            list.append(QVariantMap{{QStringLiteral("name"), each.first}, {QStringLiteral("file"), each.second}});
        }
    }
    return list;
}

QString soundFile(const QString &name)
{
    const QVariantList list = sounds();
    for (const QVariant &each : list) {
        if (each.toMap().value(QStringLiteral("name")).toString() == name) {
            return each.toMap().value(QStringLiteral("file")).toString();
        }
    }
    return list.isEmpty() ? QString() : list.first().toMap().value(QStringLiteral("file")).toString();
}

QString program()
{
    return QCoreApplication::applicationFilePath();
}

namespace
{
bool run(const QString &command, const QStringList &arguments)
{
    QProcess process;
    process.setProcessChannelMode(QProcess::MergedChannels);
    process.start(command, arguments);
    if (!process.waitForFinished(15000)) {
        return false;
    }
    if (process.exitCode() != 0) {
        qWarning("%s %s: %s", qPrintable(command), qPrintable(arguments.join(QLatin1Char(' '))),
                 process.readAll().trimmed().constData());
    }
    return process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
}
}

bool systemctl(const QStringList &arguments)
{
    return run(QStringLiteral("systemctl"), QStringList{QStringLiteral("--user")} + arguments);
}

bool systemdRun(const QStringList &arguments)
{
    return run(QStringLiteral("systemd-run"), QStringList{QStringLiteral("--user"), QStringLiteral("--quiet")} + arguments);
}

QString newId()
{
    return QStringLiteral("%1").arg(QRandomGenerator::global()->generate(), 8, 16, QLatin1Char('0'));
}
}
