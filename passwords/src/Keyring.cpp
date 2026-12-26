#include "Keyring.h"

#include <QClipboard>
#include <QDateTime>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusReply>
#include <QDBusVariant>
#include <QDesktopServices>
#include <QDir>
#include <QEventLoop>
#include <QFile>
#include <QFileDialog>
#include <QGuiApplication>
#include <QMessageAuthenticationCode>
#include <QProcess>
#include <QRandomGenerator>
#include <QRegularExpression>
#include <QSet>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QUrlQuery>
#include <QUuid>

#include <algorithm>

namespace
{
const QString secrets = QStringLiteral("org.freedesktop.secrets");
const QString servicePath = QStringLiteral("/org/freedesktop/secrets");
const QString serviceInterface = QStringLiteral("org.freedesktop.Secret.Service");
const QString collectionInterface = QStringLiteral("org.freedesktop.Secret.Collection");
const QString itemInterface = QStringLiteral("org.freedesktop.Secret.Item");
const QString properties = QStringLiteral("org.freedesktop.DBus.Properties");

// The schemas of the items Passwords writes.
const QString schemaKey = QStringLiteral("xdg:schema");
const QString entrySchema = QStringLiteral("org.waveos.Passwords");
const QString codeSchema = QStringLiteral("org.waveos.Passwords.Code");
// Their attributes.
const QString idKey = QStringLiteral("id");
const QString websiteKey = QStringLiteral("website");
const QString userKey = QStringLiteral("username");
const QString notesKey = QStringLiteral("notes");
const QString entryKey = QStringLiteral("entry");
// When an entry was deleted (seconds since 1970); on any item, so an item of another app's
// can be deleted and recovered too.
const QString deletedKey = QStringLiteral("waveos-deleted");
// How long Recently Deleted keeps an entry.
const qint64 keptFor = 30LL * 24 * 3600;

// The names other apps give the same things, most usual first: an item of another app's
// shows its user name and website from these.
const QStringList userKeys = {userKey, QStringLiteral("user"), QStringLiteral("account"), QStringLiteral("username_value"),
                              QStringLiteral("login"), QStringLiteral("email")};
const QStringList websiteKeys = {websiteKey, QStringLiteral("url"), QStringLiteral("origin_url"), QStringLiteral("server"),
                                 QStringLiteral("host"), QStringLiteral("domain"), QStringLiteral("service")};

// A secret as the Secret Service passes it: (oayays).
struct Secret {
    QDBusObjectPath session;
    QByteArray parameters;
    QByteArray value;
    QString contentType;
};

using StringMap = QMap<QString, QString>;
using SecretMap = QMap<QDBusObjectPath, Secret>;
using SettingsMap = QMap<QString, QVariantMap>;
}

Q_DECLARE_METATYPE(Secret)
Q_DECLARE_METATYPE(SecretMap)
Q_DECLARE_METATYPE(SettingsMap)

QDBusArgument &operator<<(QDBusArgument &argument, const Secret &secret)
{
    argument.beginStructure();
    argument << secret.session << secret.parameters << secret.value << secret.contentType;
    argument.endStructure();
    return argument;
}

const QDBusArgument &operator>>(const QDBusArgument &argument, Secret &secret)
{
    argument.beginStructure();
    argument >> secret.session >> secret.parameters >> secret.value >> secret.contentType;
    argument.endStructure();
    return argument;
}

namespace
{
QDBusConnection bus()
{
    return QDBusConnection::sessionBus();
}

QDBusMessage call(const QString &path, const QString &interface, const QString &method, const QVariantList &arguments = {})
{
    QDBusMessage message = QDBusMessage::createMethodCall(secrets, path, interface, method);
    message.setArguments(arguments);
    // A prompt can wait for the person; the calls themselves do not.
    return bus().call(message, QDBus::Block, 20000);
}

QVariant readProperty(const QString &path, const QString &interface, const QString &name)
{
    const QDBusMessage reply = call(path, properties, QStringLiteral("Get"), {interface, name});
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
        return {};
    }
    return reply.arguments().constFirst().value<QDBusVariant>().variant();
}

StringMap stringMap(const QVariant &value)
{
    if (value.canConvert<QDBusArgument>()) {
        return qdbus_cast<StringMap>(value.value<QDBusArgument>());
    }
    return value.value<StringMap>();
}

QString firstOf(const StringMap &attributes, const QStringList &keys)
{
    for (const QString &key : keys) {
        const QString value = attributes.value(key);
        if (!value.isEmpty()) {
            return value;
        }
    }
    return {};
}

