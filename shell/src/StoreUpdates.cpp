#include "StoreUpdates.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>

namespace
{
// The Store's file (store/src/Store.cpp, updateCountFile): the number alone.
QString countFile()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation) + QStringLiteral("/waveos/store-updates");
}
// A number older than this is looked for again, as the Store refreshes its package
// lists once they are a day old.
constexpr qint64 staleAfterSecs = 24 * 60 * 60;
// How often it is asked whether the number has grown old, and how long after the shell
// starts the first time: not with everything else the session starts at once.
constexpr int askEveryMs = 60 * 60 * 1000;
constexpr int firstAskMs = 3 * 60 * 1000;
}

StoreUpdates::StoreUpdates(QObject *parent)
    : QObject(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &StoreUpdates::read);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, &StoreUpdates::read);
    read();
    // Looking again is the main desktop's to do, not a second desktop's shell (screens/).
    if (qEnvironmentVariableIsSet("WAVEOS_SECOND_DESKTOP")) {
        return;
    }
    m_daily.setInterval(askEveryMs);
    connect(&m_daily, &QTimer::timeout, this, &StoreUpdates::freshen);
    m_daily.start();
    QTimer::singleShot(firstAskMs, this, &StoreUpdates::freshen);
}

void StoreUpdates::watch()
{
    // The file is written anew each time (a new file put in the old one's place), so the
    // directory is watched for it as well as the file itself.
    const QString dir = QFileInfo(countFile()).path();
    QDir().mkpath(dir);
    if (!m_watcher.directories().contains(dir)) {
        m_watcher.addPath(dir);
    }
    if (QFile::exists(countFile()) && !m_watcher.files().contains(countFile())) {
        m_watcher.addPath(countFile());
    }
}

void StoreUpdates::read()
{
    watch();
    QFile file(countFile());
    int count = 0;
    if (file.open(QIODevice::ReadOnly)) {
        count = qMax(0, file.readAll().trimmed().toInt());
    }
    if (count != m_count) {
        m_count = count;
        Q_EMIT countChanged();
    }
}

void StoreUpdates::freshen()
{
    const QFileInfo info(countFile());
    const qint64 now = QDateTime::currentSecsSinceEpoch();
    if (info.exists() && info.lastModified().toSecsSinceEpoch() > now - staleAfterSecs) {
        return;
    }
    if (m_lastRun > now - staleAfterSecs) {
        return;
    }
    m_lastRun = now;
    QProcess::startDetached(QStringLiteral("nice"), {QStringLiteral("-n"), QStringLiteral("19"), QStringLiteral("waveos-store"), QStringLiteral("--count-updates")});
}
