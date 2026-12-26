#include "TextEdit.h"

#include <KWindowSystem>

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQuickWindow>
#include <QSettings>
#include <QStandardPaths>
#include <QTimer>

namespace
{
const QString busName = QStringLiteral("org.waveos.TextEdit");
const QString busPath = QStringLiteral("/TextEdit");
}

TextEdit::TextEdit(QQmlApplicationEngine *engine, QObject *parent)
    : QObject(parent)
    , m_engine(engine)
{
}

bool TextEdit::claim()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        return true;
    }
    if (!bus.registerService(busName)) {
        return false;
    }
    bus.registerObject(busPath, this, QDBusConnection::ExportScriptableSlots);
    return true;
}

bool TextEdit::handOver(const QStringList &urls)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.interface()->isServiceRegistered(busName)) {
        return false;
    }
    QDBusMessage request = QDBusMessage::createMethodCall(busName, busPath, busName, QStringLiteral("Open"));
    request.setArguments({urls, qEnvironmentVariable("XDG_ACTIVATION_TOKEN")});
    const QDBusMessage reply = bus.call(request, QDBus::Block, 5000);
    return reply.type() == QDBusMessage::ReplyMessage;
}

QString TextEdit::urlFromArgument(const QString &argument)
{
    if (argument.isEmpty()) {
        return {};
    }
    const QUrl asUrl(argument);
    if (asUrl.isValid() && asUrl.scheme() == QLatin1String("file")) {
        return asUrl.toString();
    }
    QString path = argument;
    if (path == QLatin1String("~") || path.startsWith(QLatin1String("~/"))) {
        path.replace(0, 1, QDir::homePath());
    }
    return QUrl::fromLocalFile(QFileInfo(path).absoluteFilePath()).toString();
}

QString TextEdit::nextUntitledName()
{
    ++m_untitled;
    return m_untitled == 1 ? QStringLiteral("Untitled") : QStringLiteral("Untitled %1").arg(m_untitled);
}

QUrl TextEdit::documentsFolder() const
{
    return QUrl::fromLocalFile(QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation));
}

bool TextEdit::preference(const char *key, bool fallback) const
{
    return QSettings().value(QStringLiteral("Substitutions/") + QLatin1String(key), fallback).toBool();
}

void TextEdit::setPreference(const char *key, bool on)
{
    QSettings settings;
    const QString name = QStringLiteral("Substitutions/") + QLatin1String(key);
    if (settings.contains(name) && settings.value(name).toBool() == on) {
        return;
    }
    settings.setValue(name, on);
    Q_EMIT preferencesChanged();
}

QVariantMap TextEdit::replacements() const
{
    QSettings settings;
    settings.beginGroup(QStringLiteral("TextReplacements"));
    QVariantMap all;
    for (const QString &key : settings.childKeys()) {
        all.insert(key, settings.value(key));
    }
    if (all.isEmpty()) {
        all.insert(QStringLiteral("omw"), QStringLiteral("On my way!"));
    }
    return all;
}

int TextEdit::windowCount() const
{
    int count = 0;
    for (const auto &window : m_windows) {
        count += window ? 1 : 0;
    }
    return count;
}

void TextEdit::openDocument(const QString &url)
{
    // A file that is open already: its window.
    if (!url.isEmpty()) {
        const QUrl wanted(url);
        for (const auto &window : std::as_const(m_windows)) {
            if (window && window->property("fileUrl").toUrl() == wanted) {
                activate(window);
                return;
            }
        }
    }
    QQmlComponent component(m_engine, QStringLiteral("WaveOSTextEdit"), QStringLiteral("DocumentWindow"));
    QObject *made = component.createWithInitialProperties({{QStringLiteral("startUrl"), url}});
    auto *window = qobject_cast<QQuickWindow *>(made);
    if (!window) {
        qWarning() << component.errors();
        delete made;
        return;
    }
    m_windows.append(window);
    // Gone once it is really closed: a close the window turns down (unsaved changes, which
    // it asks about first) leaves it shown.
    connect(window, &QWindow::visibleChanged, window, [window](bool visible) {
        if (!visible) {
            window->deleteLater();
        }
    }, Qt::QueuedConnection);
    connect(window, &QObject::destroyed, this, &TextEdit::quitWhenDone, Qt::QueuedConnection);
}

void TextEdit::quitWhenDone()
{
    if (windowCount() == 0) {
        QCoreApplication::quit();
    }
}

void TextEdit::activate(QQuickWindow *window)
{
    if (!window) {
        return;
    }
    window->show();
    window->raise();
    KWindowSystem::activateWindow(window);
}

void TextEdit::Open(const QStringList &urls, const QString &activationToken)
{
    if (!activationToken.isEmpty()) {
        KWindowSystem::setCurrentXdgActivationToken(activationToken);
    }
    const int before = m_windows.size();
    if (urls.isEmpty()) {
        openDocument();
    } else {
        for (const QString &url : urls) {
            openDocument(url);
        }
    }
    for (int i = before; i < m_windows.size(); ++i) {
        QPointer<QQuickWindow> window = m_windows.at(i);
        QTimer::singleShot(0, this, [this, window] {
            activate(window);
        });
    }
}