// RFC 4648's base32, as setup keys are written: letters and 2-7, spaces and "=" ignored.
QByteArray base32(const QString &text, bool *ok)
{
    QByteArray out;
    quint64 buffer = 0;
    int bits = 0;
    *ok = false;
    int count = 0;
    for (const QChar c : text) {
        int value;
        const char ch = c.toUpper().toLatin1();
        if (ch >= 'A' && ch <= 'Z') {
            value = ch - 'A';
        } else if (ch >= '2' && ch <= '7') {
            value = ch - '2' + 26;
        } else if (ch == ' ' || ch == '=' || ch == '-') {
            continue;
        } else {
            return {};
        }
        buffer = (buffer << 5) | value;
        bits += 5;
        ++count;
        if (bits >= 8) {
            out.append(char((buffer >> (bits - 8)) & 0xff));
            bits -= 8;
        }
    }
    *ok = count >= 16 || (count >= 8 && !out.isEmpty());
    return out;
}

struct Otp {
    QByteArray key;
    QCryptographicHash::Algorithm algorithm = QCryptographicHash::Sha1;
    int digits = 6;
    int period = 30;
    bool valid = false;
};

Otp parseOtp(const QString &link)
{
    Otp otp;
    const QUrl url(link.trimmed());
    if (url.scheme() != QLatin1String("otpauth") || url.host() != QLatin1String("totp")) {
        return otp;
    }
    const QUrlQuery query(url);
    bool ok = false;
    otp.key = base32(query.queryItemValue(QStringLiteral("secret")), &ok);
    const QString algorithm = query.queryItemValue(QStringLiteral("algorithm")).toUpper();
    if (algorithm == QLatin1String("SHA256")) {
        otp.algorithm = QCryptographicHash::Sha256;
    } else if (algorithm == QLatin1String("SHA512")) {
        otp.algorithm = QCryptographicHash::Sha512;
    }
    if (query.hasQueryItem(QStringLiteral("digits"))) {
        otp.digits = qBound(6, query.queryItemValue(QStringLiteral("digits")).toInt(), 8);
    }
    if (query.hasQueryItem(QStringLiteral("period"))) {
        otp.period = qMax(1, query.queryItemValue(QStringLiteral("period")).toInt());
    }
    otp.valid = ok && !otp.key.isEmpty();
    return otp;
}

// Whether a password is one an attacker would guess first, by the usual security
// recommendations: short, one kind of character, a word with a number after it, runs and
// repeats, or one of the passwords most used.
bool isWeak(const QString &password)
{
    if (password.size() < 8) {
        return true;
    }
    static const QStringList common = {
        QStringLiteral("password"), QStringLiteral("123456"), QStringLiteral("qwerty"), QStringLiteral("letmein"),
        QStringLiteral("welcome"), QStringLiteral("iloveyou"), QStringLiteral("admin"), QStringLiteral("abc123"),
        QStringLiteral("monkey"), QStringLiteral("dragon"), QStringLiteral("football"), QStringLiteral("baseball"),
        QStringLiteral("sunshine"), QStringLiteral("princess"), QStringLiteral("master"), QStringLiteral("login"),
        QStringLiteral("passw0rd"), QStringLiteral("trustno1"), QStringLiteral("starwars"), QStringLiteral("shadow"),
    };
    const QString lower = password.toLower();
    for (const QString &word : common) {
        if (lower.contains(word)) {
            return true;
        }
    }
    int lowers = 0, uppers = 0, digits = 0, others = 0;
    for (const QChar c : password) {
        if (c.isLower()) {
            ++lowers;
        } else if (c.isUpper()) {
            ++uppers;
        } else if (c.isDigit()) {
            ++digits;
        } else {
            ++others;
        }
    }
    const int kinds = (lowers > 0) + (uppers > 0) + (digits > 0) + (others > 0);
    if (kinds == 1 && password.size() < 16) {
        return true;
    }
    // Letters with digits only at the end ("summer2024").
    static const QRegularExpression wordThenNumber(QStringLiteral("^[A-Za-z]+[0-9]{1,4}[!.?]?$"));
    if (password.size() < 12 && wordThenNumber.match(password).hasMatch()) {
        return true;
    }
    // Mostly runs or repeats ("aaaa", "1234", "abcd").
    int runs = 0;
    for (int i = 1; i < password.size(); ++i) {
        const int step = password.at(i).unicode() - password.at(i - 1).unicode();
        runs += step == 0 || step == 1 || step == -1;
    }
    return runs * 2 >= password.size();
}

QString csvField(const QString &value)
{
    if (value.contains(QLatin1Char(',')) || value.contains(QLatin1Char('"')) || value.contains(QLatin1Char('\n'))
        || value.contains(QLatin1Char('\r'))) {
        QString quoted = value;
        quoted.replace(QLatin1Char('"'), QStringLiteral("\"\""));
        return QLatin1Char('"') + quoted + QLatin1Char('"');
    }
    return value;
}

