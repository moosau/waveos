#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// The calendars, reminder lists or address books there are, from Evolution Data Server's
// registry, grouped by the account they belong to, as the sidebars show them: each server
// account (CalDAV and CardDAV, a collection in
// EDS), On My Computer (stored on this computer), Subscriptions (calendars read from a
// web address) and Other (Birthdays, from the address books). Adding, renaming,
// recolouring, showing and hiding and deleting them are done here, and accounts are added
// by their server's address, name and password.
class PimSources : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // "calendar", "tasks" or "contacts".
    Q_PROPERTY(QString kind READ kind WRITE setKind NOTIFY kindChanged)
    // Each: {uid, name, color, selected, account, accountUid, accountKind ("remote", "local",
    // "subscription", "other"), backend, readOnly, removable}, in the sidebar's order.
    Q_PROPERTY(QVariantList sources READ sources NOTIFY changed)
    // The groups those are in, in order: {uid, name, kind}.
    Q_PROPERTY(QVariantList accounts READ accounts NOTIFY changed)
    // Where a new event, reminder or contact goes when nothing else is chosen.
    Q_PROPERTY(QString defaultUid READ defaultUid NOTIFY changed)
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)

public:
    explicit PimSources(QObject *parent = nullptr);
    ~PimSources() override;

    QString kind() const { return m_kind; }
    void setKind(const QString &kind);
    QVariantList sources() const { return m_sources; }
    QVariantList accounts() const { return m_accounts; }
    QString defaultUid() const { return m_default; }
    bool available() const { return m_available; }
    QString error() const { return m_error; }

    // A new calendar, list or address book, in the account given (its uid, or "" for this
    // computer): its uid, or "" (error says why).
    Q_INVOKABLE QString create(const QString &name, const QString &color, const QString &accountUid = QString());
    Q_INVOKABLE bool rename(const QString &uid, const QString &name);
    Q_INVOKABLE bool setColor(const QString &uid, const QString &color);
    Q_INVOKABLE bool setSelected(const QString &uid, bool selected);
    // Deletes it, and what is in it; on a server, there too.
    Q_INVOKABLE bool remove(const QString &uid);
    // A CalDAV and CardDAV account: the server's address, the user's name and password.
    // "" once added, or what went wrong.
    Q_INVOKABLE QString addAccount(const QString &name, const QString &url, const QString &user, const QString &password);
    Q_INVOKABLE bool removeAccount(const QString &uid);
    // A calendar read from a web address (webcal:// or https://...ics), kept up to date.
    Q_INVOKABLE QString subscribe(const QString &url, const QString &name, const QString &color);
    // Asks the account's server for what changed.
    Q_INVOKABLE void refresh(const QString &uid = QString());
    Q_INVOKABLE QVariantMap source(const QString &uid) const;
    // WaveOS's colours for calendars and lists, in their order: red, orange, yellow, green,
    // blue, purple, brown.
    Q_INVOKABLE QStringList palette() const;

Q_SIGNALS:
    void kindChanged();
    void changed();

private:
    void reload();
    QString extension() const;

    QString m_kind = QStringLiteral("calendar");
    QVariantList m_sources;
    QVariantList m_accounts;
    QString m_default;
    QString m_error;
    bool m_available = false;
    QTimer m_later;
};
