#include "DockStore.h"

#include <KConfigGroup>
#include <KService>
#include <KServiceAction>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusServiceWatcher>
#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QWindow>

#include <cmath>
#include <utility>

namespace
{
const QString general = QStringLiteral("General");
const QString launchersKey = QStringLiteral("launchers");
const QString recentsKey = QStringLiteral("recents");
// More are kept than the Dock shows, for when some of them are kept in it or open.
const int recentsKept = 10;
// The apps a new account's Dock has, after Files and Apps: the original WaveOS
// arrangement of the apps that ship with the desktop.
const QStringList kept = {
    QStringLiteral("applications:firefox_firefox.desktop"),
    QStringLiteral("applications:org.waveos.Store.desktop"),
    QStringLiteral("applications:org.waveos.Photos.desktop"),
    QStringLiteral("applications:org.waveos.Calendar.desktop"),
    QStringLiteral("applications:org.waveos.Notes.desktop"),
    QStringLiteral("applications:org.waveos.Calculator.desktop"),
    QStringLiteral("applications:org.waveos.Music.desktop"),
    QStringLiteral("applications:org.waveos.TextEdit.desktop"),
    QStringLiteral("applications:org.waveos.Clock.desktop"),
    QStringLiteral("applications:org.kde.konsole.desktop"),
    QStringLiteral("applications:org.waveos.Preview.desktop"),
    QStringLiteral("applications:org.waveos.Weather.desktop"),
    QStringLiteral("applications:waveos-settings.desktop"),
};

QString configFile()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/waveosdockrc");
}

QString trashFiles()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/Trash/files");
}

KService::Ptr serviceOf(const QUrl &launcher)
{
    if (launcher.scheme() == QLatin1String("applications")) {
        return KService::serviceByStorageId(launcher.path());
    }
    return launcher.isLocalFile() ? KService::serviceByDesktopPath(launcher.toLocalFile()) : KService::Ptr();
}
}

DockStore::DockStore(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(QStringLiteral("waveosdockrc"), KConfig::NoGlobals))
{
    if (!m_config->group(general).hasKey(launchersKey)) {
        adopt();
    }
    connect(&m_watch, &QFileSystemWatcher::fileChanged, this, &DockStore::reload);
    connect(&m_watch, &QFileSystemWatcher::directoryChanged, this, [this](const QString &path) {
        if (path == QFileInfo(configFile()).path()) {
            // The file may have been put in the old one's place.
            if (!m_watch.files().contains(configFile())) {
                reload();
            }
        } else {
            countTrash();
        }
    });
    rewatch();
    countTrash();

    // Apps publish a count or progress for their icon as Unity's launcher took it.
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect({}, {}, QStringLiteral("com.canonical.Unity.LauncherEntry"), QStringLiteral("Update"), this,
                SLOT(update(QString, QMap<QString, QVariant>)));
    // Some publish only while this name is taken.
    bus.registerService(QStringLiteral("com.canonical.Unity"));
    auto *gone = new QDBusServiceWatcher(this);
    gone->setConnection(bus);
    gone->setWatchMode(QDBusServiceWatcher::WatchForUnregistration);
    gone->setObjectName(QStringLiteral("gone"));
    connect(gone, &QDBusServiceWatcher::serviceUnregistered, this, [this, gone](const QString &service) {
        gone->removeWatchedService(service);
        if (m_badges.remove(m_senders.take(service))) {
            Q_EMIT badgesChanged();
        }
    });
}

// The first time, the Dock takes over the settings of the one it follows, which was a
// widget of Plasma's: the apps kept in it, its size and the rest. They are in Plasma's own
// file while that panel is there; once it has been taken away, which may come first, in the
// copy made then (desktop/apply-layout.sh).
void DockStore::adopt()
{
    KConfigGroup ours = m_config->group(general);
    const std::pair<QString, QString> places[] = {
        {QStringLiteral("plasma-org.kde.plasma.desktop-appletsrc"), QStringLiteral("plasmashellrc")},
        {QStringLiteral("waveos/dock-before"), QStringLiteral("waveos/dock-before-panels")},
    };
    for (const auto &[widgets, panels] : places) {
        if (adoptFrom(widgets, panels)) {
            break;
        }
    }
    if (!ours.hasKey(launchersKey)) {
        ours.writeEntry(launchersKey, kept);
    }
    m_config->sync();
}

