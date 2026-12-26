#pragma once

#include <QObject>
#include <QSize>
#include <QPointer>
#include <QRectF>
#include <QStringList>
#include <QUrl>
#include <QVariantMap>

class QPdfDocument;
class QQmlApplicationEngine;
class QQuickWindow;

// Preview itself: its windows (one PreviewWindow.qml a document: a PDF, or a picture), and
// the one Preview that runs: started again, it hands the files it was given to that one
// over the session bus, which opens each in a window of its own. And what the windows ask
// of the system about their files.
class Preview : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.waveos.Preview")

public:
    explicit Preview(QQmlApplicationEngine *engine, QObject *parent = nullptr);

    // Takes the bus name; false if another Preview has it.
    bool claim();
    // Asks the Preview that runs to open these; false if there was none to ask.
    static bool handOver(const QStringList &urls);
    // A path or URL typed on the command line, as a URL.
    static QString urlFromArgument(const QString &argument);

    // A window for the file at `url`. If the file is open already, its window comes
    // forward instead.
    Q_INVOKABLE void openDocument(const QString &url);
    // Where the open dialog starts.
    Q_INVOKABLE QUrl picturesFolder() const;

    // Whether the file is a PDF (by its content, as the system's MIME database tells).
    Q_INVOKABLE bool isPdf(const QUrl &url) const;
    // What Get Info shows: name, kind, size (in words), bytes, where, created, modified.
    Q_INVOKABLE QVariantMap fileFacts(const QUrl &url) const;
    // A picture's size in pixels as it is shown (turned upright), from its header; an
    // invalid size for a PDF or what cannot be read.
    Q_INVOKABLE QSize pictureSize(const QUrl &url) const;
    // What more there is to know about a picture, for the inspector's More Info: its format,
    // colours (the bits a pixel has, whether it can be see-through, its colour space) and
    // dots per inch. Reads the picture, so only asked for when shown.
    Q_INVOKABLE QVariantMap pictureDetails(const QUrl &url) const;
    // The pictures beside it in its folder, in name order (for Next and Previous Image).
    Q_INVOKABLE QStringList siblingImages(const QUrl &url) const;
    // Puts the file on the clipboard, as Files's Copy does.
    Q_INVOKABLE void copyFile(const QUrl &url) const;
    // Shows the file in Files, selected in its folder.
    Q_INVOKABLE void showInFiles(const QUrl &url) const;
    // Opens the file in another app the user picks (the desktop's chooser).
    Q_INVOKABLE void openWithOther(const QUrl &url) const;
    // Prints with the desktop's print dialog: the system's own lp for a PDF.
    Q_INVOKABLE void print(const QUrl &url) const;

    // The markup of a PDF: its annotations (src/Annotations.h), and writing them into it (to
    // `target`, which may be the file itself). Saving says what went wrong, or nothing.
    Q_INVOKABLE QVariantList readAnnotations(const QUrl &url) const;
    Q_INVOKABLE QString saveAnnotations(const QUrl &source, const QVariantList &annotations, const QUrl &target) const;
    // A text box's height for its words, at its type size and width.
    Q_INVOKABLE qreal textBoxHeight(const QString &text, qreal size, qreal width) const;
    // Who the markup is by: the user's full name (or login).
    Q_INVOKABLE QString userName() const;
    // Edit > Copy with a part of a page chosen: that part, as a picture.
    Q_INVOKABLE void copyPageArea(const QUrl &url, int page, const QRectF &area) const;
    // The text of a page between two points (as the pointer chose it): { text, quads }, the
    // quads each line's box, x, y, w, h after one another, in points.
    Q_INVOKABLE QVariantMap textBetween(const QUrl &url, int page, const QPointF &from, const QPointF &to);
    // Text on the clipboard.
    Q_INVOKABLE void copyText(const QString &text) const;

    int windowCount() const;

public Q_SLOTS:
    // From a second start: open these (the open dialog if there are none).
    Q_SCRIPTABLE void Open(const QStringList &urls, const QString &activationToken);

Q_SIGNALS:
    // Opened with nothing to open: the windows show the open dialog.
    void openRequested();

private:
    void activate(QQuickWindow *window);
    void quitWhenDone();

    QQmlApplicationEngine *m_engine;
    QList<QPointer<QQuickWindow>> m_windows;
    // The PDF whose text was last chosen in, kept open while text is chosen in it.
    QString m_textPath;
    QPdfDocument *m_textDocument = nullptr;
};
