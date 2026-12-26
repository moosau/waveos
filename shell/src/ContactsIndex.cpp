#include "ContactsIndex.h"

#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QStandardPaths>

#include <algorithm>

namespace
{
QString indexPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos/contacts-index.json");
}
}

ContactsIndex::ContactsIndex(QObject *parent)
    : QObject(parent)
{
}

void ContactsIndex::read()
{
    const QFileInfo info(indexPath());
    if (!info.exists() || info.lastModified() == m_read) {
        return;
    }
    m_read = info.lastModified();
    m_people.clear();
    QFile file(info.filePath());
    if (file.open(QIODevice::ReadOnly)) {
        for (const QJsonValue &each : QJsonDocument::fromJson(file.readAll()).array()) {
            m_people.append(each.toObject().toVariantMap());
        }
    }
}

QVariantList ContactsIndex::matching(const QString &text)
{
    read();
    const QString words = text.trimmed();
    QVariantList first;
    QVariantList rest;
    if (words.isEmpty()) {
        return first;
    }
    for (const QVariant &each : std::as_const(m_people)) {
        const QVariantMap person = each.toMap();
        const QString name = person.value(QStringLiteral("name")).toString();
        const QString company = person.value(QStringLiteral("company")).toString();
        const QStringList emails = person.value(QStringLiteral("emails")).toStringList();
        QStringList numbers;
        for (const QString &phone : person.value(QStringLiteral("phones")).toStringList()) {
            numbers.append(QString(phone).remove(QLatin1Char(' ')));
        }
        // A name's words, the company's, or an address or number containing what is typed.
        bool starts = name.startsWith(words, Qt::CaseInsensitive);
        for (const QString &part : name.split(QLatin1Char(' '), Qt::SkipEmptyParts)) {
            starts = starts || part.startsWith(words, Qt::CaseInsensitive);
        }
        const bool found = starts || company.startsWith(words, Qt::CaseInsensitive)
                        || std::any_of(emails.begin(), emails.end(), [&](const QString &e) { return e.contains(words, Qt::CaseInsensitive); })
                        || (words.size() >= 3 && std::any_of(numbers.begin(), numbers.end(), [&](const QString &n) {
                               return n.contains(QString(words).remove(QLatin1Char(' ')));
                           }));
        if (!found) {
            continue;
        }
        const QString detail = !company.isEmpty() && company != name ? company : emails.value(0);
        const QVariantMap hit{{QStringLiteral("uid"), person.value(QStringLiteral("uid"))},
                              {QStringLiteral("name"), name},
                              {QStringLiteral("detail"), detail}};
        (name.startsWith(words, Qt::CaseInsensitive) ? first : rest).append(hit);
    }
    return first + rest;
}

void ContactsIndex::open(const QString &uid) const
{
    QProcess::startDetached(QStringLiteral("waveos-contacts"), {QStringLiteral("contact:") + uid});
}