QList<QStringList> parseCsv(const QString &text)
{
    QList<QStringList> rows;
    QStringList row;
    QString field;
    bool quoted = false;
    for (int i = 0; i < text.size(); ++i) {
        const QChar c = text.at(i);
        if (quoted) {
            if (c == QLatin1Char('"')) {
                if (i + 1 < text.size() && text.at(i + 1) == QLatin1Char('"')) {
                    field += c;
                    ++i;
                } else {
                    quoted = false;
                }
            } else {
                field += c;
            }
        } else if (c == QLatin1Char('"')) {
            quoted = true;
        } else if (c == QLatin1Char(',')) {
            row << field;
            field.clear();
        } else if (c == QLatin1Char('\n') || c == QLatin1Char('\r')) {
            if (c == QLatin1Char('\r') && i + 1 < text.size() && text.at(i + 1) == QLatin1Char('\n')) {
                ++i;
            }
            row << field;
            field.clear();
            if (!(row.size() == 1 && row.constFirst().isEmpty())) {
                rows << row;
            }
            row.clear();
        } else {
            field += c;
        }
    }
    if (!field.isEmpty() || !row.isEmpty()) {
        row << field;
        rows << row;
    }
    return rows;
}

// A website as an entry shows it: its host, without "www.".
QString hostOf(const QString &website)
{
    QUrl url = QUrl::fromUserInput(website);
    QString host = url.host();
    if (host.startsWith(QLatin1String("www."))) {
        host = host.mid(4);
    }
    return host.isEmpty() ? website : host;
}
}

Keyring::Keyring(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<Secret>();
    qDBusRegisterMetaType<StringMap>();
    qDBusRegisterMetaType<SecretMap>();
    qDBusRegisterMetaType<SettingsMap>();

    // Recently Deleted keeps an entry 30 days.
    auto *sweep = new QTimer(this);
    sweep->setInterval(60 * 60 * 1000);
    connect(sweep, &QTimer::timeout, this, [this] {
        if (m_unlocked) {
            reload();
        }
    });
    sweep->start();
}

void Keyring::setProblem(const QString &problem)
{
    if (m_problem != problem) {
        m_problem = problem;
        Q_EMIT problemChanged();
    }
}

bool Keyring::unlock(const QString &password)
{
    // unix_chkpwd checks the password of the account running it, and only that one: the
    // helper pam_unix uses itself when it cannot read the shadow file. It reads the
    // password from its input, ended by a nul.
    QProcess check;
    check.start(QStringLiteral("/usr/sbin/unix_chkpwd"), {qEnvironmentVariable("USER", QDir::home().dirName()), QStringLiteral("nonull")});
    if (!check.waitForStarted(5000)) {
        return false;
    }
    QByteArray typed = password.toUtf8();
    typed.append('\0');
    check.write(typed);
    typed.fill('\0');
    check.closeWriteChannel();
    check.waitForFinished(10000);
    if (check.exitStatus() != QProcess::NormalExit || check.exitCode() != 0) {
        return false;
    }
    m_unlocked = true;
    Q_EMIT unlockedChanged();
    reload();
    return true;
}

void Keyring::lock()
{
    m_unlocked = false;
    m_entries.clear();
    m_networks.clear();
    Q_EMIT entriesChanged();
    Q_EMIT networksChanged();
    Q_EMIT unlockedChanged();
}

void Keyring::reload()
{
    if (!m_unlocked) {
        return;
    }
    readEntries();
    readNetworks();
}

bool Keyring::openSession()
{
    if (!m_session.path().isEmpty()) {
        return true;
    }
    // "plain": the secrets come over the session bus as they are, which only the account's
    // own programs can read.
    const QDBusMessage reply = call(servicePath, serviceInterface, QStringLiteral("OpenSession"),
                                    {QStringLiteral("plain"), QVariant::fromValue(QDBusVariant(QString()))});
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().size() < 2) {
        setProblem(QStringLiteral("Your saved passwords can't be opened: %1").arg(reply.errorMessage()));
        return false;
    }
    m_session = reply.arguments().at(1).value<QDBusObjectPath>();
    return true;
}

bool Keyring::runPrompt(const QDBusObjectPath &prompt)
{
    if (prompt.path().isEmpty() || prompt.path() == QLatin1String("/")) {
        return true;
    }
    // The keyring asks the person itself (its own window), and says when it is done; what
    // was asked for is read again afterwards, so whether it was done shows there.
    QEventLoop loop;
    bus().connect(secrets, prompt.path(), QStringLiteral("org.freedesktop.Secret.Prompt"), QStringLiteral("Completed"), &loop,
                  SLOT(quit()));
    QDBusMessage message = QDBusMessage::createMethodCall(secrets, prompt.path(), QStringLiteral("org.freedesktop.Secret.Prompt"),
                                                          QStringLiteral("Prompt"));
    message.setArguments({QString()});
    if (bus().call(message, QDBus::Block, 5000).type() != QDBusMessage::ReplyMessage) {
        return false;
    }
    QTimer::singleShot(120000, &loop, &QEventLoop::quit);
    loop.exec();
    return true;
}

