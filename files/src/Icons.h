#pragma once

#include <KFileItem>

#include <QHash>
#include <QImage>
#include <QMutex>
#include <QObject>
#include <QQuickImageProvider>
#include <QSet>
#include <QTimer>
#include <QUrl>

// The pictures the interface shows, by URL:
//   image://icon/folder-documents      an icon of the system's icon theme, by name (the
//                                      blue folders of WaveOS-places, the apps' icons);
//   image://sym/clock/d9000000         one of Files's own symbols (icons/*.svg), drawn in
//                                      one colour, as the kit's are;
//   image://thumb/<n>                  a picture of a file's content (Thumbnails).
class ThemeIconProvider : public QQuickImageProvider
{
public:
    ThemeIconProvider();
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;
};

class SymbolProvider : public QQuickImageProvider
{
public:
    SymbolProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};

// Pictures of files' content (an image's own picture, a video's first frame, a PDF's
// first page), made by KIO's thumbnailers in the background and kept for as long as
// Files runs.
class Thumbnails : public QObject
{
    Q_OBJECT

public:
    static Thumbnails *self();

    // Whether a picture can be made of this kind of file.
    static bool canMake(const KFileItem &item);
    // Asks for the picture of `item`; ready() says when it is there.
    void request(const KFileItem &item);
    // The URL to show the picture by, or empty while there is none.
    QString source(const QUrl &url) const;
    QImage image(int id) const;

Q_SIGNALS:
    void ready(const QUrl &url);

private:
    Thumbnails();
    void startJob();

    mutable QMutex m_lock;
    QHash<int, QImage> m_images;
    QHash<QUrl, int> m_ids;
    int m_lastId = 0;
    QSet<QUrl> m_asked;
    KFileItemList m_waiting;
    QTimer m_batch;
};

class ThumbnailProvider : public QQuickImageProvider
{
public:
    ThumbnailProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};

// Sets the system's icon theme up for a process started outside the session (whose
// XDG_CONFIG_DIRS did not come along).
void setUpIconTheme();
