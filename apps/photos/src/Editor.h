#pragma once

#include <QImage>
#include <QJsonObject>
#include <QMutex>
#include <QObject>
#include <QQuickImageProvider>
#include <QTimer>
#include <QVariantMap>

class Library;

// Edit, as Photos has it: a photo's Adjust (light, colour, black and white), Filters and
// Crop (turn, flip, crop to a ratio), seen at once on a smaller copy while the sliders move,
// and kept as the photo's edits with Done, the file itself never written. Revert to Original
// takes every edit away.
class Editor : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString path READ path NOTIFY started)
    Q_PROPERTY(QVariantMap adjust READ adjust NOTIFY changed)
    Q_PROPERTY(QString filter READ filter NOTIFY changed)
    Q_PROPERTY(int rotation READ rotation NOTIFY changed)
    Q_PROPERTY(bool flipped READ flipped NOTIFY changed)
    // The crop, of the turned picture, from 0 to 1: x, y, width, height.
    Q_PROPERTY(QVariantList crop READ crop NOTIFY changed)
    Q_PROPERTY(bool edited READ edited NOTIFY changed)
    Q_PROPERTY(bool changedSinceStart READ changedSinceStart NOTIFY changed)
    // The picture turned but not cropped: its width over its height (for the crop's frame).
    Q_PROPERTY(double turnedAspect READ turnedAspect NOTIFY changed)
    Q_PROPERTY(QString previewUrl READ previewUrl NOTIFY rendered)
    Q_PROPERTY(QString uncroppedUrl READ uncroppedUrl NOTIFY rendered)
    Q_PROPERTY(QStringList filters READ filters CONSTANT)

public:
    explicit Editor(Library *library, QObject *parent = nullptr);

    QString path() const { return m_path; }
    QVariantMap adjust() const;
    QString filter() const;
    int rotation() const;
    bool flipped() const;
    QVariantList crop() const;
    bool edited() const;
    bool changedSinceStart() const;
    double turnedAspect() const;
    QString previewUrl() const;
    QString uncroppedUrl() const;
    QStringList filters() const;

    Q_INVOKABLE void begin(const QString &path);
    Q_INVOKABLE void setAdjust(const QString &name, double value);
    Q_INVOKABLE void resetAdjust(const QStringList &names);
    Q_INVOKABLE void setFilter(const QString &filter);
    Q_INVOKABLE QString filterName(const QString &filter) const;
    Q_INVOKABLE QString filterUrl(const QString &filter) const;
    Q_INVOKABLE void rotate(int degrees);
    Q_INVOKABLE void flip();
    Q_INVOKABLE void setCrop(double x, double y, double w, double h);
    Q_INVOKABLE void resetCrop();
    // Undo while editing: the edits as they were before the last change.
    Q_INVOKABLE void undo();
    Q_INVOKABLE void revertToOriginal();
    Q_INVOKABLE void done();
    Q_INVOKABLE void cancel();

    // For the image provider ("image://edit/...").
    QImage image(const QString &id, const QSize &requested);

Q_SIGNALS:
    void started();
    void changed();
    void rendered();

private:
    void change(const QJsonObject &edits);
    void render();

    Library *m_library;
    QString m_path;
    QJsonObject m_edits;
    QJsonObject m_startEdits;
    QList<QJsonObject> m_history;
    QImage m_base; // the picture read the right way up, smaller
    QImage m_small; // a still smaller copy, for the filters' thumbnails
    QImage m_turned; // m_base turned and flipped
    QImage m_preview; // turned, cropped and adjusted
    QImage m_uncropped; // turned and adjusted
    int m_revision = 0;
    QTimer m_renderSoon;
    mutable QMutex m_lock;
};

class EditProvider : public QQuickImageProvider
{
public:
    explicit EditProvider(Editor *editor)
        : QQuickImageProvider(QQuickImageProvider::Image)
        , m_editor(editor)
    {
    }
    QImage requestImage(const QString &id, QSize *size, const QSize &requested) override
    {
        const QImage image = m_editor->image(id, requested);
        if (size) {
            *size = image.size();
        }
        return image;
    }

private:
    Editor *m_editor;
};
