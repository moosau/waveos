#pragma once

#include <QObject>
#include <QVariantList>

// The apps on the computer, as the desktop's app database (KService) knows them: which
// one opens each kind of thing by default, and which open by themselves at login.
class Applications : public QObject
{
    Q_OBJECT
    // [{id, name, icon}] every app a person can start, by name.
    Q_PROPERTY(QVariantList all READ all CONSTANT)
    // [{kind, title, current, choices: [{id, name, icon}]}] one per kind of thing.
    Q_PROPERTY(QVariantList defaults READ defaults NOTIFY defaultsChanged)
    // [{file, id, name, icon, enabled}] what opens at login.
    Q_PROPERTY(QVariantList loginItems READ loginItems NOTIFY loginItemsChanged)

public:
    explicit Applications(QObject *parent = nullptr);

    QVariantList all() const;
    QVariantList defaults() const;
    QVariantList loginItems() const;

    // The name and icon of the app with this desktop entry name ("org.kde.dolphin").
    Q_INVOKABLE QVariantMap info(const QString &desktopEntry) const;

    Q_INVOKABLE void setDefault(const QString &kind, const QString &id);

    Q_INVOKABLE void addLoginItem(const QString &id);
    Q_INVOKABLE void removeLoginItem(const QString &file);
    Q_INVOKABLE void setLoginItemEnabled(const QString &file, bool enabled);

Q_SIGNALS:
    void defaultsChanged();
    void loginItemsChanged();

private:
    QVariantList m_all;
};
