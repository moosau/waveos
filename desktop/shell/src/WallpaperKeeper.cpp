#include "WallpaperKeeper.h"

#include "Wallpapers.h"

#include <QByteArray>
#include <QChar>
#include <QDBusConnection>
#include <QDBusServiceWatcher>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QMutex>
#include <QMutexLocker>
#include <QGuiApplication>
#include <QOffscreenSurface>
#include <QOpenGLContext>
#include <QOpenGLFunctions>
#include <QProcess>
#include <QRandomGenerator>
#include <QScreen>
#include <QString>
#include <QStringList>
#include <QStyleHints>
#include <QThread>

#include <cerrno>
#include <cstdio>
#include <fcntl.h>
#include <pwd.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

namespace
{
// What puts a picture on the desktop, while the desktop is still drawn by Plasma.
const QString applyPicture = QStringLiteral("plasma-apply-wallpaperimage");
// The desktop, by its name on the session's bus. The picture is given to it again a moment
// after it comes, and again after one it did not take, a few times.
const QString desktopName = QStringLiteral("org.kde.plasmashell");
const int desktopSettles = 1500;
const int mostTries = 10;
// Where each account's wallpaper is left for the login and lock screens, which cannot
// look inside a home directory. Also named in login/status/UserWallpapers.cpp; the
// picture is put there by login/wallpaper, the video here, beside it. Each video has a
// fresh name of its own, <login>.<32 hex digits>.video, so no account can pre-create or
// replace another's; the reader trusts only regular files owned by the account in the name,
// world-readable and not group- or world-writable.
const QString publishedFolder = QStringLiteral("/var/lib/waveos-login/wallpapers");
const QString videoSuffix = QStringLiteral(".video");
const QString partialSuffix = QStringLiteral(".partial");
const int tokenLength = 32;
// The lock screen, which cannot ask the shell anything, leaves this file there when the
// video stuck. Also named in login/status/UserWallpapers.cpp.
const QString struggledSuffix = QStringLiteral(".struggled");
// Makes a video one this computer plays smoothly.
const QString filmMaker = QStringLiteral("/usr/libexec/waveos-film");
// What it ends with when it cannot be done yet, and how long it is left before it is asked again.
const int notYet = 75;
const int askAgain = 10 * 60 * 1000;

// The account this shell runs as, from the account database and not the environment: a
// session started another way could have USER set to someone else's name.
QString loginName()
{
    if (const struct passwd *me = ::getpwuid(::geteuid())) {
        return QString::fromLocal8Bit(me->pw_name);
    }
    return QString();
}

bool isToken(const QString &token)
{
    if (token.size() != tokenLength) {
        return false;
    }
    for (const QChar c : token) {
        const ushort u = c.unicode();
        if (!((u >= '0' && u <= '9') || (u >= 'a' && u <= 'f'))) {
            return false;
        }
    }
    return true;
}

QString newToken()
{
    const qulonglong first = static_cast<qulonglong>(QRandomGenerator::system()->generate64());
    const qulonglong second = static_cast<qulonglong>(QRandomGenerator::system()->generate64());
    return QString::number(first, 16).rightJustified(16, QLatin1Char('0'))
         + QString::number(second, 16).rightJustified(16, QLatin1Char('0'));
}

bool isPublishedName(const QString &entry, const QString &login, const QString &suffix)
{
    const QString prefix = login + QLatin1Char('.');
    if (!entry.startsWith(prefix) || !entry.endsWith(suffix)) {
        return false;
    }
    const int length = entry.size() - prefix.size() - suffix.size();
    return length == tokenLength && isToken(entry.mid(prefix.size(), length));
}

// This account's own video files: the unique names of now, and what older versions left.
bool isVideoEntry(const QString &entry, const QString &login)
{
    return isPublishedName(entry, login, videoSuffix) || entry == login + videoSuffix;
}

bool isVideoPartialEntry(const QString &entry, const QString &login)
{
    // <login>.video.partial<N>, from older versions.
    if (entry.startsWith(login + videoSuffix + partialSuffix)) {
        return true;
    }
    const QString prefix = login + QLatin1Char('.');
    const QString suffix = videoSuffix + partialSuffix;
    if (!entry.startsWith(prefix) || !entry.endsWith(suffix)) {
        return false;
    }
    const int length = entry.size() - prefix.size() - suffix.size();
    return length == tokenLength && isToken(entry.mid(prefix.size(), length));
}

bool isValidPublished(const struct stat &st, uid_t uid)
{
    return S_ISREG(st.st_mode)
        && st.st_uid == uid
        && (st.st_mode & (S_IWGRP | S_IWOTH)) == 0
        && (st.st_mode & S_IROTH) != 0;
}

bool newer(const struct stat &a, const struct stat &b)
{
#if defined(__linux__)
    if (a.st_mtim.tv_sec != b.st_mtim.tv_sec) {
        return a.st_mtim.tv_sec > b.st_mtim.tv_sec;
    }
    return a.st_mtim.tv_nsec > b.st_mtim.tv_nsec;
#else
    return a.st_mtime > b.st_mtime;
#endif
}

QStringList directoryEntries()
{
    return QDir(publishedFolder).entryList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);
}

