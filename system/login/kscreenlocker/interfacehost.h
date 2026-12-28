/*
    SPDX-FileCopyrightText: 2026 WaveOS contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QAbstractListModel>
#include <QDeadlineTimer>
#include <QQmlPropertyMap>
#include <QRect>
#include <QTimer>
#include <QUrl>
#include <QVariantList>

#include <optional>

class PamAuthenticators;
class QQmlContext;
class QQmlEngine;
class QQuickWindow;
struct wl_callback;

// The lock screen is the login interface: the same QML the display manager's greeter
// runs, compiled into this binary too. That QML was written against the objects SDDM's
// greeter provides, so everything here stands in for one of them, under the same name
// and with the same properties, backed by what a screen locker has instead: one account,
// already signed in, and PAM to check its password.
namespace LoginInterface
{
QUrl mainScript();

// `config`: the interface's settings, then /etc/sddm/login.conf laid over them.
class Settings : public QQmlPropertyMap
{
    Q_OBJECT
public:
    explicit Settings(QObject *parent = nullptr);

    Q_INVOKABLE QString stringValue(const QString &key) const;
    Q_INVOKABLE int intValue(const QString &key) const;
    Q_INVOKABLE qreal realValue(const QString &key) const;
    Q_INVOKABLE bool boolValue(const QString &key) const;

private:
    void load(const QString &path);
};

// `userModel`: the one account that locked the screen.
class Accounts : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int count READ count CONSTANT)
    Q_PROPERTY(int lastIndex READ lastIndex CONSTANT)
    Q_PROPERTY(QString lastUser READ lastUser CONSTANT)
public:
    // The roles of SDDM's user model, at the same numbers.
    enum Role {
        NameRole = Qt::UserRole + 1,
        RealNameRole,
        HomeDirRole,
        IconRole,
        NeedsPasswordRole,
    };

    explicit Accounts(QObject *parent = nullptr);

    int count() const;
    int lastIndex() const;
    QString lastUser() const;

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

private:
    QString m_name;
    QString m_realName;
    QString m_homeDir;
    QString m_icon;
};

// `sessionModel`: a locked screen has no session to choose.
class Sessions : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int lastIndex READ lastIndex CONSTANT)
public:
    using QAbstractListModel::QAbstractListModel;

    int lastIndex() const;
    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
};

// `sddm`: where the interface sends the password and hears how it went.
class Authentication : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString currentUser MEMBER m_currentUser NOTIFY currentUserChanged)
    // Powering off from a locked screen would discard the session behind it.
    Q_PROPERTY(bool canPowerOff READ never CONSTANT)
    Q_PROPERTY(bool canReboot READ never CONSTANT)
    Q_PROPERTY(bool canSuspend READ never CONSTANT)
    Q_PROPERTY(bool canHibernate READ never CONSTANT)
    Q_PROPERTY(bool canHybridSleep READ never CONSTANT)
public:
    Authentication(PamAuthenticators *authenticators, QObject *parent);

    bool never() const;

public Q_SLOTS:
    void login(const QString &user, const QString &password, int sessionIndex);

Q_SIGNALS:
    void loginSucceeded();
    void loginFailed();
    void informationMessage(const QString &message);
    void currentUserChanged();
    // The interface has had time to leave the screen: the locker can go.
    void finished();

private:
    void begin();
    void answerPrompt();

    PamAuthenticators *const m_authenticators;
    QString m_currentUser;
    // A password typed before PAM has asked for it.
    std::optional<QByteArray> m_waitingPassword;
    // This attempt's question has come, and has not been answered.
    bool m_asked = false;
    // Until when a password is refused unread, one before it having been wrong.
    QDeadlineTimer m_notBefore{0};
    QTimer m_again;
};

// `keyboard`: layouts are the compositor's business while the session is running.
class Keyboard : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool enabled READ no CONSTANT)
    Q_PROPERTY(bool capsLock READ no CONSTANT)
    Q_PROPERTY(bool numLock READ no CONSTANT)
    Q_PROPERTY(int currentLayout READ currentLayout CONSTANT)
    Q_PROPERTY(QVariantList layouts READ layouts CONSTANT)
public:
    using QObject::QObject;

    bool no() const;
    int currentLayout() const;
    QVariantList layouts() const;
};

// `screenModel`: each view covers exactly one screen, so that is the only geometry.
class Screens : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int primary READ primary NOTIFY primaryChanged)
public:
    explicit Screens(QQuickWindow *view);

    int primary() const;
    Q_INVOKABLE QRect geometry(int index) const;

Q_SIGNALS:
    // Also emitted when the view is resized: it is what the interface re-reads geometry on.
    void primaryChanged();

private:
    QQuickWindow *const m_view;
};

// Sees that a locked screen shows something. A lock screen has been found black and deaf to the
// password, its process alive and at rest: nothing would ever have changed it. Where its window
// is not on the screen, has drawn nothing, or is told nothing by the window manager, for half a
// minute, this process ends with an error. The locker takes that as a crash: it starts another,
// and the screen stays locked.
class Presence : public QObject
{
    Q_OBJECT
public:
    explicit Presence(QQuickWindow *view);
    ~Presence() override;

private:
    void look();
    void ask();

    QQuickWindow *const m_view;
    QTimer m_timer;
    bool m_drawn = false;
    // A question the window manager has not answered yet.
    wl_callback *m_question = nullptr;
    int m_missed = 0;
};

// Gives a view everything the interface expects to find. The returned object reports
// when the screen may be unlocked.
Authentication *install(QQuickWindow *view, QQmlEngine *engine, QQmlContext *context, PamAuthenticators *authenticators);
}