QDBusObjectPath Keyring::collection()
{
    const QDBusMessage reply = call(servicePath, serviceInterface, QStringLiteral("ReadAlias"), {QStringLiteral("default")});
    QDBusObjectPath path;
    if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
        path = reply.arguments().constFirst().value<QDBusObjectPath>();
    }
    if (path.path().isEmpty() || path.path() == QLatin1String("/")) {
        // No default keyring yet: the one the login made.
        path = QDBusObjectPath(QStringLiteral("/org/freedesktop/secrets/collection/login"));
    }
    // Unlocked at login; unlocked here if it was locked since (the keyring asks).
    if (readProperty(path.path(), collectionInterface, QStringLiteral("Locked")).toBool()) {
        const QDBusMessage unlocked = call(servicePath, serviceInterface, QStringLiteral("Unlock"),
                                           {QVariant::fromValue(QList<QDBusObjectPath>{path})});
        if (unlocked.arguments().size() >= 2) {
            runPrompt(unlocked.arguments().at(1).value<QDBusObjectPath>());
        }
    }
    return path;
}

void Keyring::readEntries()
{
    QVariantList entries;
    if (!openSession()) {
        m_entries = entries;
        Q_EMIT entriesChanged();
        return;
    }
    const QDBusObjectPath keyring = collection();
    const QVariant listed = readProperty(keyring.path(), collectionInterface, QStringLiteral("Items"));
    QList<QDBusObjectPath> items;
    if (listed.canConvert<QDBusArgument>()) {
        items = qdbus_cast<QList<QDBusObjectPath>>(listed.value<QDBusArgument>());
    } else {
        items = listed.value<QList<QDBusObjectPath>>();
    }

    // Every secret at once.
    SecretMap values;
    if (!items.isEmpty()) {
        const QDBusMessage reply = call(servicePath, serviceInterface, QStringLiteral("GetSecrets"),
                                        {QVariant::fromValue(items), QVariant::fromValue(m_session)});
        if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()) {
            values = qdbus_cast<SecretMap>(reply.arguments().constFirst().value<QDBusArgument>());
        } else {
            setProblem(QStringLiteral("Your saved passwords can't be read: %1").arg(reply.errorMessage()));
        }
    }

    QHash<QString, QString> codes;
    QList<QVariantMap> found;
    // Entries Recently Deleted has kept their 30 days, taken out of the keyring after.
    QList<QPair<QString, QString>> expired;
    const qint64 now = QDateTime::currentSecsSinceEpoch();
    for (const QDBusObjectPath &item : std::as_const(items)) {
        const QDBusMessage reply = call(item.path(), properties, QStringLiteral("GetAll"), {itemInterface});
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty()) {
            continue;
        }
        const QVariantMap all = qdbus_cast<QVariantMap>(reply.arguments().constFirst().value<QDBusArgument>());
        const StringMap attributes = stringMap(all.value(QStringLiteral("Attributes")));
        const QString secret = QString::fromUtf8(values.value(item).value);
        if (attributes.value(schemaKey) == codeSchema) {
            codes.insert(attributes.value(entryKey), secret);
            codes.insert(QStringLiteral("path:") + attributes.value(entryKey), item.path());
            continue;
        }
        const qint64 deleted = attributes.value(deletedKey).toLongLong();
        if (deleted > 0 && now - deleted > keptFor) {
            expired << qMakePair(item.path(), attributes.value(idKey));
            continue;
        }
        QVariantMap entry;
        const bool own = attributes.value(schemaKey) == entrySchema;
        entry[QStringLiteral("path")] = item.path();
        entry[QStringLiteral("id")] = attributes.value(idKey);
        entry[QStringLiteral("title")] = all.value(QStringLiteral("Label")).toString();
        entry[QStringLiteral("website")] = firstOf(attributes, websiteKeys);
        entry[QStringLiteral("user")] = firstOf(attributes, userKeys);
        entry[QStringLiteral("notes")] = attributes.value(notesKey);
        entry[QStringLiteral("password")] = secret;
        entry[QStringLiteral("created")] = double(all.value(QStringLiteral("Created")).toULongLong()) * 1000;
        entry[QStringLiteral("modified")] = double(all.value(QStringLiteral("Modified")).toULongLong()) * 1000;
        entry[QStringLiteral("deleted")] = double(deleted) * 1000;
        entry[QStringLiteral("own")] = own;
        entry[QStringLiteral("kind")] = own ? QStringLiteral("password") : attributes.value(schemaKey);
        found << entry;
    }
    for (QVariantMap &entry : found) {
        const QString id = entry.value(QStringLiteral("id")).toString();
        entry[QStringLiteral("code")] = id.isEmpty() ? QString() : codes.value(id);
        entries << entry;
    }
    for (const auto &[path, id] : std::as_const(expired)) {
        removeCode(id);
        deleteItem(path);
    }
    m_entries = entries;
    judge();
    Q_EMIT entriesChanged();
}

void Keyring::deleteItem(const QString &path)
{
    const QDBusMessage reply = call(path, itemInterface, QStringLiteral("Delete"));
    if (!reply.arguments().isEmpty()) {
        runPrompt(reply.arguments().constFirst().value<QDBusObjectPath>());
    }
}

