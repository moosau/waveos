/*
    SPDX-FileCopyrightText: 2026 WaveOS contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "interfacehost.h"

#include "NetworkStatus.h"
#include "PowerStatus.h"
#include "UserWallpapers.h"
#include "pamauthenticators.h"

#include <KUser>

#include <QFileInfo>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QSettings>
#include <QTimer>

#include <unistd.h>
#include <wayland-client.h>

using namespace Qt::Literals;

namespace LoginInterface
{
static const QString s_resources = u":/theme"_s;
static const QString s_resourcesUrl = u"qrc:/theme"_s;
// Shared with the display manager's greeter, so one file restyles both screens.
static const QString s_overrides = u"/etc/sddm/login.conf"_s;
// Long enough for the interface to blur out before the locker's window goes.
static const int s_leaveMs = 260;
// How long over the time a wrong password costs, and how long until a start is tried again.
static const std::chrono::milliseconds s_margin{100};
static const std::chrono::milliseconds s_retryMs{200};
// How often a lock screen is looked at, and how many times in a row it may be found missing.
// Counted in looks and not by the clock: where the whole computer stood still, so did this.
static const std::chrono::seconds s_lookEvery{5};
static const int s_mayMiss = 6;

QUrl mainScript()
{
    return QUrl(s_resourcesUrl + u"/Main.qml"_s);
}

Settings::Settings(QObject *parent)
    : QQmlPropertyMap(this, parent)
{
    load(s_resources + u"/theme.conf"_s);
    load(s_overrides);

    // Nothing to pick between and nothing to power off while a session is locked.
    for (const QString &menu : {u"Session"_s, u"Layout"_s, u"Keyboard"_s, u"Power"_s}) {
        insert(u"LoginScreen.MenuArea.%1/display"_s.arg(menu), u"false"_s);
    }
}

void Settings::load(const QString &path)
{
    const QSettings file(path, QSettings::IniFormat);
    for (const QString &key : file.allKeys()) {
        insert(key, file.value(key));
    }
}

QString Settings::stringValue(const QString &key) const
{
    return value(key).toString();
}

int Settings::intValue(const QString &key) const
{
    return value(key).toInt();
}

qreal Settings::realValue(const QString &key) const
{
    return value(key).toReal();
}

bool Settings::boolValue(const QString &key) const
{
    return value(key).toBool();
}

Accounts::Accounts(QObject *parent)
    : QAbstractListModel(parent)
{
    const KUser user;
    // ~/.face is the picture chosen in Settings. faceIconPath() prefers the
    // silhouette at ~/.face.icon, which is what the login screen kept showing.
    QString picture = user.homeDir() + QStringLiteral("/.face");
    if (!QFileInfo::exists(picture)) {
        picture = user.faceIconPath();
    }

    m_name = user.loginName();
    m_realName = user.property(KUser::FullName).toString();
    m_homeDir = user.homeDir();
    // Left empty when there is no picture; the interface then picks its own stand-in.
    m_icon = picture.isEmpty() ? QString() : QUrl::fromLocalFile(picture).toString();
}

int Accounts::count() const
{
    return 1;
}

int Accounts::lastIndex() const
{
    return 0;
}

QString Accounts::lastUser() const
{
    return m_name;
}

int Accounts::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : count();
}

QVariant Accounts::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() != 0) {
        return QVariant();
    }

    switch (role) {
    case NameRole:
        return m_name;
    case RealNameRole:
        return m_realName;
    case HomeDirRole:
        return m_homeDir;
    case IconRole:
        return m_icon;
    case NeedsPasswordRole:
        return true;
    default:
        return QVariant();
    }
}

QHash<int, QByteArray> Accounts::roleNames() const
{
    return {
        {NameRole, "name"},
        {RealNameRole, "realName"},
        {HomeDirRole, "homeDir"},
        {IconRole, "icon"},
        {NeedsPasswordRole, "needsPassword"},
    };
}

int Sessions::lastIndex() const
{
    return 0;
}

int Sessions::rowCount(const QModelIndex &) const
{
    return 0;
}

QVariant Sessions::data(const QModelIndex &, int) const
{
    return QVariant();
}

Authentication::Authentication(PamAuthenticators *authenticators, QObject *parent)
    : QObject(parent)
    , m_authenticators(authenticators)
{
    // Asked before this screen was there: one that took the place of another, which had been
    // given the password and went before the question came.
    m_asked = m_authenticators->state() == PamAuthenticators::Authenticating && !m_authenticators->promptForSecret().isEmpty();
    m_again.setSingleShot(true);
    connect(&m_again, &QTimer::timeout, this, &Authentication::begin);
    connect(m_authenticators, &PamAuthenticators::promptForSecretChanged, this, [this] {
        m_asked = true;
        answerPrompt();
    });
    // For a while after a wrong password another is not looked at, only refused.
    connect(m_authenticators, &PamAuthenticators::loginFailedDelayStarted, this,
            [this](PamAuthenticator::NoninteractiveAuthenticatorTypes what, PamAuthenticator *, uint microseconds) {
                if (what == PamAuthenticator::NoninteractiveAuthenticatorType::None) {
                    m_notBefore = QDeadlineTimer(std::chrono::milliseconds(microseconds / 1000) + s_margin);
                }
            });
    connect(m_authenticators, &PamAuthenticators::succeeded, this, [this] {
        Q_EMIT loginSucceeded();
        QTimer::singleShot(s_leaveMs, this, &Authentication::finished);
    });
    connect(m_authenticators, &PamAuthenticators::failed, this, [this](PamAuthenticator::NoninteractiveAuthenticatorTypes what) {
        // Only the password is the interface's concern; a fingerprint reader failing is not.
        if (what == PamAuthenticator::NoninteractiveAuthenticatorType::None) {
            m_waitingPassword.reset();
            m_asked = false;
            Q_EMIT loginFailed();
        }
    });
}

bool Authentication::never() const
{
    return false;
}

void Authentication::login(const QString &, const QString &password, int)
{
    m_waitingPassword = password.toUtf8();
    begin();
}

void Authentication::begin()
{
    if (!m_waitingPassword) {
        return;
    }
    if (m_authenticators->state() == PamAuthenticators::Idle) {
        if (!m_notBefore.hasExpired()) {
            m_again.start(std::chrono::ceil<std::chrono::milliseconds>(m_notBefore.remainingTimeAsDuration()));
            return;
        }
        // What was asked the last time still stands there, and is not this time's question.
        m_asked = false;
        m_authenticators->startAuthenticating();
        if (m_authenticators->state() == PamAuthenticators::Idle) {
            // In the first seconds of a lock that a touch still undoes, it does not start.
            m_again.start(s_retryMs);
            return;
        }
    }
    answerPrompt();
}

void Authentication::answerPrompt()
{
    // Only once it has been asked for: an answer that came before the question was lost where
    // the computer was busy, and then neither side said anything more. The right password,
    // after a wrong one, left the lock screen waiting for ever.
    if (!m_waitingPassword || !m_asked) {
        return;
    }
    m_asked = false;
    const QByteArray password = *m_waitingPassword;
    m_waitingPassword.reset();
    m_authenticators->respond(password);
}

bool Keyboard::no() const
{
    return false;
}

int Keyboard::currentLayout() const
{
    return 0;
}

QVariantList Keyboard::layouts() const
{
    return {};
}

Screens::Screens(QQuickWindow *view)
    : QObject(view)
    , m_view(view)
{
    connect(view, &QQuickWindow::widthChanged, this, &Screens::primaryChanged);
    connect(view, &QQuickWindow::heightChanged, this, &Screens::primaryChanged);
}

int Screens::primary() const
{
    return 0;
}

QRect Screens::geometry(int) const
{
    return QRect(QPoint(0, 0), m_view->size());
}

Presence::Presence(QQuickWindow *view)
    : QObject(view)
    , m_view(view)
{
    // The locker starts four in all for one lock and then no more, and every one after the
    // first draws with the processor alone, which this tells it by. Only the first may give up.
    if (qEnvironmentVariable("QT_QUICK_BACKEND") == u"software"_s) {
        return;
    }
    connect(view, &QQuickWindow::frameSwapped, this, [this] {
        m_drawn = true;
    }, static_cast<Qt::ConnectionType>(Qt::QueuedConnection | Qt::SingleShotConnection));
    connect(&m_timer, &QTimer::timeout, this, &Presence::look);
    m_timer.start(s_lookEvery);
    ask();
}

Presence::~Presence()
{
    if (m_question) {
        wl_callback_destroy(m_question);
    }
}

void Presence::ask()
{
    const auto wayland = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
    if (!wayland || !wayland->display()) {
        return;
    }
    static const wl_callback_listener answered = {[](void *data, wl_callback *question, uint32_t) {
        wl_callback_destroy(question);
        static_cast<Presence *>(data)->m_question = nullptr;
    }};
    m_question = wl_display_sync(wayland->display());
    wl_callback_add_listener(m_question, &answered, this);
}

void Presence::look()
{
    const bool heard = !m_question;
    if (heard) {
        ask();
    }
    if (m_view->isVisible() && m_drawn && heard) {
        m_missed = 0;
        return;
    }
    if (++m_missed < s_mayMiss) {
        return;
    }
    qWarning() << "The lock screen is not on the screen (window shown:" << m_view->isVisible() << "drawn:" << m_drawn << "window manager heard:" << heard
               << "); ending, for the locker to start another.";
    // At once: what is stuck could keep an orderly end from ever coming. Never 0, which unlocks.
    _exit(1);
}

Authentication *install(QQuickWindow *view, QQmlEngine *engine, QQmlContext *context, PamAuthenticators *authenticators)
{
    auto authentication = new Authentication(authenticators, view);
    new Presence(view);

    context->setContextProperty(u"config"_s, new Settings(view));
    context->setContextProperty(u"userModel"_s, new Accounts(view));
    context->setContextProperty(u"sessionModel"_s, new Sessions(view));
    context->setContextProperty(u"sddm"_s, authentication);
    context->setContextProperty(u"keyboard"_s, new Keyboard(view));
    context->setContextProperty(u"screenModel"_s, new Screens(view));
    context->setContextProperty(u"power"_s, new SDDM::PowerStatus(view));
    context->setContextProperty(u"network"_s, new SDDM::NetworkStatus(view));
    context->setContextProperty(u"wallpapers"_s, new SDDM::UserWallpapers(view));
    context->setContextProperty(u"primaryScreen"_s, true);

    // The interface carries its own virtual keyboard style.
    engine->addImportPath(s_resourcesUrl + u"/components"_s);

    return authentication;
}
}
