#include "Wallpapers.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMediaPlayer>
#include <QSaveFile>
#include <QStandardPaths>
#include <QVideoFrame>
#include <QVideoSink>

namespace
{
// The wallpapers that come with the system: one directory each, named as the wallpaper
// is (but see renamed), holding a picture called "light" and one called "dark".
const QString systemLibrary = QStringLiteral("/usr/share/waveos/wallpapers");
const QString lightName = QStringLiteral("light");
const QString darkName = QStringLiteral("dark");
// Those whose directory is not named as the wallpaper is now. None at present: the wallpaper
// is stored under the name it is shown by, and settings written before it was renamed are
// moved by desktop/forget-old-names.py; the lookup stays for any wallpaper that differs.
const QHash<QString, QString> &renamed()
{
    static const QHash<QString, QString> names;
    return names;
}

// What the account added, under its own data directory.
const QString accountLibrary = QStringLiteral("waveos/wallpapers");
const QString photosFolder = QStringLiteral("photos");
const QString videosFolder = QStringLiteral("videos");
const QString stillsFolder = QStringLiteral("stills");
const QString stillType = QStringLiteral(".jpg");
// Each chosen video as this computer plays it smoothly, made by waveos-film (shell/film),
// under the video's own name with this added.
const QString playbackFolder = QStringLiteral("playback");
const QString playbackType = QStringLiteral(".mp4");
const QString playbackNotes = QStringLiteral(".json");
const QString playbackPartial = QStringLiteral(".partial");

// The choice, under the account's settings directory.
const QString settingsFolder = QStringLiteral("waveos");
const QString settingsFile = QStringLiteral("wallpaper.json");

// The window manager says which desktop is showing.
const QString desktopsService = QStringLiteral("org.kde.KWin");
const QString desktopsPath = QStringLiteral("/VirtualDesktopManager");
const QString desktopsInterface = QStringLiteral("org.kde.KWin.VirtualDesktopManager");

const QString kindKey = QStringLiteral("kind");
const QString nameKey = QStringLiteral("name");
const QString fileKey = QStringLiteral("file");
const QString stillKey = QStringLiteral("still");
const QString dynamicKind = QStringLiteral("dynamic");
const QString photoKind = QStringLiteral("photo");
const QString videoKind = QStringLiteral("video");

// A choice read from the settings, with the name its wallpaper has now.
QVariantMap withNameNow(QVariantMap wallpaper)
{
    if (wallpaper.value(kindKey).toString() == dynamicKind) {
        const QString name = wallpaper.value(nameKey).toString();
        wallpaper.insert(nameKey, renamed().value(name, name));
    }
    return wallpaper;
}

QString folder(const QString &name)
{
    const QString path = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QLatin1Char('/') + accountLibrary + QLatin1Char('/') + name;
    QDir().mkpath(path);
    return path;
}

QString settingsPath()
{
    const QString directory = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QLatin1Char('/') + settingsFolder;
    QDir().mkpath(directory);
    return directory + QLatin1Char('/') + settingsFile;
}

QString stillOf(const QString &video)
{
    return folder(stillsFolder) + QLatin1Char('/') + QFileInfo(video).fileName() + stillType;
}

// A name in `directory` for a copy of `source` that no file there has yet.
QString freeName(const QString &directory, const QFileInfo &source)
{
    QString name = source.fileName();
    for (int copy = 2; QFile::exists(directory + QLatin1Char('/') + name); ++copy) {
        name = QStringLiteral("%1 %2.%3").arg(source.completeBaseName()).arg(copy).arg(source.suffix());
    }
    return directory + QLatin1Char('/') + name;
}

// The file in `directory` called `name`, whatever kind of picture it is.
QString pictureCalled(const QDir &directory, const QString &name)
{
    const QStringList found = directory.entryList({name + QStringLiteral(".*")}, QDir::Files);
    return found.isEmpty() ? QString() : directory.absoluteFilePath(found.constFirst());
}
}

