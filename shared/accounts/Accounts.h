#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

// The accounts on the machine: who there is, and changing a name, picture, or password,
// or adding someone. Talks to the system's accounts service; nothing here draws the UI.
class Accounts : public QObject
{
    Q_OBJECT
    // Everyone who can log in: {name, fullName, icon, admin, current}.
    Q_PROPERTY(QVariantList users READ users NOTIFY changed)
    // The account that is running Settings.
    Q_PROPERTY(QVariantMap current READ current NOTIFY changed)

public:
    explicit Accounts(QObject *parent = nullptr);

    QVariantList users() const;
    QVariantMap current() const;

    // The display name shown under the picture.
    Q_INVOKABLE void setFullName(const QString &userName, const QString &fullName);
    // A picture file for that account (png/jpg); copied where the login screen reads it.
    Q_INVOKABLE void setIcon(const QString &userName, const QString &fileUrl);
    // Changes the password when the current one is right. Ends in passwordChanged() or
    // passwordFailed().
    Q_INVOKABLE void changePassword(const QString &userName, const QString &currentPassword, const QString &nextPassword);
    // Adds a standard account. Needs an administrator's say-so from the system.
    Q_INVOKABLE void addUser(const QString &userName, const QString &fullName, const QString &password, bool admin);
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();
    void passwordChanged();
    void passwordFailed(const QString &why);
    void userAdded();
    void userFailed(const QString &why);

private:
    QString userPath(const QString &userName) const;
    QVariantMap readUser(const QString &path) const;
    void setUserProperty(const QString &userName, const QString &method, const QVariantList &arguments);
    // Deletes an account that addUser made but could not finish.
    void removeHalfMadeUser(const QString &path);

    QVariantList m_users;
    QString m_currentName;
};
