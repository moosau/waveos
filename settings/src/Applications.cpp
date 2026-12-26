#include "Applications.h"

#include <KApplicationTrader>
#include <KConfigGroup>
#include <KDesktopFile>
#include <KService>
#include <KSharedConfig>

#include <QCollator>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>
#include <QVariantMap>

#include <algorithm>

namespace
{
// A kind of thing an app opens, the types of file or link that make it up, and what it
// is called on WaveOS's Default apps list. The first type is the one asked about.
struct Kind {
    const char *kind;
    const char *title;
    QStringList types;
};

const QList<Kind> &kinds()
{
    static const QList<Kind> list = {
        {"browser", "Web browser", {QStringLiteral("x-scheme-handler/https"), QStringLiteral("x-scheme-handler/http"), QStringLiteral("text/html"), QStringLiteral("application/xhtml+xml")}},
        {"mail", "Email", {QStringLiteral("x-scheme-handler/mailto")}},
        {"files", "Files", {QStringLiteral("inode/directory")}},
        {"terminal", "Terminal", {}},
        {"text", "Text editor", {QStringLiteral("text/plain")}},
        {"pdf", "PDF documents", {QStringLiteral("application/pdf")}},
        {"images", "Pictures", {QStringLiteral("image/png"), QStringLiteral("image/jpeg"), QStringLiteral("image/gif"), QStringLiteral("image/webp")}},
        {"music", "Music", {QStringLiteral("audio/mpeg"), QStringLiteral("audio/flac"), QStringLiteral("audio/ogg"), QStringLiteral("audio/x-wav")}},
        {"video", "Videos", {QStringLiteral("video/mp4"), QStringLiteral("video/x-matroska"), QStringLiteral("video/webm")}},
    };
    return list;
}

QVariantMap describe(const KService::Ptr &service)
{
    return QVariantMap{
        {QStringLiteral("id"), service->storageId()},
        {QStringLiteral("name"), service->name()},
        {QStringLiteral("icon"), service->icon()},
    };
}

QString autostartFolder()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/autostart");
}

KService::List terminals()
{
    return KApplicationTrader::query([](const KService::Ptr &service) {
        return service->categories().contains(QStringLiteral("TerminalEmulator"));
    });
}
}

Applications::Applications(QObject *parent)
    : QObject(parent)
{
    const KService::List apps = KApplicationTrader::query([](const KService::Ptr &service) {
        return !service->noDisplay() && service->isApplication();
    });
    for (const KService::Ptr &service : apps) {
        m_all.append(describe(service));
    }
    QCollator collator;
    std::sort(m_all.begin(), m_all.end(), [&collator](const QVariant &a, const QVariant &b) {
        return collator.compare(a.toMap().value(QStringLiteral("name")).toString(), b.toMap().value(QStringLiteral("name")).toString()) < 0;
    });
}

QVariantList Applications::all() const
{
    return m_all;
}

QVariantMap Applications::info(const QString &desktopEntry) const
{
    KService::Ptr service = KService::serviceByDesktopName(desktopEntry);
    if (!service) {
        service = KService::serviceByStorageId(desktopEntry);
    }
    if (!service) {
        return QVariantMap{{QStringLiteral("id"), desktopEntry}, {QStringLiteral("name"), desktopEntry}, {QStringLiteral("icon"), QStringLiteral("application-x-executable")}};
    }
    return describe(service);
}