Wallpapers::Wallpapers(QObject *parent)
    : QObject(parent)
{
    QDBusInterface desktops(desktopsService, desktopsPath, desktopsInterface);
    m_space = desktops.property("current").toString();
    QDBusConnection::sessionBus().connect(desktopsService, desktopsPath, desktopsInterface, QStringLiteral("currentChanged"), this, SLOT(spaceChanged(QString)));

    // The settings file is replaced, not written into, so it is its directory that is
    // watched; so are the folders the account's own photos and videos are in.
    m_watcher.addPath(QFileInfo(settingsPath()).absolutePath());
    m_watcher.addPaths({folder(photosFolder), folder(videosFolder), folder(stillsFolder), folder(playbackFolder)});
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &directory) {
        if (directory == QFileInfo(settingsPath()).absolutePath()) {
            read();
        } else {
            Q_EMIT libraryChanged();
            // What is chosen may have got the film or the still it was waiting for.
            if (directory == folder(playbackFolder) || directory == folder(stillsFolder)) {
                Q_EMIT changed();
            }
        }
    });
    read();
}

void Wallpapers::spaceChanged(const QString &space)
{
    m_space = space;
    Q_EMIT changed();
}

void Wallpapers::read()
{
    QFile file(settingsPath());
    QJsonObject settings;
    if (file.open(QIODevice::ReadOnly)) {
        settings = QJsonDocument::fromJson(file.readAll()).object();
    }
    m_allSpaces = settings.value(QStringLiteral("allSpaces")).toBool(true);
    m_choice = withNameNow(settings.value(QStringLiteral("choice")).toObject().toVariantMap());
    m_spaces = settings.value(QStringLiteral("spaces")).toObject().toVariantMap();
    for (QVariant &wallpaper : m_spaces) {
        wallpaper = withNameNow(wallpaper.toMap());
    }
    m_screenSaverMinutes = settings.value(QStringLiteral("screenSaverMinutes")).toInt(0);
    Q_EMIT changed();
}

void Wallpapers::write()
{
    const QJsonObject settings{
        {QStringLiteral("allSpaces"), m_allSpaces},
        {QStringLiteral("choice"), QJsonObject::fromVariantMap(m_choice)},
        {QStringLiteral("spaces"), QJsonObject::fromVariantMap(m_spaces)},
        {QStringLiteral("screenSaverMinutes"), m_screenSaverMinutes},
    };
    QSaveFile file(settingsPath());
    if (file.open(QIODevice::WriteOnly)) {
        file.write(QJsonDocument(settings).toJson());
        file.commit();
    }
    Q_EMIT changed();
}

QVariantList Wallpapers::dynamic() const
{
    QVariantList found;
    const QDir library(systemLibrary);
    for (const QString &name : library.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        const QDir wallpaper(library.absoluteFilePath(name));
        const QString light = pictureCalled(wallpaper, lightName);
        const QString dark = pictureCalled(wallpaper, darkName);
        if (!light.isEmpty() && !dark.isEmpty()) {
            found.append(QVariantMap{{kindKey, dynamicKind}, {nameKey, renamed().value(name, name)}, {lightName, light}, {darkName, dark}});
        }
    }
    return found;
}

QVariantList Wallpapers::photos() const
{
    QVariantList found;
    // A picture is a photo when it is one file, the same in either appearance. The ones
    // that come with the system sit beside the ones the account added, and cannot be removed.
    const auto add = [&found](const QFileInfo &photo, bool removable) {
        found.append(QVariantMap{
            {kindKey, photoKind},
            {nameKey, photo.completeBaseName()},
            {fileKey, photo.absoluteFilePath()},
            {QStringLiteral("removable"), removable},
        });
    };
    const QDir shipped(systemLibrary + QLatin1Char('/') + photosFolder);
    for (const QFileInfo &photo : shipped.entryInfoList(QDir::Files, QDir::Name)) {
        add(photo, false);
    }
    for (const QFileInfo &photo : QDir(folder(photosFolder)).entryInfoList(QDir::Files, QDir::Time | QDir::Reversed)) {
        add(photo, true);
    }
    return found;
}