bool ownRegularAt(const QByteArray &path, uid_t uid)
{
    struct stat st {};
    if (::lstat(path.constData(), &st) != 0) {
        return false;
    }
    return S_ISREG(st.st_mode) && st.st_uid == uid;
}

// The newest video this account left that the reader would accept.
QString latestOwnVideo(const QString &login, uid_t uid)
{
    if (login.isEmpty()) {
        return QString();
    }
    QString best;
    struct stat bestStat {};
    bool found = false;
    for (const QString &entry : directoryEntries()) {
        if (!isPublishedName(entry, login, videoSuffix)) {
            continue;
        }
        const QString path = publishedFolder + QLatin1Char('/') + entry;
        const QByteArray encoded = QFile::encodeName(path);
        struct stat st {};
        if (::lstat(encoded.constData(), &st) != 0 || !isValidPublished(st, uid)) {
            continue;
        }
        if (!found || newer(st, bestStat)) {
            best = path;
            bestStat = st;
            found = true;
        }
    }
    return best;
}

// Removes this account's older videos and half-written ones, leaving `keep`. Only regular
// files this account owns are removed: the directory is shared and sticky, so another
// account may have put a symlink or a file of its own under this account's name.
void cleanOwnVideoFiles(const QString &login, uid_t uid, const QString &keep)
{
    if (login.isEmpty()) {
        return;
    }
    for (const QString &entry : directoryEntries()) {
        if (entry == keep) {
            continue;
        }
        if (!isVideoEntry(entry, login) && !isVideoPartialEntry(entry, login)) {
            continue;
        }
        const QByteArray path = QFile::encodeName(publishedFolder + QLatin1Char('/') + entry);
        if (!ownRegularAt(path, uid)) {
            continue;
        }
        ::unlink(path.constData());
    }
}

void cleanOwnVideoPartials(const QString &login, uid_t uid)
{
    if (login.isEmpty()) {
        return;
    }
    for (const QString &entry : directoryEntries()) {
        if (!isVideoPartialEntry(entry, login)) {
            continue;
        }
        const QByteArray path = QFile::encodeName(publishedFolder + QLatin1Char('/') + entry);
        if (!ownRegularAt(path, uid)) {
            continue;
        }
        ::unlink(path.constData());
    }
}

