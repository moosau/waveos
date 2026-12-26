/***************************************************************************
* Copyright (c) 2026 WaveOS contributors
*
* This program is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
***************************************************************************/

#include "UserWallpapers.h"

#include <QByteArray>
#include <QChar>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QImageReader>
#include <QStringList>

#include <cerrno>
#include <fcntl.h>
#include <pwd.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

namespace SDDM {
    // Also named in login/wallpaper/waveos-publish-wallpaper and its tmpfiles entry.
    static const QString Directory = QStringLiteral("/var/lib/waveos-login/wallpapers");

    // What an account leaves in that shared directory is named for it with a random token
    // of its own: <login>.<32 hex digits>.wallpaper or .video. The name cannot be guessed
    // ahead of time, so another account cannot pre-create a file to squat on it; and since
    // the directory is sticky, only the account named can replace or remove its own file.
    // Also named in shell/src/WallpaperKeeper.cpp and login/wallpaper/waveos-publish-wallpaper.
    static const QString PictureSuffix = QStringLiteral(".wallpaper");
    static const QString VideoSuffix = QStringLiteral(".video");
    static const int TokenLength = 32;
    // The fixed name of the marker a lock screen leaves when the video stuck.
    static const QString StruggledSuffix = QStringLiteral(".struggled");

    UserWallpapers::UserWallpapers(QObject *parent)
        : QObject(parent) {
    }

    // The name becomes the first part of a file name: it must not be able to point anywhere
    // else. Only accounts that exist have a uid to check the file against.
    static bool accountUid(const QString &name, uid_t *uid) {
        if (name.isEmpty() || name.startsWith(QLatin1Char('.')) || name.contains(QLatin1Char('/')))
            return false;
        for (const QChar c : name) {
            if (c.unicode() < 0x20 || c.unicode() == 0x7f)
                return false;
        }
        const QByteArray encoded = QFile::encodeName(name);
        const struct passwd *account = ::getpwnam(encoded.constData());
        if (!account)
            return false;
        *uid = account->pw_uid;
        return true;
    }

    static bool isToken(const QString &token) {
        if (token.size() != TokenLength)
            return false;
        for (const QChar c : token) {
            const ushort u = c.unicode();
            if (!((u >= '0' && u <= '9') || (u >= 'a' && u <= 'f')))
                return false;
        }
        return true;
    }

    static bool validPublishedFile(const struct stat &st, uid_t uid) {
        // Only a regular file the account itself owns, which no one else may write and the
        // login screen may read. A symlink, another account's file or a looser file is not
        // believed, however it was named.
        if (!S_ISREG(st.st_mode))
            return false;
        if (st.st_uid != uid)
            return false;
        if ((st.st_mode & (S_IWGRP | S_IWOTH)) != 0)
            return false;
        if ((st.st_mode & S_IROTH) == 0)
            return false;
        return true;
    }

    static bool newer(const struct stat &a, const struct stat &b) {
#if defined(__linux__)
        if (a.st_mtim.tv_sec != b.st_mtim.tv_sec)
            return a.st_mtim.tv_sec > b.st_mtim.tv_sec;
        return a.st_mtim.tv_nsec > b.st_mtim.tv_nsec;
#else
        return a.st_mtime > b.st_mtime;
#endif
    }

    // The account's newest file left under that name, suffix and ownership. A second
    // account can copy the naming pattern, but not the ownership: the uid check refuses
    // anything it put there.
    static QString published(const QString &name, const QString &suffix) {
        uid_t uid = 0;
        if (!accountUid(name, &uid))
            return QString();

        const QString prefix = name + QLatin1Char('.');
        const QDir directory(Directory);
        const QStringList entries = directory.entryList(
            QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);

        QString best;
        struct stat bestStat {};
        bool found = false;
        for (const QString &entry : entries) {
            if (!entry.startsWith(prefix) || !entry.endsWith(suffix))
                continue;
            const int tokenLength = entry.size() - prefix.size() - suffix.size();
            if (tokenLength != TokenLength)
                continue;
            if (!isToken(entry.mid(prefix.size(), tokenLength)))
                continue;
            const QString path = Directory + QLatin1Char('/') + entry;
            const QByteArray encoded = QFile::encodeName(path);
            struct stat st {};
            if (::lstat(encoded.constData(), &st) != 0)
                continue;
            if (!validPublishedFile(st, uid))
                continue;
            if (!found || newer(st, bestStat)) {
                best = path;
                bestStat = st;
                found = true;
            }
        }
        return best;
    }

    QString UserWallpapers::forUser(const QString &name) const {
        return published(name, PictureSuffix);
    }

    QString UserWallpapers::videoForUser(const QString &name) const {
        return published(name, VideoSuffix);
    }

    void UserWallpapers::videoStruggled(const QString &name) const {
        if (qEnvironmentVariable("USER") != name)
            return;
        uid_t uid = 0;
        if (!accountUid(name, &uid))
            return;
        // Only that account's own lock screen; the login screen, run as another account,
        // leaves nothing even if its environment says otherwise.
        if (::getuid() != uid)
            return;
        if (published(name, VideoSuffix).isEmpty())
            return;

        // The marker has a fixed name, so in the shared directory another account can get
        // there first with a symlink or a file of its own. Try to create it afresh; if
        // something is already there, open it without following a symlink and without
        // truncating, and write only if it is a single regular file owned by this account.
        const QString marker = Directory + QLatin1Char('/') + name + StruggledSuffix;
        const QByteArray encoded = QFile::encodeName(marker);
        int fd = ::open(encoded.constData(), O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0644);
        bool created = fd >= 0;
        if (fd < 0) {
            if (errno != EEXIST)
                return;
            fd = ::open(encoded.constData(), O_WRONLY | O_NOFOLLOW | O_CLOEXEC);
            if (fd < 0)
                return;
        }

        struct stat st {};
        if (::fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_nlink != 1) {
            ::close(fd);
            return;
        }
        // If a lock screen runs with more privilege than the account, give the new marker
        // to the account so its own session can remove it.
        if (created && st.st_uid != uid) {
            if (::geteuid() != 0 || ::fchown(fd, uid, static_cast<gid_t>(-1)) != 0) {
                ::close(fd);
                return;
            }
            if (::fstat(fd, &st) != 0) {
                ::close(fd);
                return;
            }
        }
        if (st.st_uid != uid) {
            ::close(fd);
            return;
        }
        // Touch it, so the session's watcher notices; the content is never read.
        const char word = '\n';
        const ssize_t wrote = ::write(fd, &word, 1);
        Q_UNUSED(wrote);
        ::close(fd);
    }

    // The picture is judged on a small copy of it, and counts as bright above this (0 to 1).
    static const QSize JudgedSize(96, 54);
    static const qreal BrightAbove = 0.6;

    bool UserWallpapers::brightIn(const QString &path, qreal left, qreal top, qreal right, qreal bottom) const {
        QImageReader reader(path);
        reader.setScaledSize(JudgedSize);
        const QImage picture = reader.read();
        if (picture.isNull())
            return false;

        const QRect part = QRectF(left * picture.width(), top * picture.height(), (right - left) * picture.width(), (bottom - top) * picture.height())
            .toAlignedRect().intersected(picture.rect());
        if (part.isEmpty())
            return false;

        qreal sum = 0;
        for (int y = part.top(); y <= part.bottom(); ++y)
            for (int x = part.left(); x <= part.right(); ++x)
                sum += qGray(picture.pixel(x, y)) / 255.0;
        return sum / (part.width() * part.height()) > BrightAbove;
    }
}