void Keyring::removeCode(const QString &id)
{
    if (id.isEmpty()) {
        return;
    }
    const QDBusMessage search = call(servicePath, serviceInterface, QStringLiteral("SearchItems"),
                                     {QVariant::fromValue(StringMap{{schemaKey, codeSchema}, {entryKey, id}})});
    if (search.type() == QDBusMessage::ReplyMessage && !search.arguments().isEmpty()) {
        for (const QDBusObjectPath &item : qdbus_cast<QList<QDBusObjectPath>>(search.arguments().constFirst().value<QDBusArgument>())) {
            deleteItem(item.path());
        }
    }
}

void Keyring::judge()
{
    // Reused: the same password for more than one website.
    QHash<QString, QSet<QString>> sites;
    for (const QVariant &value : std::as_const(m_entries)) {
        const QVariantMap entry = value.toMap();
        const QString password = entry.value(QStringLiteral("password")).toString();
        if (!password.isEmpty() && entry.value(QStringLiteral("deleted")).toDouble() == 0) {
            sites[password].insert(hostOf(entry.value(QStringLiteral("website")).toString()) + QLatin1Char('\n')
                                   + entry.value(QStringLiteral("path")).toString());
        }
    }
    for (QVariant &value : m_entries) {
        QVariantMap entry = value.toMap();
        const QString password = entry.value(QStringLiteral("password")).toString();
        // Only passwords for signing in are judged; another app's keys are not words.
        const bool login = !entry.value(QStringLiteral("website")).toString().isEmpty()
            || !entry.value(QStringLiteral("user")).toString().isEmpty();
        entry[QStringLiteral("weak")] = login && !password.isEmpty() && isWeak(password);
        entry[QStringLiteral("reused")] = login && !password.isEmpty() && sites.value(password).size() > 1;
        entry[QStringLiteral("reuseCount")] = sites.value(password).size();
        value = entry;
    }
}

void Keyring::readNetworks()
{
    QVariantList networks;
    QDBusConnection system = QDBusConnection::systemBus();
    const QString nm = QStringLiteral("org.freedesktop.NetworkManager");
    QDBusMessage list = QDBusMessage::createMethodCall(nm, QStringLiteral("/org/freedesktop/NetworkManager/Settings"),
                                                       QStringLiteral("org.freedesktop.NetworkManager.Settings"),
                                                       QStringLiteral("ListConnections"));
    const QDBusMessage listed = system.call(list, QDBus::Block, 10000);
    QList<QDBusObjectPath> connections;
    if (listed.type() == QDBusMessage::ReplyMessage && !listed.arguments().isEmpty()) {
        connections = qdbus_cast<QList<QDBusObjectPath>>(listed.arguments().constFirst().value<QDBusArgument>());
    }
    const QString connectionInterface = QStringLiteral("org.freedesktop.NetworkManager.Settings.Connection");
    for (const QDBusObjectPath &connection : std::as_const(connections)) {
        QDBusMessage get = QDBusMessage::createMethodCall(nm, connection.path(), connectionInterface, QStringLiteral("GetSettings"));
        const QDBusMessage got = system.call(get, QDBus::Block, 10000);
        if (got.type() != QDBusMessage::ReplyMessage || got.arguments().isEmpty()) {
            continue;
        }
        const SettingsMap settings = qdbus_cast<SettingsMap>(got.arguments().constFirst().value<QDBusArgument>());
        const QVariantMap general = settings.value(QStringLiteral("connection"));
        if (general.value(QStringLiteral("type")).toString() != QLatin1String("802-11-wireless")) {
            continue;
        }
        const QVariantMap wireless = settings.value(QStringLiteral("802-11-wireless"));
        const QVariantMap security = settings.value(QStringLiteral("802-11-wireless-security"));
        QVariantMap network;
        network[QStringLiteral("path")] = connection.path();
        QString ssid = QString::fromUtf8(wireless.value(QStringLiteral("ssid")).toByteArray());
        network[QStringLiteral("ssid")] = ssid.isEmpty() ? general.value(QStringLiteral("id")).toString() : ssid;
        const QString keyManagement = security.value(QStringLiteral("key-mgmt")).toString();
        network[QStringLiteral("security")] = keyManagement == QLatin1String("sae") ? QStringLiteral("WPA3 Personal")
            : keyManagement == QLatin1String("wpa-psk")                            ? QStringLiteral("WPA2 Personal")
            : keyManagement == QLatin1String("wpa-eap")                            ? QStringLiteral("WPA2 Enterprise")
            : keyManagement == QLatin1String("none")                               ? QStringLiteral("WEP")
            : keyManagement.isEmpty()                                              ? QStringLiteral("None")
                                                                                   : keyManagement.toUpper();
        network[QStringLiteral("modified")] = double(general.value(QStringLiteral("timestamp")).toULongLong()) * 1000;
        QString password;
        if (!keyManagement.isEmpty()) {
            // The password itself, which NetworkManager gives the account at its desk (its
            // polkit rule for the system's connections).
            QDBusMessage ask = QDBusMessage::createMethodCall(nm, connection.path(), connectionInterface, QStringLiteral("GetSecrets"));
            ask.setArguments({QStringLiteral("802-11-wireless-security")});
            const QDBusMessage answer = system.call(ask, QDBus::Block, 10000);
            if (answer.type() == QDBusMessage::ReplyMessage && !answer.arguments().isEmpty()) {
                const SettingsMap secretsOf = qdbus_cast<SettingsMap>(answer.arguments().constFirst().value<QDBusArgument>());
                const QVariantMap wifi = secretsOf.value(QStringLiteral("802-11-wireless-security"));
                password = wifi.value(QStringLiteral("psk")).toString();
                if (password.isEmpty()) {
                    password = wifi.value(QStringLiteral("wep-key0")).toString();
                }
            }
        }
        network[QStringLiteral("password")] = password;
        networks << network;
    }
    std::sort(networks.begin(), networks.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("ssid")).toString().localeAwareCompare(b.toMap().value(QStringLiteral("ssid")).toString()) < 0;
    });
    m_networks = networks;
    Q_EMIT networksChanged();
}

