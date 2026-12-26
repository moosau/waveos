#pragma once

#include <QColor>
#include <QQuickItem>
#include <QQuickPaintedItem>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QPainter;

// Preview's markup: highlights, underlines and strike-throughs on a PDF's text, notes,
// sketches and signatures, shapes and text boxes. While a document is open each is a map,
// as the window keeps them (qml/PreviewWindow.qml):
//
//     id        a name of its own (the annotation's /NM in the PDF)
//     page      the page it is on, from 0
//     kind      highlight, underline, strikeout, note, ink, rect, roundrect, oval, line,
//               arrow, polygon or text
//     x, y, w, h  where it is on the page, in points from the page's top left as it is
//               shown (Qt PDF's coordinates; a picture's pixels)
//     color     its colour (#rrggbb): the highlight's, the line's, the text's
//     fill      what it is filled with (#rrggbb), or "" for nothing
//     width     its line's width, in points
//     quads     the lines of text a highlight covers: x, y, w, h after one another
//     strokes   a sketch's or signature's strokes, each u, v after one another, as
//               fractions of the box (so that moving or sizing it is changing the box)
//     points    a polygon's corners, or a line's two ends, the same way
//     text      a note's or a text box's words; a highlight's, the text it covers
//     size      a text box's type size, in points
//     author, date  who made it and when (ISO 8601)
//
// In the PDF they are real annotations, which every PDF reader shows: Highlight, Underline,
// StrikeOut, Text (a note), Ink, Square, Circle, Line, Polygon and FreeText, each with its
// appearance drawn in, as Preview writes them. They are read and written with qpdf (its C
// library, libqpdf, which the system's printing filters bring), loaded when first needed.
namespace Markup
{
// Whether annotations can be written (libqpdf is there to load).
bool canWrite();
// The annotations of the kinds above in the PDF at `path`, page by page.
QVariantList read(const QString &path);
// Writes the PDF at `source` to `target` (which may be the same file) with `annotations`
// in place of the ones of the kinds above it had; other annotations (links, form fields)
// are kept. False, with what went wrong in `error`, if it could not.
bool write(const QString &source, const QVariantList &annotations, const QString &target, QString *error);
// Draws an annotation, at `scale` pixels to the point, its page's top left at (0, 0).
// Highlights are multiplied into what is under them, as a highlighter's ink is.
void paint(QPainter &painter, const QVariantMap &annotation, qreal scale);
// A text box's words as its lines, at its type size, in a box `width` wide.
QStringList wrap(const QString &text, qreal size, qreal width);
// A text box's height for its words, at its width.
qreal textHeight(const QString &text, qreal size, qreal width);
// The room round a text box's words, and the height of a line of them, as fractions of
// the type size.
constexpr qreal textInset = 4;
constexpr qreal lineHeight = 1.2;
}

// One annotation drawn on its page (or picture): an item as big as the annotation's box and
// `pad` round it, the annotation drawn in it at the page's zoom. Highlights are drawn by
// MultiplyRects instead.
class MarkupShape : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantMap annotation READ annotation WRITE setAnnotation NOTIFY annotationChanged)
    Q_PROPERTY(qreal zoom READ zoom WRITE setZoom NOTIFY zoomChanged)
    Q_PROPERTY(qreal pad READ pad WRITE setPad NOTIFY padChanged)

public:
    explicit MarkupShape(QQuickItem *parent = nullptr);

    QVariantMap annotation() const { return m_annotation; }
    void setAnnotation(const QVariantMap &annotation);
    qreal zoom() const { return m_zoom; }
    void setZoom(qreal zoom);
    qreal pad() const { return m_pad; }
    void setPad(qreal pad);

    void paint(QPainter *painter) override;

Q_SIGNALS:
    void annotationChanged();
    void zoomChanged();
    void padChanged();

private:
    QVariantMap m_annotation;
    qreal m_zoom = 1;
    qreal m_pad = 0;
};

// Rectangles in one colour multiplied into what is under them, as a highlighter's ink
// darkens the paper and leaves the type black: a highlight's lines, and the text chosen.
// `rects` is x, y, w, h after one another, in points; the item draws them at `zoom`.
class MultiplyRects : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantList rects READ rects WRITE setRects NOTIFY rectsChanged)
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY colorChanged)
    Q_PROPERTY(qreal zoom READ zoom WRITE setZoom NOTIFY zoomChanged)

public:
    explicit MultiplyRects(QQuickItem *parent = nullptr);

    QVariantList rects() const { return m_rects; }
    void setRects(const QVariantList &rects);
    QColor color() const { return m_color; }
    void setColor(const QColor &color);
    qreal zoom() const { return m_zoom; }
    void setZoom(qreal zoom);

Q_SIGNALS:
    void rectsChanged();
    void colorChanged();
    void zoomChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;

private:
    QVariantList m_rects;
    QColor m_color = Qt::yellow;
    qreal m_zoom = 1;
};