QVariantList Applications::defaults() const
{
    QVariantList list;
    for (const Kind &kind : kinds()) {
        KService::List choices;
        QString current;
        if (QLatin1String(kind.kind) == QLatin1String("terminal")) {
            choices = terminals();
            const KConfigGroup general = KSharedConfig::openConfig()->group(QStringLiteral("General"));
            current = general.readEntry("TerminalService", QString());
            if (current.isEmpty() && !choices.isEmpty()) {
                current = choices.first()->storageId();
            }
        } else {
            choices = KApplicationTrader::queryByMimeType(kind.types.first());
            const KService::Ptr preferred = KApplicationTrader::preferredService(kind.types.first());
            current = preferred ? preferred->storageId() : QString();
        }
        QVariantList named;
        bool currentListed = false;
        for (const KService::Ptr &service : std::as_const(choices)) {
            // The one in use is listed even when its entry is hidden from menus (Okular
            // has one hidden entry a type of file), so the field names it.
            const bool isCurrent = service->storageId() == current;
            if (!service->noDisplay() || isCurrent) {
                named.append(describe(service));
                currentListed = currentListed || isCurrent;
            }
        }
        if (!currentListed && !current.isEmpty()) {
            if (const KService::Ptr service = KService::serviceByStorageId(current)) {
                named.prepend(describe(service));
            }
        }
        list.append(QVariantMap{
            {QStringLiteral("kind"), QString::fromLatin1(kind.kind)},
            {QStringLiteral("title"), QString::fromLatin1(kind.title)},
            {QStringLiteral("current"), current},
            {QStringLiteral("choices"), named},
        });
    }
    return list;
}

void Applications::setDefault(const QString &kindName, const QString &id)
{
    const KService::Ptr service = KService::serviceByStorageId(id);
    if (!service) {
        return;
    }
    for (const Kind &kind : kinds()) {
        if (QLatin1String(kind.kind) != kindName) {
            continue;
        }
        if (kindName == QLatin1String("terminal")) {
            KConfigGroup general = KSharedConfig::openConfig()->group(QStringLiteral("General"));
            general.writeEntry("TerminalApplication", service->exec(), KConfigBase::Persistent | KConfigBase::Notify);
            general.writeEntry("TerminalService", service->storageId(), KConfigBase::Persistent | KConfigBase::Notify);
            general.sync();
        } else {
            for (const QString &type : kind.types) {
                KApplicationTrader::setPreferredService(type, service);
            }
            if (kindName == QLatin1String("browser")) {
                // KDE's own apps ask kdeglobals which browser to open a link in.
                KConfigGroup general = KSharedConfig::openConfig()->group(QStringLiteral("General"));
                general.writeEntry("BrowserApplication", service->storageId(), KConfigBase::Persistent | KConfigBase::Notify);
                general.sync();
            }
        }
        Q_EMIT defaultsChanged();
        return;
    }
}

QVariantList Applications::loginItems() const
{
    QVariantList list;
    const QFileInfoList files = QDir(autostartFolder()).entryInfoList({QStringLiteral("*.desktop")}, QDir::Files, QDir::Name);
    for (const QFileInfo &file : files) {
        const KDesktopFile entry(file.absoluteFilePath());
        const KConfigGroup group = entry.desktopGroup();
        list.append(QVariantMap{
            {QStringLiteral("file"), file.absoluteFilePath()},
            {QStringLiteral("name"), entry.readName().isEmpty() ? file.completeBaseName() : entry.readName()},
            {QStringLiteral("icon"), entry.readIcon().isEmpty() ? QStringLiteral("application-x-executable") : entry.readIcon()},
            {QStringLiteral("enabled"), !group.readEntry("Hidden", false)},
        });
    }
    return list;
}

void Applications::addLoginItem(const QString &id)
{
    const KService::Ptr service = KService::serviceByStorageId(id);
    if (!service) {
        return;
    }
    QDir().mkpath(autostartFolder());
    const QString target = autostartFolder() + QLatin1Char('/') + QFileInfo(service->entryPath()).fileName();
    QFile::remove(target);
    QFile::copy(service->entryPath(), target);
    QFile::setPermissions(target, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ReadGroup | QFileDevice::ReadOther);
    Q_EMIT loginItemsChanged();
}

void Applications::removeLoginItem(const QString &file)
{
    // Only what is in this account's own list.
    if (QFileInfo(file).absolutePath() == autostartFolder()) {
        QFile::remove(file);
    }
    Q_EMIT loginItemsChanged();
}

void Applications::setLoginItemEnabled(const QString &file, bool enabled)
{
    if (QFileInfo(file).absolutePath() != autostartFolder()) {
        return;
    }
    KDesktopFile entry(file);
    KConfigGroup group = entry.desktopGroup();
    group.writeEntry("Hidden", !enabled);
    group.sync();
    Q_EMIT loginItemsChanged();
}