QVariantMap Keyring::entry(const QString &path) const
{
    for (const QVariant &value : m_entries) {
        if (value.toMap().value(QStringLiteral("path")).toString() == path) {
            return value.toMap();
        }
    }
    return {};
}

bool Keyring::setAttributes(const QString &path, const QMap<QString, QString> &attributes)
{
    const QDBusMessage reply = call(path, properties, QStringLiteral("Set"),
                                    {itemInterface, QStringLiteral("Attributes"), QVariant::fromValue(QDBusVariant(QVariant::fromValue(attributes)))});
    return reply.type() == QDBusMessage::ReplyMessage;
}

QString Keyring::save(const QVariantMap &values)
{
    if (!m_unlocked || !openSession()) {
        return {};
    }
    const QString path = values.value(QStringLiteral("path")).toString();
    const QString title = values.value(QStringLiteral("title")).toString().trimmed();
    const QString website = values.value(QStringLiteral("website")).toString().trimmed();
    const QString user = values.value(QStringLiteral("user")).toString().trimmed();
    const QString notes = values.value(QStringLiteral("notes")).toString();
    const QByteArray password = values.value(QStringLiteral("password")).toString().toUtf8();
    const QString label = title.isEmpty() ? hostOf(website) : title;
    const Secret secret{m_session, {}, password, QStringLiteral("text/plain; charset=utf8")};

    QString saved;
    if (path.isEmpty()) {
        StringMap attributes{{schemaKey, entrySchema}, {idKey, QUuid::createUuid().toString(QUuid::WithoutBraces)}};
        if (!website.isEmpty()) {
            attributes.insert(websiteKey, website);
        }
        if (!user.isEmpty()) {
            attributes.insert(userKey, user);
        }
        if (!notes.isEmpty()) {
            attributes.insert(notesKey, notes);
        }
        const QVariantMap itemProperties{
            {QStringLiteral("org.freedesktop.Secret.Item.Label"), label},
            {QStringLiteral("org.freedesktop.Secret.Item.Attributes"), QVariant::fromValue(attributes)},
        };
        const QDBusMessage reply = call(collection().path(), collectionInterface, QStringLiteral("CreateItem"),
                                        {QVariant::fromValue(itemProperties), QVariant::fromValue(secret), false});
        if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().size() < 2) {
            setProblem(QStringLiteral("The password couldn't be saved: %1").arg(reply.errorMessage()));
            return {};
        }
        saved = reply.arguments().at(0).value<QDBusObjectPath>().path();
        runPrompt(reply.arguments().at(1).value<QDBusObjectPath>());
    } else {
        const QVariantMap old = entry(path);
        StringMap attributes = stringMap(readProperty(path, itemInterface, QStringLiteral("Attributes")));
        // Each value back where it came from: an item of another app's keeps its own names.
        auto put = [&attributes](const QStringList &keys, const QString &mine, const QString &value) {
            QString key = mine;
            for (const QString &k : keys) {
                if (attributes.contains(k)) {
                    key = k;
                    break;
                }
            }
            if (value.isEmpty()) {
                attributes.remove(key);
            } else {
                attributes.insert(key, value);
            }
        };
        put(websiteKeys, websiteKey, website);
        put(userKeys, userKey, user);
        put({notesKey}, notesKey, notes);
        if (attributes.value(schemaKey) == entrySchema && !attributes.contains(idKey)) {
            attributes.insert(idKey, QUuid::createUuid().toString(QUuid::WithoutBraces));
        }
        setAttributes(path, attributes);
        if (label != old.value(QStringLiteral("title")).toString()) {
            call(path, properties, QStringLiteral("Set"), {itemInterface, QStringLiteral("Label"), QVariant::fromValue(QDBusVariant(label))});
        }
        if (password != old.value(QStringLiteral("password")).toString().toUtf8()) {
            call(path, itemInterface, QStringLiteral("SetSecret"), {QVariant::fromValue(secret)});
        }
        saved = path;
    }
    readEntries();
    return saved;
}

