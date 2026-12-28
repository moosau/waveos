#pragma once

#include "Keyring.h"
#include <QJSValue>
#include <QThread>
#include <QtQml/qqmlregistration.h>
#include <functional>

// The GUI owns only the current snapshot. All vault operations are serialized
// on a private thread, including account authentication and network discovery.
class PasswordModel : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Keyring)
    QML_SINGLETON
    Q_PROPERTY(bool unlocked READ unlocked NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QVariantList entries READ entries NOTIFY changed)
    Q_PROPERTY(QVariantList networks READ networks NOTIFY changed)
    Q_PROPERTY(QString problem READ problem NOTIFY changed)
public:
    explicit PasswordModel(QObject *parent = nullptr);
    ~PasswordModel() override;
    bool unlocked() const { return m_unlocked; }
    bool busy() const { return m_busy; }
    QVariantList entries() const { return m_entries; }
    QVariantList networks() const { return m_networks; }
    QString problem() const { return m_problem; }

    Q_INVOKABLE void unlock(const QString &password, const QJSValue &done = {});
    Q_INVOKABLE void lock();
    Q_INVOKABLE void save(const QVariantMap &values, const QJSValue &done);
    Q_INVOKABLE void importCsv(const QString &file, const QJSValue &done);
    Q_INVOKABLE void exportCsv(const QString &file, const QJSValue &done);
    Q_INVOKABLE void remove(const QString &path);
    Q_INVOKABLE void recover(const QString &path);
    Q_INVOKABLE void erase(const QString &path);
    Q_INVOKABLE QString suggestPassword() const { return Keyring::suggestPassword(); }
    Q_INVOKABLE QString codeAt(const QString &code, double when) const { return Keyring::codeAt(code, when); }
    Q_INVOKABLE int codePeriod(const QString &code) const { return Keyring::codePeriod(code); }
    Q_INVOKABLE QString codeLink(const QString &typed, const QString &title, const QString &user) const { return Keyring::codeLink(typed, title, user); }
    Q_INVOKABLE void copy(const QString &text) const { return Keyring::copy(text); }
    Q_INVOKABLE void openWebsite(const QString &website) const { return Keyring::openWebsite(website); }
    Q_INVOKABLE QString chooseImportFile() const { return Keyring::chooseImportFile(); }
    Q_INVOKABLE QString chooseExportFile() const { return Keyring::chooseExportFile(); }

Q_SIGNALS:
    void changed();
    void failed(const QString &message);

private:
    using Operation = std::function<QVariant(Keyring &)>;
    void submit(Operation operation, const QJSValue &done = {}, bool login = false);
    QThread m_thread;
    Keyring *m_vault = new Keyring;
    quint64 m_generation = 0;
    void finishLock();
    bool m_locking = false;
    bool m_busy = false;
    bool m_unlocked = false;
    QVariantList m_entries, m_networks;
    QString m_problem;
    QJSValue m_done;
};