QVariantList Wallpapers::videos() const
{
    QVariantList found;
    const auto add = [&found](const QFileInfo &video, const QString &still, bool removable) {
        if (!QFile::exists(still)) {
            return;
        }
        found.append(QVariantMap{
            {kindKey, videoKind},
            {nameKey, video.completeBaseName()},
            {fileKey, video.absoluteFilePath()},
            {stillKey, still},
            {QStringLiteral("removable"), removable},
        });
    };
    // Shipped videos keep their still beside the library. The account's own stills are
    // made from the first frame when the video is added.
    const QDir shipped(systemLibrary + QLatin1Char('/') + videosFolder);
    const QDir shippedStills(systemLibrary + QLatin1Char('/') + stillsFolder);
    for (const QFileInfo &video : shipped.entryInfoList(QDir::Files, QDir::Name)) {
        add(video, shippedStills.absoluteFilePath(video.fileName() + stillType), false);
    }
    for (const QFileInfo &video : QDir(folder(videosFolder)).entryInfoList(QDir::Files, QDir::Time | QDir::Reversed)) {
        add(video, stillOf(video.absoluteFilePath()), true);
    }
    return found;
}

bool Wallpapers::allSpaces() const
{
    return m_allSpaces;
}

void Wallpapers::setAllSpaces(bool allSpaces)
{
    if (allSpaces == m_allSpaces) {
        return;
    }
    // Going to one wallpaper for all, it is the one that is showing now.
    if (allSpaces) {
        m_choice = current();
        m_spaces.clear();
    }
    m_allSpaces = allSpaces;
    write();
}

QVariantMap Wallpapers::current() const
{
    QVariantMap wallpaper = m_allSpaces || !m_spaces.contains(m_space) ? m_choice : m_spaces.value(m_space).toMap();
    if (wallpaper.isEmpty()) {
        const QString bridge = systemLibrary + QStringLiteral("/photos/Golden Gate.png");
        if (QFileInfo::exists(bridge)) {
            return {{kindKey, photoKind}, {nameKey, QFileInfo(bridge).completeBaseName()},
                    {fileKey, bridge}, {QStringLiteral("removable"), false}};
        }
        // Minimal installations may only include the dynamic wallpapers.
        const QVariantList shipped = dynamic();
        wallpaper = shipped.isEmpty() ? QVariantMap() : shipped.constFirst().toMap();
    }
    return wallpaper;
}

int Wallpapers::screenSaverMinutes() const
{
    return m_screenSaverMinutes;
}

void Wallpapers::setScreenSaverMinutes(int minutes)
{
    if (minutes != m_screenSaverMinutes) {
        m_screenSaverMinutes = minutes;
        write();
    }
}

void Wallpapers::choose(const QVariantMap &wallpaper)
{
    if (m_allSpaces || m_space.isEmpty()) {
        m_choice = wallpaper;
    } else {
        m_spaces.insert(m_space, wallpaper);
    }
    write();
}

void Wallpapers::addPhoto(const QUrl &file)
{
    const QFileInfo source(file.toLocalFile());
    const QString copy = freeName(folder(photosFolder), source);
    if (QFile::copy(source.absoluteFilePath(), copy)) {
        choose(QVariantMap{{kindKey, photoKind}, {nameKey, QFileInfo(copy).completeBaseName()}, {fileKey, copy}});
    }
}

void Wallpapers::addVideo(const QUrl &file)
{
    const QFileInfo source(file.toLocalFile());
    const QString copy = freeName(folder(videosFolder), source);
    if (QFile::copy(source.absoluteFilePath(), copy)) {
        makeStill(copy, stillOf(copy));
    }
}