bool Keyring::setCode(const QString &path, const QString &code)
{
    if (!m_unlocked || !openSession()) {
        return false;
    }
    QVariantMap old = entry(path);
    QString id = old.value(QStringLiteral("id")).toString();
    if (id.isEmpty()) {
        // An item of another app's gets an id to tie its code to.
        StringMap attributes = stringMap(readProperty(path, itemInterface, QStringLiteral("Attributes")));
        id = QUuid::createUuid().toString(QUuid::WithoutBraces);
        attributes.insert(idKey, id);
        setAttributes(path, attributes);
    }
    // The code's own item, replaced or taken away.
    removeCode(id);
    if (!code.isEmpty()) {
        const StringMap attributes{{schemaKey, codeSchema}, {entryKey, id}};
        const QVariantMap itemProperties{
            {QStringLiteral("org.freedesktop.Secret.Item.Label"),
             QStringLiteral("Verification code for %1").arg(old.value(QStringLiteral("title")).toString())},
            {QStringLiteral("org.freedesktop.Secret.Item.Attributes"), QVariant::fromValue(attributes)},
        };
        const Secret secret{m_session, {}, code.toUtf8(), QStringLiteral("text/plain; charset=utf8")};
        const QDBusMessage reply = call(collection().path(), collectionInterface, QStringLiteral("CreateItem"),
                                        {QVariant::fromValue(itemProperties), QVariant::fromValue(secret), true});
        if (reply.arguments().size() >= 2) {
            runPrompt(reply.arguments().at(1).value<QDBusObjectPath>());
        }
    }
    readEntries();
    return true;
}

void Keyring::remove(const QString &path)
{
    StringMap attributes = stringMap(readProperty(path, itemInterface, QStringLiteral("Attributes")));
    attributes.insert(deletedKey, QString::number(QDateTime::currentSecsSinceEpoch()));
    setAttributes(path, attributes);
    readEntries();
}

void Keyring::recover(const QString &path)
{
    StringMap attributes = stringMap(readProperty(path, itemInterface, QStringLiteral("Attributes")));
    attributes.remove(deletedKey);
    setAttributes(path, attributes);
    readEntries();
}

void Keyring::erase(const QString &path)
{
    removeCode(entry(path).value(QStringLiteral("id")).toString());
    deleteItem(path);
    readEntries();
}

QString Keyring::suggestPassword() const
{
    // Browser's strong passwords: 20 characters, three groups of six lower-case letters and
    // digits joined by hyphens, one of the letters a capital and at least one digit.
    static const QString letters = QStringLiteral("abcdefghijkmnopqrstuvwxyz");
    static const QString digits = QStringLiteral("23456789");
    auto *random = QRandomGenerator::system();
    QString groups;
    for (int i = 0; i < 18; ++i) {
        groups += letters.at(random->bounded(letters.size()));
    }
    const int digit = random->bounded(18);
    groups[digit] = digits.at(random->bounded(digits.size()));
    int capital = random->bounded(18);
    while (capital == digit) {
        capital = random->bounded(18);
    }
    groups[capital] = groups.at(capital).toUpper();
    return groups.mid(0, 6) + QLatin1Char('-') + groups.mid(6, 6) + QLatin1Char('-') + groups.mid(12, 6);
}

QString Keyring::codeAt(const QString &code, double when) const
{
    const Otp otp = parseOtp(code);
    if (!otp.valid) {
        return {};
    }
    // RFC 6238: the HMAC of the number of periods since 1970, cut down to the digits.
    const quint64 counter = quint64(when / 1000) / quint64(otp.period);
    QByteArray message(8, '\0');
    for (int i = 0; i < 8; ++i) {
        message[7 - i] = char((counter >> (8 * i)) & 0xff);
    }
    const QByteArray hash = QMessageAuthenticationCode::hash(message, otp.key, otp.algorithm);
    const int offset = hash.at(hash.size() - 1) & 0x0f;
    const quint32 binary = (quint32(hash.at(offset) & 0x7f) << 24) | (quint32(quint8(hash.at(offset + 1))) << 16)
        | (quint32(quint8(hash.at(offset + 2))) << 8) | quint32(quint8(hash.at(offset + 3)));
    quint32 modulo = 1;
    for (int i = 0; i < otp.digits; ++i) {
        modulo *= 10;
    }
    return QStringLiteral("%1").arg(binary % modulo, otp.digits, 10, QLatin1Char('0'));
}

int Keyring::codePeriod(const QString &code) const
{
    return parseOtp(code).period;
}

