#pragma once

#include <QFileSystemWatcher>
#include <QHash>
#include <QObject>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

// The account's wallpapers: which there are to choose from, and which is chosen. Settings
// changes the choice through this; the shell reads it through this and shows it. The two
// are separate programs, so the choice is kept in a file both watch.
//
// A wallpaper is described by a map with a `kind`:
//   dynamic  {name, light, dark}   two pictures, one per appearance
//   photo    {name, file}          a picture the account added
//   video    {name, file, still}   a video the account added: its first frame on the
//                                  desktop, the video itself on the lock screen and in
//                                  the screen saver
class Wallpapers : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList dynamic READ dynamic CONSTANT)
    Q_PROPERTY(QVariantList photos READ photos NOTIFY libraryChanged)
    Q_PROPERTY(QVariantList videos READ videos NOTIFY libraryChanged)
    // One wallpaper on every desktop, or one for each.
    Q_PROPERTY(bool allSpaces READ allSpaces WRITE setAllSpaces NOTIFY changed)
    // The wallpaper of the desktop that is showing.
    Q_PROPERTY(QVariantMap current READ current NOTIFY changed)
    // Minutes without input before the screen saver starts; 0 is never.
    Q_PROPERTY(int screenSaverMinutes READ screenSaverMinutes WRITE setScreenSaverMinutes NOTIFY changed)

public:
    explicit Wallpapers(QObject *parent = nullptr);

    QVariantList dynamic() const;
    QVariantList photos() const;
    QVariantList videos() const;

    bool allSpaces() const;
    void setAllSpaces(bool allSpaces);
    QVariantMap current() const;
    int screenSaverMinutes() const;
    void setScreenSaverMinutes(int minutes);

    // Makes `wallpaper` the one on the desktop that is showing, or on all of them.
    Q_INVOKABLE void choose(const QVariantMap &wallpaper);
    Q_INVOKABLE void addPhoto(const QUrl &file);
    Q_INVOKABLE void addVideo(const QUrl &file);
    // Takes a photo or video out of the account's library.
    Q_INVOKABLE void remove(const QVariantMap &wallpaper);

    // The picture file `wallpaper` shows on a desktop in that appearance.
    Q_INVOKABLE QString picture(const QVariantMap &wallpaper, bool dark) const;
    // The video of `wallpaper` to play: a version this computer plays smoothly
    // (shell/film/waveos-film). Nothing if it is not a video, or there is none such (yet).
    Q_INVOKABLE QString video(const QVariantMap &wallpaper) const;
    // The video file of `wallpaper` as it was added, or nothing if it is not a video.
    QString film(const QVariantMap &wallpaper) const;
    // Whether its picture is one to fill a screen with, not a video's small thumbnail.
    bool sharp(const QVariantMap &wallpaper, bool dark) const;
    Q_INVOKABLE bool same(const QVariantMap &one, const QVariantMap &other) const;

Q_SIGNALS:
    void changed();
    void libraryChanged();

private Q_SLOTS:
    void spaceChanged(const QString &space);

private:
    void read();
    void write();
    void makeStill(const QString &video, const QString &still);

    QFileSystemWatcher m_watcher;
    QString m_space;
    bool m_allSpaces = true;
    QVariantMap m_choice;
    // By the id of a desktop.
    QVariantMap m_spaces;
    int m_screenSaverMinutes = 0;
};
