#include "Accounts.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QBuffer>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QProcess>
#include <QUrl>

#include <unistd.h>

namespace
{
const QString service = QStringLiteral("org.freedesktop.Accounts");
const QString rootPath = QStringLiteral("/org/freedesktop/Accounts");
const QString manager = QStringLiteral("org.freedesktop.Accounts");
const QString userIface = QStringLiteral("org.freedesktop.Accounts.User");
const int toolTimeout = 15000;

QDBusInterface accounts()
{
    return QDBusInterface(service, rootPath, manager, QDBusConnection::systemBus());
}

QDBusInterface userAt(const QString &path)
{
    return QDBusInterface(service, path, userIface, QDBusConnection::systemBus());
}

// The face of an account with no picture of its own, the one the login and lock screens give it:
// by the name, as standInFace in login/interface/components/Avatar.qml picks it.
QString standInFace(const QString &name)
{
    quint32 hash = 0;
    for (const QChar &letter : name) {
        hash = (hash << 5) - hash + letter.unicode();
    }
    const int face = int(qAbs(qint64(qint32(hash))) % 15) + 1;
    const QString path = QStringLiteral("/usr/share/waveos/faces/face-%1.png").arg(face);
    return name.isEmpty() || !QFileInfo::exists(path) ? QString() : path;
}

// The login service refuses a picture larger than 1 MiB, which a phone photo is.
bool writeAccountPicture(const QString &source, const QString &dest)
{
    QImage image(source);
    if (image.isNull()) {
        return QFile::copy(source, dest);
    }
    if (image.width() > 512 || image.height() > 512) {
        image = image.scaled(512, 512, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    for (int quality = 85; quality >= 50; quality -= 15) {
        QByteArray bytes;
        QBuffer buffer(&bytes);
        if (!buffer.open(QIODevice::WriteOnly) || !image.save(&buffer, "JPEG", quality)) {
            continue;
        }
        if (bytes.size() > 900 * 1024) {
            continue;
        }
        QFile out(dest);
        if (!out.open(QIODevice::WriteOnly)) {
            return false;
        }
        return out.write(bytes) == bytes.size();
    }
    return false;
}
}

Accounts::Accounts(QObject *parent)
    : QObject(parent)
{
    m_currentName = QString::fromUtf8(qgetenv("USER"));
    if (m_currentName.isEmpty()) {
        m_currentName = QString::fromUtf8(qgetenv("LOGNAME"));
    }
    refresh();
}

void Accounts::refresh()
{
    QVariantList users;
    QDBusReply<QList<QDBusObjectPath>> reply = accounts().call(QStringLiteral("ListCachedUsers"));
    if (reply.isValid()) {
        for (const QDBusObjectPath &path : reply.value()) {
            const QVariantMap user = readUser(path.path());
            if (!user.isEmpty() && !user.value(QStringLiteral("system")).toBool()) {
                users.append(user);
            }
        }
    }
    // Always include the account that is running, even if it was not cached yet.
    if (!m_currentName.isEmpty()) {
        bool found = false;
        for (const QVariant &entry : users) {
            if (entry.toMap().value(QStringLiteral("name")).toString() == m_currentName) {
                found = true;
                break;
            }
        }
        if (!found) {
            const QString path = userPath(m_currentName);
            if (!path.isEmpty()) {
                users.prepend(readUser(path));
            }
        }
    }
    m_users = users;
    Q_EMIT changed();
}

QVariantList Accounts::users() const
{
    return m_users;
}

QVariantMap Accounts::current() const
{
    for (const QVariant &entry : m_users) {
        const QVariantMap user = entry.toMap();
        if (user.value(QStringLiteral("current")).toBool()) {
            return user;
        }
    }
    return {};
}

QString Accounts::userPath(const QString &userName) const
{
    QDBusReply<QDBusObjectPath> reply = accounts().call(QStringLiteral("FindUserByName"), userName);
    return reply.isValid() ? reply.value().path() : QString();
}

QVariantMap Accounts::readUser(const QString &path) const
{
    if (path.isEmpty()) {
        return {};
    }
    QDBusInterface props(service, path, QStringLiteral("org.freedesktop.DBus.Properties"), QDBusConnection::systemBus());
    QDBusReply<QVariantMap> reply = props.call(QStringLiteral("GetAll"), userIface);
    if (!reply.isValid()) {
        return {};
    }
    const QVariantMap raw = reply.value();
    const QString name = raw.value(QStringLiteral("UserName")).toString();
    QString icon = raw.value(QStringLiteral("IconFile")).toString();
    if (icon.isEmpty() || !QFileInfo::exists(icon)) {
        icon = name == m_currentName ? QDir::homePath() + QStringLiteral("/.face") : QString();
        if (icon.isEmpty() || !QFileInfo::exists(icon)) {
            icon = standInFace(name);
        }
    }
    return QVariantMap{
        {QStringLiteral("name"), name},
        {QStringLiteral("fullName"), raw.value(QStringLiteral("RealName")).toString()},
        {QStringLiteral("icon"), icon},
        {QStringLiteral("admin"), raw.value(QStringLiteral("AccountType")).toInt() == 1},
        {QStringLiteral("current"), name == m_currentName},
        {QStringLiteral("system"), raw.value(QStringLiteral("SystemAccount")).toBool()},
        {QStringLiteral("path"), path},
    };
}

void Accounts::setUserProperty(const QString &userName, const QString &method, const QVariantList &arguments)
{
    const QString path = userPath(userName);
    if (path.isEmpty()) {
        return;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(service, path, userIface, method);
    call.setArguments(arguments);
    QDBusConnection::systemBus().call(call);
    refresh();
}

void Accounts::removeHalfMadeUser(const QString &path)
{
    QDBusInterface props(service, path, QStringLiteral("org.freedesktop.DBus.Properties"), QDBusConnection::systemBus());
    QDBusReply<QVariant> id = props.call(QStringLiteral("Get"), userIface, QStringLiteral("Uid"));
    if (id.isValid()) {
        accounts().call(QStringLiteral("DeleteUser"), id.value().toLongLong(), true);
    }
}

void Accounts::setFullName(const QString &userName, const QString &fullName)
{
    setUserProperty(userName, QStringLiteral("SetRealName"), {fullName});
}

void Accounts::setIcon(const QString &userName, const QString &fileUrl)
{
    QString file = fileUrl;
    if (file.startsWith(QStringLiteral("file:"))) {
        file = QUrl(file).toLocalFile();
    }
    if (file.isEmpty() || !QFileInfo::exists(file)) {
        return;
    }
    // Where the login screen and AccountsService look for this account's picture.
    const QString path = userPath(userName);
    QDBusInterface props(service, path, QStringLiteral("org.freedesktop.DBus.Properties"), QDBusConnection::systemBus());
    QDBusReply<QVariant> homeReply = props.call(QStringLiteral("Get"), userIface, QStringLiteral("HomeDirectory"));
    const QString home = homeReply.isValid() ? homeReply.value().toString() : (QStringLiteral("/home/") + userName);
    const QString face = home + QStringLiteral("/.face");
    const QString faceIcon = home + QStringLiteral("/.face.icon");
    const auto readable = QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ReadGroup
            | QFileDevice::ReadOther;
    QFile::remove(face);
    QFile::remove(faceIcon);
    if (!writeAccountPicture(file, face)) {
        setUserProperty(userName, QStringLiteral("SetIconFile"), {file});
        return;
    }
    QFile::setPermissions(face, readable);
    // The login screen prefers this name, and it was the silhouette it drew itself.
    if (QFile::copy(face, faceIcon)) {
        QFile::setPermissions(faceIcon, readable);
    }
    // The login screen runs as its own account and cannot read a home directory.
    // The copy it can read is made where it already looks.
    // The helper only ever publishes the picture of the account that runs it.
    if (userName != m_currentName) {
        setUserProperty(userName, QStringLiteral("SetIconFile"), {face});
        return;
    }
    auto *publish = new QProcess(this);
    connect(publish, &QProcess::finished, this, [this, publish, userName, face](int code, QProcess::ExitStatus status) {
        publish->deleteLater();
        const QString shared = QStringLiteral("/var/lib/AccountsService/icons/") + userName;
        const bool published = status == QProcess::NormalExit && code == 0 && QFileInfo::exists(shared);
        setUserProperty(userName, QStringLiteral("SetIconFile"), {published ? shared : face});
    });
    connect(publish, &QProcess::errorOccurred, this, [this, publish, userName, face](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            publish->deleteLater();
            setUserProperty(userName, QStringLiteral("SetIconFile"), {face});
        }
    });
    publish->start(QStringLiteral("pkexec"), {QStringLiteral("/usr/libexec/waveos-set-face"), face});
}

void Accounts::changePassword(const QString &userName, const QString &currentPassword, const QString &nextPassword)
{
    if (userName.isEmpty() || nextPassword.isEmpty()) {
        Q_EMIT passwordFailed(QStringLiteral("Enter a new password."));
        return;
    }
    // passwd asks for the current password, then the new one twice. Only the account
    // that is running can change its own this way without an administrator.
    auto *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process](int code, QProcess::ExitStatus status) {
        const QString err = QString::fromUtf8(process->readAllStandardError() + process->readAllStandardOutput()).trimmed();
        process->deleteLater();
        if (status == QProcess::NormalExit && code == 0) {
            Q_EMIT passwordChanged();
            return;
        }
        Q_EMIT passwordFailed(err.contains(QStringLiteral("Authentication token manipulation"), Qt::CaseInsensitive)
                || err.contains(QStringLiteral("password"), Qt::CaseInsensitive)
            ? QStringLiteral("That password was not accepted.")
            : (err.isEmpty() ? QStringLiteral("The password could not be changed.") : err));
    });
    process->start(QStringLiteral("passwd"), {userName});
    if (!process->waitForStarted(toolTimeout)) {
        process->deleteLater();
        Q_EMIT passwordFailed(QStringLiteral("The password tool could not be started."));
        return;
    }
    // Own password change: current, new, new. Root changing another account: new, new.
    if (userName == m_currentName && getuid() != 0) {
        process->write(currentPassword.toUtf8() + '\n');
    }
    process->write(nextPassword.toUtf8() + '\n');
    process->write(nextPassword.toUtf8() + '\n');
    process->closeWriteChannel();
}

