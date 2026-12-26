#pragma once

#include <QQuickAsyncImageProvider>
#include <QThreadPool>

// "image://thumb/<revision>/<path>": a photo's thumbnail, with its edits drawn, made in
// threads of its own and kept on disk (~/.cache/waveos/waveos-photos/thumbnails) in two
// sizes, so a library of thousands scrolls at once the second time. A video's is a frame
// of it, from the desktop's thumbnailers (ffmpegthumbs, through KIO).
//
// "image://render/<revision>/<path>": the picture at the size asked, with its edits drawn,
// for the viewer once a photo is edited (an unedited one is shown from its file).
class ThumbnailProvider : public QQuickAsyncImageProvider
{
public:
    ThumbnailProvider(bool full);
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &requestedSize) override;

private:
    bool m_full;
    QThreadPool m_pool;
};