QString Keyring::codeLink(const QString &typed, const QString &title, const QString &user) const
{
    const QString text = typed.trimmed();
    if (text.startsWith(QLatin1String("otpauth://"), Qt::CaseInsensitive)) {
        return parseOtp(text).valid ? text : QString();
    }
    bool ok = false;
    base32(text, &ok);
    if (!ok) {
        return {};
    }
    QString key = text.toUpper();
    key.remove(QLatin1Char(' ')).remove(QLatin1Char('-')).remove(QLatin1Char('='));
    const QString issuer = title.isEmpty() ? QStringLiteral("Passwords") : title;
    QUrl url;
    url.setScheme(QStringLiteral("otpauth"));
    url.setHost(QStringLiteral("totp"));
    url.setPath(QLatin1Char('/') + issuer + (user.isEmpty() ? QString() : QLatin1Char(':') + user));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("secret"), key);
    query.addQueryItem(QStringLiteral("issuer"), issuer);
    url.setQuery(query);
    return url.toString(QUrl::FullyEncoded);
}

void Keyring::copy(const QString &text) const
{
    QGuiApplication::clipboard()->setText(text);
}

void Keyring::openWebsite(const QString &website) const
{
    QDesktopServices::openUrl(QUrl::fromUserInput(website));
}

QString Keyring::chooseImportFile() const
{
    return QFileDialog::getOpenFileName(nullptr, QStringLiteral("Import Passwords"),
                                        QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation),
                                        QStringLiteral("CSV Files (*.csv);;All Files (*)"));
}

QString Keyring::chooseExportFile() const
{
    return QFileDialog::getSaveFileName(nullptr, QStringLiteral("Export All Passwords"),
                                        QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + QStringLiteral("/Passwords.csv"),
                                        QStringLiteral("CSV Files (*.csv)"));
}

int Keyring::importCsv(const QString &file)
{
    QFile in(file);
    if (!m_unlocked || !in.open(QIODevice::ReadOnly)) {
        return -1;
    }
    QString text = QString::fromUtf8(in.readAll());
    if (text.startsWith(QChar(0xfeff))) {
        text.remove(0, 1);
    }
    const QList<QStringList> rows = parseCsv(text);
    if (rows.isEmpty()) {
        return 0;
    }
    // The columns by their names, as browsers name them.
    const QStringList header = rows.constFirst();
    auto column = [&header](const QStringList &names) {
        for (int i = 0; i < header.size(); ++i) {
            if (names.contains(header.at(i).trimmed().toLower())) {
                return i;
            }
        }
        return -1;
    };
    const int title = column({QStringLiteral("title"), QStringLiteral("name")});
    const int url = column({QStringLiteral("url"), QStringLiteral("website"), QStringLiteral("login_uri")});
    const int user = column({QStringLiteral("username"), QStringLiteral("user name"), QStringLiteral("login"), QStringLiteral("login_username")});
    const int password = column({QStringLiteral("password"), QStringLiteral("login_password")});
    const int notes = column({QStringLiteral("notes"), QStringLiteral("note"), QStringLiteral("comment")});
    const int otp = column({QStringLiteral("otpauth"), QStringLiteral("otp"), QStringLiteral("login_totp")});
    if (password < 0) {
        return -1;
    }
    int count = 0;
    for (int r = 1; r < rows.size(); ++r) {
        const QStringList &row = rows.at(r);
        auto at = [&row](int i) {
            return i >= 0 && i < row.size() ? row.at(i) : QString();
        };
        if (at(password).isEmpty() && at(user).isEmpty()) {
            continue;
        }
        const QString path = save({{QStringLiteral("title"), at(title)},
                                   {QStringLiteral("website"), at(url)},
                                   {QStringLiteral("user"), at(user)},
                                   {QStringLiteral("password"), at(password)},
                                   {QStringLiteral("notes"), at(notes)}});
        if (path.isEmpty()) {
            continue;
        }
        const QString link = codeLink(at(otp), at(title), at(user));
        if (!link.isEmpty()) {
            setCode(path, link);
        }
        ++count;
    }
    return count;
}

int Keyring::exportCsv(const QString &file) const
{
    if (!m_unlocked) {
        return -1;
    }
    QSaveFile out(file);
    if (!out.open(QIODevice::WriteOnly)) {
        return -1;
    }
    // Only the person can read it.
    out.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    QString text = QStringLiteral("Title,URL,Username,Password,Notes,OTPAuth\n");
    int count = 0;
    for (const QVariant &value : m_entries) {
        const QVariantMap entry = value.toMap();
        // Passwords for signing in, as Passwords exports; other apps' keys stay in the keyring.
        if (entry.value(QStringLiteral("deleted")).toDouble() > 0
            || (entry.value(QStringLiteral("website")).toString().isEmpty() && entry.value(QStringLiteral("user")).toString().isEmpty())) {
            continue;
        }
        QStringList fields;
        for (const char *key : {"title", "website", "user", "password", "notes", "code"}) {
            fields << csvField(entry.value(QLatin1String(key)).toString());
        }
        text += fields.join(QLatin1Char(',')) + QLatin1Char('\n');
        ++count;
    }
    out.write(text.toUtf8());
    return out.commit() ? count : -1;
}
