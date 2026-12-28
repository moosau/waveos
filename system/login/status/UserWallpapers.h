/***************************************************************************
* Copyright (c) 2026 WaveOS contributors
*
* This program is free software; you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation; either version 2 of the License, or
* (at your option) any later version.
***************************************************************************/

#ifndef USERWALLPAPERS_H
#define USERWALLPAPERS_H

#include <QObject>
#include <QString>

namespace SDDM {
    // Where each account's desktop wallpaper can be found by someone who is not that
    // account. A greeter cannot look inside a home directory, so every session leaves a
    // copy of its wallpaper in a shared directory (see login/wallpaper in the repository).
    // Each copy has a unique, unguessable name and is trusted only when it is a regular
    // file owned by the account named, world-readable and not group- or world-writable.
    // Exposed to the login interface as `wallpapers`.
    class UserWallpapers : public QObject {
        Q_OBJECT
        Q_DISABLE_COPY(UserWallpapers)
    public:
        explicit UserWallpapers(QObject *parent = nullptr);

        // The path of the newest valid wallpaper that account has left, or nothing.
        Q_INVOKABLE QString forUser(const QString &name) const;
        // The path of the newest valid video that account has as its wallpaper, or nothing
        // if its wallpaper is a picture. forUser() then gives the video's first frame.
        Q_INVOKABLE QString videoForUser(const QString &name) const;
        // That account's video stuck while it played: said to its session, which makes a
        // lighter one (shell/src/WallpaperKeeper.cpp). Only on its own lock screen; the
        // login screen, another user's, leaves nothing. Refuses a marker it does not own.
        Q_INVOKABLE void videoStruggled(const QString &name) const;
        // Whether the picture at `path` is bright in that part of it, given as shares of
        // its width and height. What is drawn over a bright part has to be dark.
        Q_INVOKABLE bool brightIn(const QString &path, qreal left, qreal top, qreal right, qreal bottom) const;
    };
}

#endif // USERWALLPAPERS_H
