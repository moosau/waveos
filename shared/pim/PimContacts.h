#pragma once

#include <QHash>
#include <QObject>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

using EBookClient = struct _EBookClient;
using EBookClientView = struct _EBookClientView;

// The contacts of address books kept by Evolution Data Server (on this computer, or a
// CardDAV server's), read and written as vCards: whatever a card says that Contacts does
// not show is kept. Groups are the cards' categories (CATEGORIES), which every vCard
// program and server keeps.
class PimContacts : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // The address books' uids, from PimSources.
    Q_PROPERTY(QStringList sources READ sources WRITE setSources NOTIFY sourcesChanged)
    // Each: {key, source, uid, name, first, last, middle, prefix, suffix, nickname, company,
    // department, jobTitle, isCompany, photo, phones, emails, urls, addresses, birthday,
    // notes, groups, sortKey}; phones, emails and urls are [{label, value}], addresses
    // [{label, street, city, region, code, country}].
    Q_PROPERTY(QVariantList contacts READ contacts NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)

public:
    explicit PimContacts(QObject *parent = nullptr);
    ~PimContacts() override;

    QStringList sources() const { return m_sources; }
    void setSources(const QStringList &sources);
    QVariantList contacts() const { return m_contacts; }
    QString error() const { return m_error; }

    // Makes or changes a contact (the map as `contacts` has them; "" uid for a new one; a
    // `newSource` moves it). Its uid, or "".
    Q_INVOKABLE QString save(const QVariantMap &contact);
    Q_INVOKABLE bool remove(const QString &source, const QString &uid);
    // A picture file as a contact's photo: cut square from its middle and made 512 across,
    // as a data: address the card shows and save() keeps.
    Q_INVOKABLE QString photoFrom(const QString &path) const;
    // The colour of a contact's card, taken from the photo: the
    // photo's average, made soft (#rrggbb); "" where there is no photo.
    Q_INVOKABLE QString cardColor(const QString &photo) const;
    // vCards from a file into an address book: how many.
    Q_INVOKABLE int importFile(const QString &path, const QString &source);
    // The contacts given (their keys) written to a .vcf file.
    Q_INVOKABLE bool exportFile(const QStringList &keys, const QString &path);
    // A contact's vCard, as exported.
    Q_INVOKABLE QString vcard(const QString &key) const;
    Q_INVOKABLE void reload();
    // Asks the servers of the address books for what changed there.
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void sourcesChanged();
    void changed();

private:
    struct Client {
        EBookClient *client = nullptr;
        EBookClientView *view = nullptr;
    };
    EBookClient *client(const QString &source);

    QStringList m_sources;
    QVariantList m_contacts;
    QHash<QString, QString> m_cards;
    QHash<QString, Client> m_clients;
    QString m_error;
    QTimer m_later;
};
