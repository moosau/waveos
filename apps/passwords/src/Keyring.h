#pragma once

#include <QDBusObjectPath>
#include <QDBusVariant>
#include <QEventLoop>

class QDBusConnection;
class QDBusMessage;
#include <QObject>
#include <QVariantList>
#include <atomic>

// Secret Service can emit Completed before the Prompt method returns.
class SecretPrompt : public QEventLoop
{
    Q_OBJECT
public:
    bool completed = false;
    bool accepted = false;
    QDBusObjectPath created;
public Q_SLOTS:
    void finish(bool dismissed, const QDBusVariant &result)
    {
        if (completed) return;
        if (!dismissed) created = result.variant().value<QDBusObjectPath>();
        completed = true;
        accepted = !dismissed;
        quit();
    }
};

// What Passwords keeps and shows: the account's keyring, which on WaveOS is the Secret
// Service (the login keyring, unlocked when the account logs in), and the Wi-Fi networks
// NetworkManager knows with their passwords. Passwords itself is locked until the account's
// password is given (unlock()); nothing is read before.
//
// Every item of the keyring's default collection is an entry: those Passwords saved (marked
// with its schema, org.waveos.Passwords, and kept with the website, user name and notes as
// attributes), and those other apps saved, shown by their label as Keyring Access shows
// them. An entry's verification code is a second item (schema org.waveos.Passwords.Code)
// whose secret is the code's otpauth:// link, tied to its entry by the entry's id. Deleting
// marks an entry deleted (Recently Deleted keeps it 30 days); deleting it
// there takes it out of the keyring.
class Keyring : public QObject
{
    Q_OBJECT
    // Whether the account's password has been given since Passwords was opened or locked.
    Q_PROPERTY(bool unlocked READ unlocked NOTIFY unlockedChanged)
    // Every entry, deleted ones too: maps with path, title, website, user, password, notes,
    // code (an otpauth:// link or ""), created and modified (ms since 1970), deleted (when,
    // or 0), own (saved by Passwords), weak, reused.
    Q_PROPERTY(QVariantList entries READ entries NOTIFY entriesChanged)
    // The Wi-Fi networks: maps with path, ssid, security, password, modified.
    Q_PROPERTY(QVariantList networks READ networks NOTIFY networksChanged)
    // Why the keyring could not be read, or "".
    Q_PROPERTY(QString problem READ problem NOTIFY problemChanged)

public:
    explicit Keyring(QObject *parent = nullptr);
    // Only cancellation can be requested from outside the worker's thread.
    void cancel() { m_cancelled.store(true); }
    void resetCancellation() { m_cancelled.store(false); }
    bool cancelled() const { return m_cancelled.load(); }
    void beginRequest() { setProblem({}); }

    bool unlocked() const { return m_unlocked; }
    QVariantList entries() const { return m_entries; }
    QVariantList networks() const { return m_networks; }
    QString problem() const { return m_problem; }

    // Checks the account's password (with unix_chkpwd, as the lock screen's PAM does) and,
    // if it is right, reads the keyring and the networks.
    Q_INVOKABLE bool unlock(const QString &password);
    // Forgets everything read, until the password is given again.
    Q_INVOKABLE void lock();
    Q_INVOKABLE void reload();

    // Saves an entry: a new one when it has no path. Gives the entry's path, or "".
    Q_INVOKABLE QString save(const QVariantMap &entry);
    // Sets (or with "" takes away) an entry's verification code.
    Q_INVOKABLE bool setCode(const QString &path, const QString &code);
    Q_INVOKABLE void remove(const QString &path);
    Q_INVOKABLE void recover(const QString &path);
    Q_INVOKABLE void erase(const QString &path);

    // A strong password as Browser suggests one: three groups of six letters and digits with
    // hyphens between, one capital and one digit.
    static QString suggestPassword();
    // The verification code a setup key or otpauth:// link gives at `when` (ms since 1970),
    // and how many seconds each code lasts. "" for a link that is not one.
    static QString codeAt(const QString &code, double when);
    static int codePeriod(const QString &code);
    // A setup key typed or pasted, or an otpauth:// link, as an otpauth:// link for the
    // entry (its issuer and account from `title` and `user` when the key has none); "" if
    // it is neither.
    static QString codeLink(const QString &typed, const QString &title, const QString &user);

    static void copy(const QString &text);
    static void openWebsite(const QString &website);

    // File > Import Passwords and Export All Passwords: a CSV file with the columns
    // (Title, URL, Username, Password, Notes, OTPAuth), as browsers write theirs too.
    static QString chooseImportFile();
    static QString chooseExportFile();
    Q_INVOKABLE int importCsv(const QString &file);
    Q_INVOKABLE int exportCsv(const QString &file) const;

Q_SIGNALS:
    void unlockedChanged();
    void entriesChanged();
    void networksChanged();
    void problemChanged();

private:
    QDBusMessage request(const QDBusConnection &connection, const QDBusMessage &message, int timeout) const;
    QDBusMessage call(const QString &path, const QString &interface, const QString &method,
                      const QVariantList &arguments = {}) const;
    QVariant readProperty(const QString &path, const QString &interface, const QString &name) const;
    bool openSession();
    QDBusObjectPath collection(bool create = false);
    bool runPrompt(const QDBusObjectPath &prompt, QString *created = nullptr);
    void readEntries();
    void deleteItem(const QString &path);
    // Takes away the verification code tied to the entry with that id.
    void removeCode(const QString &id);
    void readNetworks();
    void judge();
    QVariantMap entry(const QString &path) const;
    bool setAttributes(const QString &path, const QMap<QString, QString> &attributes);
    void setProblem(const QString &problem);

    std::atomic_bool m_cancelled{false};
    bool m_unlocked = false;
    QDBusObjectPath m_session;
    QVariantList m_entries;
    QVariantList m_networks;
    QString m_problem;
};
