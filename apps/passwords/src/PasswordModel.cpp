#include "PasswordModel.h"

#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QJSEngine>
#include <QTimer>

PasswordModel::PasswordModel(QObject *parent) : QObject(parent)
{
    m_vault->moveToThread(&m_thread);
    connect(&m_thread, &QThread::finished, m_vault, &QObject::deleteLater);
    m_thread.start();

    auto *watcher = new QDBusServiceWatcher(QStringLiteral("org.freedesktop.secrets"),
        QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
            [this](const QString &, const QString &previous, const QString &) {
        if (!previous.isEmpty()) lock();
    });
    auto *sweep = new QTimer(this);
    connect(sweep, &QTimer::timeout, this, [this] {
        if (m_unlocked && !m_busy)
            submit([](Keyring &vault) { vault.reload(); return true; });
    });
    sweep->start(60 * 60 * 1000);
}

PasswordModel::~PasswordModel()
{
    m_vault->cancel();
    m_thread.quit();
    m_thread.wait();
}

void PasswordModel::submit(Operation operation, const QJSValue &done, bool login)
{
    if (m_busy || (login ? m_unlocked : !m_unlocked)) return;
    const auto generation = m_generation;
    m_busy = true;
    m_vault->resetCancellation();
    m_done = done;
    m_problem.clear();
    Q_EMIT changed();
    auto *vault = m_vault;
    QMetaObject::invokeMethod(vault, [this, vault, operation, generation] {
        vault->beginRequest();
        const auto result = vault->cancelled() ? QVariant() : operation(*vault);
        const auto entries = vault->entries();
        const auto networks = vault->networks();
        const auto problem = vault->problem();
        const bool unlocked = vault->unlocked();
        QMetaObject::invokeMethod(this, [this, generation, entries, networks, problem, unlocked, result] {
            if (generation != m_generation) {
                finishLock();
                return;
            }
            m_busy = false;
            m_unlocked = unlocked;
            m_entries = entries;
            m_networks = networks;
            m_problem = problem;
            QJSValue callback = m_done;
            m_done = {};
            Q_EMIT changed();
            if (generation != m_generation) return;
            if (!problem.isEmpty() && unlocked) Q_EMIT failed(problem);
            if (callback.isCallable() && qjsEngine(this))
                callback.call({qjsEngine(this)->toScriptValue(result)});
        });
    });
}

void PasswordModel::lock()
{
    if (m_locking) return;
    m_locking = true;
    const bool pending = m_busy;
    ++m_generation;
    m_done = {};
    m_unlocked = false;
    m_busy = true;
    m_entries.clear();
    m_networks.clear();
    m_problem.clear();
    m_vault->cancel();
    Q_EMIT changed();
    // A provider prompt runs an event loop. Do not allow another request to
    // re-enter the backend while the cancelled call is unwinding.
    if (!pending) finishLock();
}

void PasswordModel::finishLock()
{
    QMetaObject::invokeMethod(m_vault, [this, generation = m_generation] {
        m_vault->lock();
        QMetaObject::invokeMethod(this, [this, generation] {
            if (generation != m_generation) return;
            m_busy = false;
            m_locking = false;
            Q_EMIT changed();
        });
    });
}

void PasswordModel::unlock(const QString &password, const QJSValue &done)
{
    submit([password](Keyring &vault) { return vault.unlock(password); }, done, true);
}

void PasswordModel::save(const QVariantMap &values, const QJSValue &done)
{
    submit([values](Keyring &vault) {
        const auto path = vault.save(values);
        const auto code = QStringLiteral("verificationCode");
        if (!path.isEmpty() && values.contains(code) && !vault.setCode(path, values.value(code).toString()))
            return QString();
        return path;
    }, done);
}

void PasswordModel::importCsv(const QString &file, const QJSValue &done)
{
    submit([file](Keyring &vault) { return vault.importCsv(file); }, done);
}

void PasswordModel::exportCsv(const QString &file, const QJSValue &done)
{
    submit([file](Keyring &vault) { return vault.exportCsv(file); }, done);
}

void PasswordModel::remove(const QString &path)
{
    submit([path](Keyring &vault) { vault.remove(path); return true; });
}

void PasswordModel::recover(const QString &path)
{
    submit([path](Keyring &vault) { vault.recover(path); return true; });
}

void PasswordModel::erase(const QString &path)
{
    submit([path](Keyring &vault) { vault.erase(path); return true; });
}