// A second name for the film where its own permissions already suit the reader, so nothing
// in the account's home is changed. Only a regular file the account owns, not group- or
// world-writable and world-readable, is linked; anything else is copied instead.
bool linkBeside(const QByteArray &source, const QByteArray &beside, uid_t uid)
{
    struct stat st {};
    if (::stat(source.constData(), &st) != 0) {
        return false;
    }
    if (!S_ISREG(st.st_mode) || st.st_uid != uid) {
        return false;
    }
    if ((st.st_mode & (S_IWGRP | S_IWOTH)) != 0 || (st.st_mode & S_IROTH) == 0) {
        return false;
    }
    return ::link(source.constData(), beside.constData()) == 0;
}

// Copies `source` to a new file `beside`, owned by this account, mode 0644, or leaves
// nothing there.
bool copyBeside(const QByteArray &source, const QByteArray &beside)
{
    const int from = ::open(source.constData(), O_RDONLY | O_CLOEXEC);
    if (from < 0) {
        return false;
    }
    struct stat st {};
    if (::fstat(from, &st) != 0 || !S_ISREG(st.st_mode)) {
        ::close(from);
        return false;
    }
    const int to = ::open(beside.constData(), O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0600);
    if (to < 0) {
        ::close(from);
        return false;
    }
    bool ok = true;
    char buffer[64 * 1024];
    for (;;) {
        const ssize_t got = ::read(from, buffer, sizeof(buffer));
        if (got < 0) {
            if (errno == EINTR) {
                continue;
            }
            ok = false;
            break;
        }
        if (got == 0) {
            break;
        }
        ssize_t put = 0;
        while (put < got) {
            const ssize_t wrote = ::write(to, buffer + put, size_t(got - put));
            if (wrote < 0) {
                if (errno == EINTR) {
                    continue;
                }
                ok = false;
                break;
            }
            put += wrote;
        }
        if (!ok) {
            break;
        }
    }
    if (ok && ::fchmod(to, 0644) != 0) {
        ok = false;
    }
    ::close(to);
    ::close(from);
    if (!ok) {
        ::unlink(beside.constData());
    }
    return ok;
}

// Takes the mark the lock screen left when the video stuck. Only a single regular file
// this account owns is taken; a symlink or another account's file at that name is left
// alone.
bool takeStruggledMarker(const QString &login, uid_t uid)
{
    if (login.isEmpty()) {
        return false;
    }
    const QString marker = publishedFolder + QLatin1Char('/') + login + struggledSuffix;
    const QByteArray path = QFile::encodeName(marker);
    struct stat before {};
    if (::lstat(path.constData(), &before) != 0) {
        return false;
    }
    if (!S_ISREG(before.st_mode) || before.st_uid != uid || before.st_nlink != 1
        || (before.st_mode & (S_IWGRP | S_IWOTH)) != 0) {
        return false;
    }
    const int fd = ::open(path.constData(), O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        return false;
    }
    struct stat opened {};
    const bool same = ::fstat(fd, &opened) == 0
        && S_ISREG(opened.st_mode)
        && opened.st_uid == uid
        && opened.st_nlink == 1
        && (opened.st_mode & (S_IWGRP | S_IWOTH)) == 0
        && opened.st_dev == before.st_dev
        && opened.st_ino == before.st_ino;
    ::close(fd);
    if (!same) {
        return false;
    }
    return ::unlink(path.constData()) == 0;
}

// Whether the screen is drawn by the processor, there being no graphics chip that does.
bool drawnByProcessor()
{
    QOffscreenSurface surface;
    surface.create();
    QOpenGLContext context;
    if (!context.create() || !context.makeCurrent(&surface)) {
        return true;
    }
    const QByteArray by = reinterpret_cast<const char *>(context.functions()->glGetString(GL_RENDERER));
    context.doneCurrent();
    return by.contains("llvmpipe") || by.contains("softpipe") || by.contains("swrast");
}

// The largest screen, in its own pixels.
QSize largestScreen()
{
    QSize largest(1920, 1080);
    qint64 most = 0;
    for (const QScreen *screen : QGuiApplication::screens()) {
        const QSize size = (QSizeF(screen->size()) * screen->devicePixelRatio()).toSize();
        const qint64 area = qint64(size.width()) * size.height();
        if (area > most) {
            most = area;
            largest = size;
        }
    }
    return largest;
}