bool DockStore::adoptFrom(const QString &widgets, const QString &panels)
{
    KConfigGroup ours = m_config->group(general);
    const KConfig plasma(widgets, KConfig::NoGlobals);
    const KConfigGroup containments = plasma.group(QStringLiteral("Containments"));
    for (const QString &containment : containments.groupList()) {
        const KConfigGroup applets = containments.group(containment).group(QStringLiteral("Applets"));
        for (const QString &applet : applets.groupList()) {
            if (applets.group(applet).readEntry("plugin") != QLatin1String("PearDock")) {
                continue;
            }
            const KConfigGroup old = applets.group(applet).group(QStringLiteral("Configuration")).group(general);
            ours.writeEntry(launchersKey, old.readEntry(launchersKey, kept));
            for (const char *key : {"iconSize", "magnification", "showIndicators", "animateLaunch", "stackSortBy", "stackDisplayAs", "stackViewAs"}) {
                if (old.hasKey(key)) {
                    ours.writeEntry(key, old.readEntry(key));
                }
            }
            const int edge = containments.group(containment).readEntry("location", 4);
            ours.writeEntry("position", edge == 5 ? "left" : edge == 6 ? "right" : "bottom");
            const KConfig views(panels, KConfig::NoGlobals);
            ours.writeEntry("autoHide",
                            views.group(QStringLiteral("PlasmaViews")).group(QStringLiteral("Panel ") + containment).readEntry("panelVisibility", 0) == 1);
            return true;
        }
    }
    return false;
}

void DockStore::rewatch()
{
    const QString file = configFile();
    m_watch.addPath(QFileInfo(file).path());
    if (QFile::exists(file) && !m_watch.files().contains(file)) {
        m_watch.addPath(file);
    }
    if (QFile::exists(trashFiles())) {
        m_watch.addPath(trashFiles());
    }
}

void DockStore::reload()
{
    rewatch();
    m_config->reparseConfiguration();
    ++m_revision;
    Q_EMIT changed();
}

QVariant DockStore::read(const QString &key, const QVariant &fallback) const
{
    const KConfigGroup values = m_config->group(general);
    if (!values.hasKey(key)) {
        return fallback;
    }
    // A number from QML may come as a whole one where the setting is not.
    if (fallback.typeId() == QMetaType::Int || fallback.typeId() == QMetaType::Double) {
        return values.readEntry(key, fallback.toDouble());
    }
    return values.readEntry(key, fallback);
}

void DockStore::write(const QString &key, const QVariant &value)
{
    m_config->group(general).writeEntry(key, value);
    m_config->sync();
    ++m_revision;
    Q_EMIT changed();
}

QStringList DockStore::launchers() const
{
    return m_config->group(general).readEntry(launchersKey, kept);
}

void DockStore::setLaunchers(const QStringList &launchers)
{
    if (launchers != this->launchers()) {
        write(launchersKey, launchers);
    }
}

QStringList DockStore::recents() const
{
    return m_config->group(general).readEntry(recentsKey, QStringList());
}

void DockStore::remember(const QString &launcher)
{
    QStringList list = recents();
    if (!launcher.startsWith(QLatin1String("applications:")) || (!list.isEmpty() && list.constFirst() == launcher)) {
        return;
    }
    list.removeAll(launcher);
    list.prepend(launcher);
    write(recentsKey, list.mid(0, recentsKept));
}

void DockStore::forget(const QString &launcher)
{
    QStringList list = recents();
    if (list.removeAll(launcher) > 0) {
        write(recentsKey, list);
    }
}

QVariantMap DockStore::about(const QUrl &launcher) const
{
    const KService::Ptr service = serviceOf(launcher);
    if (!service || service->noDisplay()) {
        return {};
    }
    return {{QStringLiteral("name"), service->name()}, {QStringLiteral("icon"), service->icon()}};
}

void DockStore::start(const QUrl &launcher) const
{
    const QString path = entryPath(launcher);
    if (!path.isEmpty()) {
        QProcess::startDetached(QStringLiteral("kioclient"), {QStringLiteral("exec"), path});
    }
}

void DockStore::setInputArea(QWindow *window, const QRect &area) const
{
    if (window) {
        window->setMask(area.isEmpty() ? QRegion() : QRegion(area));
    }
}

