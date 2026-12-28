#include "FocusSchedule.h"
#include "Prefs.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDateTime>
#include <QFile>
#include <QProcess>

namespace
{
KConfigGroup groupOf(const KSharedConfigPtr &config, const QString &path)
{
    const QStringList names = path.split(QLatin1Char('/'), Qt::SkipEmptyParts);
    KConfigGroup group = config->group(names.value(0));
    for (int i = 1; i < names.size(); ++i) {
        group = group.group(names.at(i));
    }
    return group;
}

KSharedConfigPtr open(const QString &file)
{
    KSharedConfigPtr config = KSharedConfig::openConfig(file);
    // Another program may have written it since it was last read here.
    config->reparseConfiguration();
    return config;
}
}

Prefs::Prefs(QObject *parent)
    : QObject(parent)
{
}

int Prefs::revision() const
{
    return m_revision;
}

QVariant Prefs::read(const QString &file, const QString &group, const QString &key, const QVariant &fallback) const
{
    const KConfigGroup values = groupOf(open(file), group);
    if (!values.hasKey(key)) {
        return fallback;
    }
    if (!fallback.isValid()) {
        return values.readEntry(key, QString());
    }
    // A number from QML arrives as a double; keep whole numbers whole.
    if (fallback.typeId() == QMetaType::Double) {
        return values.readEntry(key, fallback.toDouble());
    }
    return values.readEntry(key, fallback);
}

void Prefs::write(const QString &file, const QString &group, const QString &key, const QVariant &value)
{
    KSharedConfigPtr config = open(file);
    KConfigGroup values = groupOf(config, group);
    const auto flags = KConfigBase::Persistent | KConfigBase::Notify;
    switch (value.typeId()) {
    case QMetaType::Bool:
        values.writeEntry(key, value.toBool(), flags);
        break;
    case QMetaType::Double: {
        const double number = value.toDouble();
        if (number == qRound64(number)) {
            values.writeEntry(key, qint64(number), flags);
        } else {
            values.writeEntry(key, number, flags);
        }
        break;
    }
    default:
        values.writeEntry(key, value, flags);
    }
    config->sync();
    ++m_revision;
    Q_EMIT changed();
}

void Prefs::reset(const QString &file, const QString &group, const QString &key)
{
    KSharedConfigPtr config = open(file);
    KConfigGroup values = groupOf(config, group);
    values.deleteEntry(key, KConfigBase::Persistent | KConfigBase::Notify);
    config->sync();
    ++m_revision;
    Q_EMIT changed();
}

QStringList Prefs::groups(const QString &file, const QString &group) const
{
    return groupOf(open(file), group).groupList();
}

bool Prefs::focusActive() const
{
    return FocusSchedule::active(open(QStringLiteral("plasmanotifyrc"))->group("DoNotDisturb"),
                                 QDateTime::currentDateTime());
}

void Prefs::setFocus(int minutes)
{
    FocusSchedule::setManual(open(QStringLiteral("plasmanotifyrc"))->group("DoNotDisturb"),
                             QDateTime::currentDateTime(), minutes);
    ++m_revision;
    Q_EMIT changed();
}

QString Prefs::readFile(const QString &path) const
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    return QString::fromUtf8(file.readAll());
}

void Prefs::emitSignal(const QString &path, const QString &interface, const QString &name)
{
    QDBusConnection::sessionBus().send(QDBusMessage::createSignal(path, interface, name));
}

void Prefs::call(const QString &service, const QString &path, const QString &interface, const QString &method, const QVariantList &arguments)
{
    QDBusMessage message = QDBusMessage::createMethodCall(service, path, interface, method);
    message.setArguments(arguments);
    QDBusConnection::sessionBus().asyncCall(message);
}

void Prefs::callUnsigned(const QString &service, const QString &path, const QString &interface, const QString &method, uint value)
{
    call(service, path, interface, method, {QVariant::fromValue(value)});
}

void Prefs::reconfigureWindowManager()
{
    call(QStringLiteral("org.kde.KWin"), QStringLiteral("/KWin"), QStringLiteral("org.kde.KWin"), QStringLiteral("reconfigure"));
}

void Prefs::start(const QString &program, const QStringList &arguments)
{
    QProcess::startDetached(program, arguments);
}