bool darkAppearance()
{
    return QGuiApplication::styleHints()->colorScheme() == Qt::ColorScheme::Dark;
}
}

struct WallpaperKeeper::Wanted {
    QMutex lock;
    QString what;
};

WallpaperKeeper::WallpaperKeeper(Wallpapers *wallpapers, QObject *parent)
    : QObject(parent)
    , m_wallpapers(wallpapers)
    , m_wanted(std::make_shared<Wanted>())
{
    m_later.setSingleShot(true);
    m_later.setInterval(askAgain);
    connect(&m_later, &QTimer::timeout, this, [this] {
        m_prepared.clear();
        show();
    });
    // A copy a shell that stopped had not finished, and any older partial this account
    // left. Only this account's own regular files are removed.
    cleanOwnVideoPartials(loginName(), ::geteuid());
    connect(m_wallpapers, &Wallpapers::changed, this, &WallpaperKeeper::show);
    connect(QGuiApplication::styleHints(), &QStyleHints::colorSchemeChanged, this, &WallpaperKeeper::show);
    // A desktop that starts, at the login or anew, may have missed a picture given to it as it
    // came or went: it showed the light one in Dark until the next change.
    m_again.setSingleShot(true);
    m_again.setInterval(desktopSettles);
    connect(&m_again, &QTimer::timeout, this, [this] {
        m_shown.clear();
        show();
    });
    auto *desktop = new QDBusServiceWatcher(desktopName, QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForRegistration, this);
    connect(desktop, &QDBusServiceWatcher::serviceRegistered, this, [this] {
        m_tries = 0;
        m_again.start();
    });
    // A larger screen may want a larger film.
    connect(qGuiApp, &QGuiApplication::screenAdded, this, &WallpaperKeeper::show);
    m_watch.addPath(publishedFolder);
    connect(&m_watch, &QFileSystemWatcher::directoryChanged, this, &WallpaperKeeper::lookForWord);
    show();
    lookForWord();
}

void WallpaperKeeper::show()
{
    const QVariantMap wallpaper = m_wallpapers->current();
    const QString picture = m_wallpapers->picture(wallpaper, darkAppearance());
    if (!picture.isEmpty() && picture != m_shown && QFile::exists(picture) && m_wallpapers->sharp(wallpaper, darkAppearance())) {
        m_shown = picture;
        auto *apply = new QProcess(this);
        apply->setProcessChannelMode(QProcess::ForwardedChannels);
        connect(apply, &QProcess::errorOccurred, apply, [apply](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart) {
                apply->deleteLater();
            }
        });
        connect(apply, &QProcess::finished, this, [this, apply, picture](int code, QProcess::ExitStatus status) {
            apply->deleteLater();
            if (status == QProcess::NormalExit && code == 0) {
                m_tries = 0;
            } else if (picture == m_shown && ++m_tries < mostTries) {
                m_again.start();
            }
        });
        apply->start(applyPicture, {picture});
    }
    publishVideo(m_wallpapers->video(wallpaper));
    prepare(m_wallpapers->film(wallpaper), false);
}

void WallpaperKeeper::struggled()
{
    prepare(m_wallpapers->film(m_wallpapers->current()), true);
}

void WallpaperKeeper::lookForWord()
{
    if (takeStruggledMarker(loginName(), ::geteuid())) {
        struggled();
    }
}

