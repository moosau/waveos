#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QSet>
#include <QString>
#include <QTimer>

#include <memory>

class QProcess;
class Wallpapers;

// Keeps the desktop on the wallpaper the account chose: the picture for the appearance in
// use and for the desktop that is showing, changed whenever either does or the choice is
// changed in Settings. A video wallpaper is made one this computer plays smoothly
// (film/waveos-film), and that is left where the lock and login screens can read it, since
// they play it. It is left under a fresh, unguessable name owned by this account, and only
// this account's own regular files are ever replaced or removed.
class WallpaperKeeper : public QObject
{
    Q_OBJECT

public:
    explicit WallpaperKeeper(Wallpapers *wallpapers, QObject *parent = nullptr);

    // The video stuck while it played: a lighter version is made if it goes on doing so.
    Q_INVOKABLE void struggled();

private:
    void show();
    void publishVideo(const QString &video);
    void prepare(const QString &film, bool struggled);
    void lookForWord();

    Wallpapers *m_wallpapers;
    QString m_shown;
    // Gives the picture to the desktop again, and how often it did not take it.
    QTimer m_again;
    int m_tries = 0;
    QString m_published;
    // The films seen to since the shell started, with the size they were made for.
    QSet<QString> m_prepared;
    QProcess *m_preparing = nullptr;
    // Asks again when a film could not be made yet: on battery, or with the disk full.
    QTimer m_later;
    // What the lock screen is to play now, shared with whatever is still being put there.
    struct Wanted;
    std::shared_ptr<Wanted> m_wanted;
    QFileSystemWatcher m_watch;
};