void Accounts::addUser(const QString &userName, const QString &fullName, const QString &password, bool admin)
{
    if (userName.isEmpty() || password.isEmpty()) {
        Q_EMIT userFailed(QStringLiteral("A user name and password are needed."));
        return;
    }
    // 0 = standard, 1 = administrator.
    QDBusReply<QDBusObjectPath> created = accounts().call(QStringLiteral("CreateUser"), userName, fullName, admin ? 1 : 0);
    if (!created.isValid()) {
        Q_EMIT userFailed(created.error().message().isEmpty()
            ? QStringLiteral("Could not add this user. An administrator may need to approve it.")
            : created.error().message());
        return;
    }
    // Set the password through a privileged passwd; CreateUser leaves it locked otherwise.
    auto *process = new QProcess(this);
    const QString path = created.value().path();
    connect(process, &QProcess::finished, this, [this, process, path, fullName](int code, QProcess::ExitStatus status) {
        process->deleteLater();
        if (status != QProcess::NormalExit || code != 0) {
            // A new account without its password cannot log in; take it away again
            // rather than leave it on the login screen.
            removeHalfMadeUser(path);
            Q_EMIT userFailed(QStringLiteral("The user could not be added: the password was not set."));
            refresh();
            return;
        }
        if (!fullName.isEmpty()) {
            QDBusInterface user = userAt(path);
            user.call(QStringLiteral("SetRealName"), fullName);
        }
        refresh();
        Q_EMIT userAdded();
    });
    // chpasswd reads "name:password" lines and asks nothing back, unlike passwd.
    if (userName.contains(QLatin1Char(':')) || password.contains(QLatin1Char('\n'))) {
        removeHalfMadeUser(path);
        Q_EMIT userFailed(QStringLiteral("That user name or password cannot be used."));
        refresh();
        process->deleteLater();
        return;
    }
    process->start(QStringLiteral("pkexec"), {QStringLiteral("chpasswd")});
    if (!process->waitForStarted(toolTimeout)) {
        process->deleteLater();
        removeHalfMadeUser(path);
        Q_EMIT userFailed(QStringLiteral("Could not set the new user's password."));
        refresh();
        return;
    }
    process->write((userName + QLatin1Char(':') + password + QLatin1Char('\n')).toUtf8());
    process->closeWriteChannel();
}