// One at a time, and at the lowest priority (which the program gives itself): what it leaves
// is noticed by Wallpapers, which says it has changed, and it is published from there.
void WallpaperKeeper::prepare(const QString &film, bool struggled)
{
    if (film.isEmpty() || m_preparing) {
        return;
    }
    const QSize screen = largestScreen();
    const QString key = QStringLiteral("%1 %2 %3").arg(film).arg(screen.width()).arg(screen.height());
    if (!struggled && m_prepared.contains(key)) {
        return;
    }
    m_prepared.insert(key);
    m_preparing = new QProcess(this);
    m_preparing->setProcessChannelMode(QProcess::ForwardedChannels);
    const auto over = [this] {
        if (!m_preparing) {
            return;
        }
        m_preparing->deleteLater();
        m_preparing = nullptr;
        // Another may have been chosen meanwhile.
        show();
    };
    connect(m_preparing, &QProcess::finished, this, [this, over](int code, QProcess::ExitStatus status) {
        if (status == QProcess::NormalExit && code == notYet) {
            m_later.start();
        }
        over();
    });
    connect(m_preparing, &QProcess::errorOccurred, this, [over](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            over();
        }
    });
    QStringList arguments{struggled ? QStringLiteral("struggled") : QStringLiteral("prepare"), film,
                          QString::number(screen.width()), QString::number(screen.height())};
    static const bool byProcessor = drawnByProcessor();
    if (byProcessor) {
        arguments << QStringLiteral("drawn-by-processor");
    }
    m_preparing->start(filmMaker, arguments);
}

void WallpaperKeeper::publishVideo(const QString &video)
{
    // By what it is and not its name alone: a film made anew has the name it had.
    const QFileInfo about(video);
    const QString what = video.isEmpty() ? QString()
        : QStringLiteral("%1 %2 %3").arg(about.canonicalFilePath()).arg(about.size()).arg(about.lastModified().toMSecsSinceEpoch());
    if (what == m_published && !what.isEmpty()) {
        return;
    }
    m_published = what;

    const QString me = loginName();
    const uid_t uid = ::geteuid();
    if (me.isEmpty()) {
        return;
    }

    // Whatever is still being put there is put in vain from here on.
    {
        const QMutexLocker changing(&m_wanted->lock);
        m_wanted->what = what;
    }

    if (video.isEmpty()) {
        cleanOwnVideoFiles(me, uid, QString());
        return;
    }

    // Already there from an earlier session: keep the newest valid copy when it is the
    // same size, and remove the rest, rather than copying it again.
    const QString existing = latestOwnVideo(me, uid);
    if (!existing.isEmpty() && QFileInfo(existing).size() == about.size()) {
        cleanOwnVideoFiles(me, uid, QFileInfo(existing).fileName());
        return;
    }

    // Put under a fresh name of its own and moved there, so a reader never sees half a
    // file and no other account can be in its way. The same file by a second name where
    // it can be; copied, away from the interface, where it cannot (another disk): some
    // hundred megabytes copied here held up the menu bar and the Dock.
    const QString source = QFileInfo(video).canonicalFilePath();
    if (source.isEmpty()) {
        cleanOwnVideoFiles(me, uid, QString());
        return;
    }
    const QString target = publishedFolder + QLatin1Char('/') + me + QLatin1Char('.') + newToken() + videoSuffix;
    // Beside it under a fresh name too: one before it may not be done, and a reader only
    // considers names ending in .video.
    const QString beside = target + partialSuffix;
    QThread *put = QThread::create([source, target, beside, what, me, uid, wanted = m_wanted] {
        const QByteArray from = QFile::encodeName(source);
        const QByteArray to = QFile::encodeName(target);
        const QByteArray part = QFile::encodeName(beside);
        if (!linkBeside(from, part, uid) && !copyBeside(from, part)) {
            return;
        }
        // Another wallpaper may have been chosen since, and this film taken away.
        const QMutexLocker unchanged(&wanted->lock);
        if (wanted->what != what || ::rename(part.constData(), to.constData()) != 0) {
            ::unlink(part.constData());
            return;
        }
        // The older copies this account left are no longer the newest.
        cleanOwnVideoFiles(me, uid, QFileInfo(target).fileName());
    });
    connect(put, &QThread::finished, put, &QObject::deleteLater);
    put->start();
}
