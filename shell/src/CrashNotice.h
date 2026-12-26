#pragma once

#include <QString>
#include <QVariantMap>

#include <optional>

// What KDE's crash reporter notifies of a program that crashed, in words for a person. It names
// the program by its file ("/usr/bin/waveos-calculator has encountered a fatal error and was
// closed.", under "Service Crash"); this names the app, as its launcher entry does,
// when it is certain which that is, and the program's file otherwise.
struct CrashNotice {
    QString title;
    QString body;
    // The app's icon, or "" for a program that is no app.
    QString icon;

    // For a notification of the crash reporter's; nothing for any other.
    static std::optional<CrashNotice> from(const QString &body, const QVariantMap &hints);
};
