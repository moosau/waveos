#pragma once

#include <QDateTime>
#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// The people in Contacts, for Search to find by name, company, e-mail address or
// number, as the design reference's Search finds contacts. Calendar's agent, which watches the
// address books (Evolution Data Server's) for the whole session, keeps their list in
// ~/.cache/waveos/contacts-index.json; it is read again whenever it has changed.
class ContactsIndex : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit ContactsIndex(QObject *parent = nullptr);

    // The people `text` could mean, those whose names start with it first:
    // [{uid, name, detail}].
    Q_INVOKABLE QVariantList matching(const QString &text);
    // Shows that person's card in Contacts.
    Q_INVOKABLE void open(const QString &uid) const;

private:
    void read();

    QVariantList m_people;
    QDateTime m_read;
};