// Plays the video just far enough to have its first frame, keeps that as a picture, and
// then makes the video the wallpaper.
void Wallpapers::makeStill(const QString &video, const QString &still)
{
    auto *player = new QMediaPlayer(this);
    auto *sink = new QVideoSink(player);
    player->setVideoSink(sink);
    connect(sink, &QVideoSink::videoFrameChanged, player, [this, player, video, still](const QVideoFrame &frame) {
        const QImage picture = frame.toImage();
        if (picture.isNull()) {
            return;
        }
        player->stop();
        player->deleteLater();
        if (picture.save(still)) {
            Q_EMIT libraryChanged();
            choose(QVariantMap{{kindKey, videoKind}, {nameKey, QFileInfo(video).completeBaseName()}, {fileKey, video}, {stillKey, still}});
        }
    });
    connect(player, &QMediaPlayer::errorOccurred, player, [player, video] {
        // Not something that can be played: it does not join the library.
        QFile::remove(video);
        player->deleteLater();
    });
    player->setSource(QUrl::fromLocalFile(video));
    player->play();
}

void Wallpapers::remove(const QVariantMap &wallpaper)
{
    const QString file = wallpaper.value(fileKey).toString();
    // Only what the account added can be removed.
    if (!file.startsWith(folder(photosFolder)) && !file.startsWith(folder(videosFolder))) {
        return;
    }
    QFile::remove(file);
    // And all that was made of it, or is being made.
    const QDir made(folder(playbackFolder));
    const QString name = QFileInfo(file).fileName();
    for (const QString &of : made.entryList(QDir::Files | QDir::System | QDir::Hidden)) {
        if (of == name + playbackType || of.startsWith(name + playbackNotes) || of.startsWith(name + playbackPartial)) {
            QFile::remove(made.filePath(of));
        }
    }
    QDir(made.filePath(name + playbackPartial)).removeRecursively();
    QFile::remove(wallpaper.value(stillKey).toString());
    if (same(wallpaper, m_choice)) {
        m_choice.clear();
    }
    for (const QString &space : m_spaces.keys()) {
        if (same(wallpaper, m_spaces.value(space).toMap())) {
            m_spaces.remove(space);
        }
    }
    write();
    Q_EMIT libraryChanged();
}

QString Wallpapers::picture(const QVariantMap &wallpaper, bool dark) const
{
    const QString kind = wallpaper.value(kindKey).toString();
    if (kind == dynamicKind) {
        return wallpaper.value(dark ? darkName : lightName).toString();
    }
    return wallpaper.value(kind == videoKind ? stillKey : fileKey).toString();
}

QString Wallpapers::video(const QVariantMap &wallpaper) const
{
    const QString own = film(wallpaper);
    if (own.isEmpty()) {
        return QString();
    }
    // As this computer plays it smoothly. Until that is made, or where nothing is smooth,
    // there is none and the still is shown.
    const QString playback = folder(playbackFolder) + QLatin1Char('/') + QFileInfo(own).fileName() + playbackType;
    return QFile::exists(playback) ? playback : QString();
}

bool Wallpapers::sharp(const QVariantMap &wallpaper, bool dark) const
{
    Q_UNUSED(wallpaper);
    Q_UNUSED(dark);
    // Every picture here is the full one: a video's still is the frame on the desktop.
    return true;
}

QString Wallpapers::film(const QVariantMap &wallpaper) const
{
    const QString kind = wallpaper.value(kindKey).toString();
    if (kind == videoKind) {
        return wallpaper.value(fileKey).toString();
    }
    return QString();
}

bool Wallpapers::same(const QVariantMap &one, const QVariantMap &other) const
{
    return one.value(kindKey) == other.value(kindKey) && one.value(nameKey) == other.value(nameKey) && one.value(fileKey) == other.value(fileKey);
}