void DockStore::run(const QString &program, const QStringList &arguments) const
{
    QProcess::startDetached(program, arguments);
}

void DockStore::countTrash()
{
    const int count = QDir(trashFiles()).entryList(QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot).size();
    if (count != m_trashCount) {
        m_trashCount = count;
        Q_EMIT trashChanged();
    }
}

void DockStore::moveToTrash(const QList<QUrl> &urls)
{
    if (urls.isEmpty()) {
        return;
    }
    QStringList arguments{QStringLiteral("move")};
    for (const QUrl &url : urls) {
        arguments << url.toString(QUrl::FullyEncoded);
    }
    arguments << QStringLiteral("trash:/");
    auto *move = new QProcess(this);
    connect(move, &QProcess::finished, this, [this, move] {
        move->deleteLater();
        // The first thing ever thrown away makes the folder, which is then watched.
        rewatch();
        countTrash();
    });
    move->start(QStringLiteral("kioclient"), arguments);
}

void DockStore::emptyTrash()
{
    auto *empty = new QProcess(this);
    connect(empty, &QProcess::finished, this, [this, empty] {
        empty->deleteLater();
        countTrash();
    });
    empty->start(QStringLiteral("ktrash6"), {QStringLiteral("--empty")});
}

bool DockStore::isApplication(const QUrl &url) const
{
    const KService::Ptr service = serviceOf(url);
    return service && service->isApplication();
}

QVariantList DockStore::actions(const QUrl &launcher) const
{
    QVariantList list;
    if (const KService::Ptr service = serviceOf(launcher)) {
        for (const KServiceAction &action : service->actions()) {
            if (!action.noDisplay() && !action.isSeparator()) {
                list << QVariantMap{{QStringLiteral("name"), action.text()}, {QStringLiteral("id"), action.name()}};
            }
        }
    }
    return list;
}

void DockStore::doAction(const QUrl &launcher, const QString &id) const
{
    const KService::Ptr service = serviceOf(launcher);
    if (!service) {
        return;
    }
    for (const KServiceAction &action : service->actions()) {
        if (action.name() != id) {
            continue;
        }
        QStringList command = QProcess::splitCommand(action.exec());
        // The places for files, which there are none of.
        command.removeIf([](const QString &part) {
            return part.size() == 2 && part.startsWith(QLatin1Char('%'));
        });
        if (!command.isEmpty()) {
            QProcess::startDetached(command.takeFirst(), command);
        }
        return;
    }
}

QString DockStore::entryPath(const QUrl &launcher) const
{
    const KService::Ptr service = serviceOf(launcher);
    if (!service) {
        return {};
    }
    const QString path = service->entryPath();
    return QFileInfo(path).isAbsolute() ? path : QStandardPaths::locate(QStandardPaths::ApplicationsLocation, path);
}

void DockStore::update(const QString &uri, const QMap<QString, QVariant> &properties)
{
    QString id = uri;
    if (id.startsWith(QLatin1String("application://"))) {
        id = id.mid(14);
    }
    const KService::Ptr service = KService::serviceByStorageId(id);
    if (!service) {
        return;
    }
    id = service->storageId();
    if (calledFromDBus()) {
        const QString sender = message().service();
        m_senders.insert(sender, id);
        findChild<QDBusServiceWatcher *>(QStringLiteral("gone"))->addWatchedService(sender);
    }
    QVariantMap badge = m_badges.value(id).toMap();
    for (auto it = properties.cbegin(); it != properties.cend(); ++it) {
        if (it.key() == QLatin1String("count")) {
            badge.insert(QStringLiteral("count"), it->toLongLong());
        } else if (it.key() == QLatin1String("count-visible")) {
            badge.insert(QStringLiteral("countVisible"), it->toBool());
        } else if (it.key() == QLatin1String("progress")) {
            const double progress = it->toDouble();
            badge.insert(QStringLiteral("progress"), std::isfinite(progress) ? qBound(0.0, progress, 1.0) : 0.0);
        } else if (it.key() == QLatin1String("progress-visible")) {
            badge.insert(QStringLiteral("progressVisible"), it->toBool());
        } else if (it.key() == QLatin1String("urgent")) {
            badge.insert(QStringLiteral("urgent"), it->toBool());
        }
    }
    m_badges.insert(id, badge);
    Q_EMIT badgesChanged();
}
