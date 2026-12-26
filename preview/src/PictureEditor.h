#pragma once

#include <QImage>
#include <QObject>
#include <QQuickImageProvider>
#include <QUrl>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// What Preview's Tools do to a picture: Adjust Color
// (exposure, contrast, highlights, shadows, saturation, temperature, tint, sepia and
// sharpness, seen as they are changed), Adjust Size, Instant Alpha (the colour clicked, and
// what touches it of colours near it, made see-through; dragging widens it), Crop, and the
// markup drawn into the picture when it is saved. The picture being edited is shown through
// the image provider "previewpicture" (imageUrl); until it is changed, the file itself.
// Each change can be undone (snapshot and restore).
class PictureEditor : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QUrl source READ source WRITE setSource NOTIFY sourceChanged)
    // What the window shows: the file, or the picture as it has been changed.
    Q_PROPERTY(QUrl imageUrl READ imageUrl NOTIFY changed)
    // Instant Alpha's choice, laid over the picture (empty when there is none).
    Q_PROPERTY(QUrl maskUrl READ maskUrl NOTIFY maskChanged)
    Q_PROPERTY(bool edited READ edited NOTIFY changed)
    Q_PROPERTY(QSize size READ size NOTIFY changed)
    Q_PROPERTY(bool hasMask READ hasMask NOTIFY maskChanged)

public:
    explicit PictureEditor(QObject *parent = nullptr);
    ~PictureEditor() override;

    QUrl source() const { return m_source; }
    void setSource(const QUrl &source);
    QUrl imageUrl() const;
    QUrl maskUrl() const;
    bool edited() const { return m_edited; }
    QSize size() const;
    bool hasMask() const { return !m_mask.isNull(); }

    // Adjust Color: the values shown while the panel is open (exposure, contrast,
    // highlights, shadows, saturation, temperature, tint, sepia, sharpness; 0 is none,
    // saturation's 1), drawn on a smaller copy until applied.
    Q_INVOKABLE void preview(const QVariantMap &adjustments);
    Q_INVOKABLE void applyAdjustments(const QVariantMap &adjustments);
    // Adjust Size, to `width` by `height` pixels.
    Q_INVOKABLE void resize(int width, int height);
    // Crop to a part of the picture (in its pixels).
    Q_INVOKABLE void crop(const QRect &area);
    // Instant Alpha: chooses the colour at `point` (the picture's pixels) and what touches it
    // within `tolerance` (0 to 100); then `removeChosen()` makes it see-through.
    Q_INVOKABLE void choose(const QPoint &point, qreal tolerance);
    Q_INVOKABLE void removeChosen();
    Q_INVOKABLE void clearChosen();
    // Draws markup into the picture for good (before it is turned, cropped or resized).
    Q_INVOKABLE void bake(const QVariantList &annotations);
    // Turns it (Rotate Left and Right), in steps of 90 degrees.
    Q_INVOKABLE void turn(int degrees);
    // An edit's place in the history, and going back to one.
    Q_INVOKABLE int snapshot();
    Q_INVOKABLE void restore(int index);
    // Whether saving it needs another format (a see-through JPEG becomes a PNG).
    Q_INVOKABLE bool needsConversion() const;
    // Where a converted picture goes: beside it, as a PNG.
    Q_INVOKABLE QUrl convertedUrl() const;
    // Saves with `annotations` drawn in; to `target`, or over the file. The file saved, or
    // an empty URL if it could not be written.
    Q_INVOKABLE QUrl save(const QVariantList &annotations, const QUrl &target = QUrl());
    // File > Export as PDF: the picture (and its markup) as a page of its size.
    Q_INVOKABLE bool exportPdf(const QVariantList &annotations, const QUrl &target);
    // Edit > Copy with a part chosen: that part, as a picture, on the clipboard.
    Q_INVOKABLE void copyArea(const QRect &area);

    // For the image provider: the picture shown, or the choice laid over it.
    static QImage imageFor(const QString &id, bool mask, const QSize &requested);

Q_SIGNALS:
    void sourceChanged();
    void changed();
    void maskChanged();

private:
    void load();
    void commit(const QImage &image);
    QImage current() const;
    QImage flattened(const QVariantList &annotations) const;

    QString m_id;
    QUrl m_source;
    QImage m_image;
    QImage m_preview;
    QImage m_mask;
    QList<QImage> m_history;
    int m_revision = 0;
    bool m_edited = false;
    bool m_loaded = false;
    // Instant Alpha's working copy (smaller than a large picture), and its scale.
    QImage m_small;
    qreal m_smallScale = 1;
    QPoint m_chosenAt;
    qreal m_tolerance = 0;
};

// Serves the pictures being edited to the windows' Image items.
class PictureProvider : public QQuickImageProvider
{
public:
    PictureProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};
