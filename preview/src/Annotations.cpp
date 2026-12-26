#include "Annotations.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFont>
#include <QFontMetricsF>
#include <QLibrary>
#include <QPainter>
#include <QPainterPath>
#include <QPdfDocument>
#include <QPdfSelection>
#include <QRegularExpression>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QTemporaryFile>
#include <QTimeZone>
#include <QUuid>

#include <cerrno>
#include <cmath>
#include <cstdio>
#include <fcntl.h>
#include <optional>
#include <sys/stat.h>
#include <unistd.h>

namespace
{
// ---- qpdf ------------------------------------------------------------------------------
//
// libqpdf's C interface (qpdf-c.h, which is stable from release to release), loaded when
// first needed: the system has the library (the printing filters use it) but not its
// headers, so what is used of it is declared here as qpdf 12 declares it.

using qpdf_data = struct _qpdf_data *;
using qpdf_error = struct _qpdf_error *;
using qpdf_oh = unsigned int;
using QPDF_BOOL = int;
using QPDF_ERROR_CODE = int;
constexpr QPDF_ERROR_CODE QPDF_ERRORS = 1 << 1;

struct Qpdf {
    bool loaded = false;
    qpdf_data (*init)() = nullptr;
    void (*cleanup)(qpdf_data *) = nullptr;
    void (*silence_errors)(qpdf_data) = nullptr;
    void (*set_suppress_warnings)(qpdf_data, QPDF_BOOL) = nullptr;
    QPDF_BOOL (*has_error)(qpdf_data) = nullptr;
    qpdf_error (*get_error)(qpdf_data) = nullptr;
    const char *(*get_error_full_text)(qpdf_data, qpdf_error) = nullptr;
    QPDF_ERROR_CODE (*read)(qpdf_data, const char *, const char *) = nullptr;
    QPDF_ERROR_CODE (*init_write)(qpdf_data, const char *) = nullptr;
    QPDF_ERROR_CODE (*write)(qpdf_data) = nullptr;
    int (*get_num_pages)(qpdf_data) = nullptr;
    qpdf_oh (*get_page_n)(qpdf_data, size_t) = nullptr;
    qpdf_oh (*parse)(qpdf_data, const char *) = nullptr;
    QPDF_BOOL (*is_array)(qpdf_data, qpdf_oh) = nullptr;
    QPDF_BOOL (*is_dictionary)(qpdf_data, qpdf_oh) = nullptr;
    QPDF_BOOL (*is_number)(qpdf_data, qpdf_oh) = nullptr;
    QPDF_BOOL (*is_string)(qpdf_data, qpdf_oh) = nullptr;
    QPDF_BOOL (*is_name_and_equals)(qpdf_data, qpdf_oh, const char *) = nullptr;
    QPDF_BOOL (*has_key)(qpdf_data, qpdf_oh, const char *) = nullptr;
    qpdf_oh (*get_key)(qpdf_data, qpdf_oh, const char *) = nullptr;
    int (*get_array_n_items)(qpdf_data, qpdf_oh) = nullptr;
    qpdf_oh (*get_array_item)(qpdf_data, qpdf_oh, int) = nullptr;
    double (*get_numeric_value)(qpdf_data, qpdf_oh) = nullptr;
    const char *(*get_name)(qpdf_data, qpdf_oh) = nullptr;
    const char *(*get_utf8_value)(qpdf_data, qpdf_oh) = nullptr;
    qpdf_oh (*new_array)(qpdf_data) = nullptr;
    qpdf_oh (*new_null)(qpdf_data) = nullptr;
    qpdf_oh (*new_stream)(qpdf_data) = nullptr;
    qpdf_oh (*new_unicode_string)(qpdf_data, const char *) = nullptr;
    qpdf_oh (*get_dict)(qpdf_data, qpdf_oh) = nullptr;
    void (*append_item)(qpdf_data, qpdf_oh, qpdf_oh) = nullptr;
    void (*replace_key)(qpdf_data, qpdf_oh, const char *, qpdf_oh) = nullptr;
    void (*remove_key)(qpdf_data, qpdf_oh, const char *) = nullptr;
    void (*replace_stream_data)(qpdf_data, qpdf_oh, const unsigned char *, size_t, qpdf_oh, qpdf_oh) = nullptr;
    qpdf_oh (*make_indirect_object)(qpdf_data, qpdf_oh) = nullptr;
};

const Qpdf &qpdf()
{
    static const Qpdf api = [] {
        Qpdf q;
        static QLibrary library(QStringLiteral("qpdf"), 30);
        if (!library.load()) {
            return q;
        }
        bool all = true;
        const auto get = [&all](auto &function, const char *name) {
            function = reinterpret_cast<std::remove_reference_t<decltype(function)>>(library.resolve(name));
            all = all && function;
        };
        get(q.init, "qpdf_init");
        get(q.cleanup, "qpdf_cleanup");
        get(q.silence_errors, "qpdf_silence_errors");
        get(q.set_suppress_warnings, "qpdf_set_suppress_warnings");
        get(q.has_error, "qpdf_has_error");
        get(q.get_error, "qpdf_get_error");
        get(q.get_error_full_text, "qpdf_get_error_full_text");
        get(q.read, "qpdf_read");
        get(q.init_write, "qpdf_init_write");
        get(q.write, "qpdf_write");
        get(q.get_num_pages, "qpdf_get_num_pages");
        get(q.get_page_n, "qpdf_get_page_n");
        get(q.parse, "qpdf_oh_parse");
        get(q.is_array, "qpdf_oh_is_array");
        get(q.is_dictionary, "qpdf_oh_is_dictionary");
        get(q.is_number, "qpdf_oh_is_number");
        get(q.is_string, "qpdf_oh_is_string");
        get(q.is_name_and_equals, "qpdf_oh_is_name_and_equals");
        get(q.has_key, "qpdf_oh_has_key");
        get(q.get_key, "qpdf_oh_get_key");
        get(q.get_array_n_items, "qpdf_oh_get_array_n_items");
        get(q.get_array_item, "qpdf_oh_get_array_item");
        get(q.get_numeric_value, "qpdf_oh_get_numeric_value");
        get(q.get_name, "qpdf_oh_get_name");
        get(q.get_utf8_value, "qpdf_oh_get_utf8_value");
        get(q.new_array, "qpdf_oh_new_array");
        get(q.new_null, "qpdf_oh_new_null");
        get(q.new_stream, "qpdf_oh_new_stream");
        get(q.new_unicode_string, "qpdf_oh_new_unicode_string");
        get(q.get_dict, "qpdf_oh_get_dict");
        get(q.append_item, "qpdf_oh_append_item");
        get(q.replace_key, "qpdf_oh_replace_key");
        get(q.remove_key, "qpdf_oh_remove_key");
        get(q.replace_stream_data, "qpdf_oh_replace_stream_data");
        get(q.make_indirect_object, "qpdf_make_indirect_object");
        q.loaded = all;
        return q;
    }();
    return api;
}

// A PDF open in qpdf, closed with it.
class Document
{
public:
    Document()
        : q(qpdf())
    {
        data = q.init();
        // Errors are asked for, not printed.
        q.silence_errors(data);
        q.set_suppress_warnings(data, 1);
    }
    ~Document() { q.cleanup(&data); }
    Document(const Document &) = delete;
    Document &operator=(const Document &) = delete;

    QString error()
    {
        if (!q.has_error(data)) {
            return {};
        }
        return QString::fromUtf8(q.get_error_full_text(data, q.get_error(data)));
    }

    // A dictionary's value for `key` (a name: "/Rect"), if it has one.
    std::optional<qpdf_oh> key(qpdf_oh dictionary, const char *key) const
    {
        if (!q.is_dictionary(data, dictionary) || !q.has_key(data, dictionary, key)) {
            return std::nullopt;
        }
        return q.get_key(data, dictionary, key);
    }
    // A page's value for a key it can take from the pages above it (/CropBox, /Rotate).
    std::optional<qpdf_oh> inherited(qpdf_oh page, const char *name) const
    {
        qpdf_oh node = page;
        for (int depth = 0; depth < 32; ++depth) {
            if (auto value = key(node, name)) {
                return value;
            }
            const auto parent = key(node, "/Parent");
            if (!parent) {
                break;
            }
            node = *parent;
        }
        return std::nullopt;
    }
    QList<double> numbers(std::optional<qpdf_oh> array) const
    {
        QList<double> values;
        if (!array || !q.is_array(data, *array)) {
            return values;
        }
        const int count = q.get_array_n_items(data, *array);
        for (int i = 0; i < count; ++i) {
            const qpdf_oh item = q.get_array_item(data, *array, i);
            values.append(q.is_number(data, item) ? q.get_numeric_value(data, item) : 0);
        }
        return values;
    }
    double number(std::optional<qpdf_oh> value, double otherwise) const
    {
        return value && q.is_number(data, *value) ? q.get_numeric_value(data, *value) : otherwise;
    }
    QString text(std::optional<qpdf_oh> value) const
    {
        return value && q.is_string(data, *value) ? QString::fromUtf8(q.get_utf8_value(data, *value)) : QString();
    }
    bool isName(std::optional<qpdf_oh> value, const char *name) const
    {
        return value && q.is_name_and_equals(data, *value, name);
    }
    qpdf_oh parse(const QByteArray &object) const { return q.parse(data, object.constData()); }
    void set(qpdf_oh dictionary, const char *key, qpdf_oh value) const { q.replace_key(data, dictionary, key, value); }
    void setText(qpdf_oh dictionary, const char *key, const QString &value) const
    {
        q.replace_key(data, dictionary, key, q.new_unicode_string(data, value.toUtf8().constData()));
    }

    const Qpdf &q;
    qpdf_data data = nullptr;
};

// ---- where a point of a page is ---------------------------------------------------------
//
// Qt PDF (PDFium) gives a page's points from its top left as it is shown: its crop box,
// turned by its /Rotate. A PDF's own are from the bottom left of its unturned page. This
// turns one into the other.
struct PageMap {
    double x0 = 0, y0 = 0, x1 = 612, y1 = 792;
    int rotate = 0;

    // The page's height as it is shown.
    double shownHeight() const { return rotate % 180 == 0 ? y1 - y0 : x1 - x0; }

    QPointF toUser(QPointF d) const
    {
        switch (rotate) {
        case 90:
            return {x0 + d.y(), y0 + d.x()};
        case 180:
            return {x1 - d.x(), y0 + d.y()};
        case 270:
            return {x1 - d.y(), y1 - d.x()};
        default:
            return {x0 + d.x(), y1 - d.y()};
        }
    }
    QPointF toShown(QPointF u) const
    {
        switch (rotate) {
        case 90:
            return {u.y() - y0, u.x() - x0};
        case 180:
            return {x1 - u.x(), u.y() - y0};
        case 270:
            return {y1 - u.y(), x1 - u.x()};
        default:
            return {u.x() - x0, y1 - u.y()};
        }
    }
    // The appearance's own space is the page as shown with y upward; this matrix puts it on
    // the page, so that what is drawn upright is upright however the page is turned.
    QByteArray matrix() const
    {
        switch (rotate) {
        case 90:
            return QByteArray("[0 1 -1 0 ") + QByteArray::number(x1) + ' ' + QByteArray::number(y0) + ']';
        case 180:
            return QByteArray("[-1 0 0 -1 ") + QByteArray::number(x1) + ' ' + QByteArray::number(y1) + ']';
        case 270:
            return QByteArray("[0 -1 1 0 ") + QByteArray::number(x0) + ' ' + QByteArray::number(y1) + ']';
        default:
            return QByteArray("[1 0 0 1 ") + QByteArray::number(x0) + ' ' + QByteArray::number(y0) + ']';
        }
    }
    QRectF userRect(const QRectF &shown) const
    {
        const QPointF a = toUser(shown.topLeft());
        const QPointF b = toUser(shown.bottomRight());
        return QRectF(QPointF(qMin(a.x(), b.x()), qMin(a.y(), b.y())), QPointF(qMax(a.x(), b.x()), qMax(a.y(), b.y())));
    }
};

PageMap pageMap(const Document &doc, qpdf_oh page)
{
    PageMap map;
    QList<double> box = doc.numbers(doc.inherited(page, "/CropBox"));
    if (box.size() != 4) {
        box = doc.numbers(doc.inherited(page, "/MediaBox"));
    }
    if (box.size() == 4) {
        map.x0 = qMin(box[0], box[2]);
        map.x1 = qMax(box[0], box[2]);
        map.y0 = qMin(box[1], box[3]);
        map.y1 = qMax(box[1], box[3]);
    }
    const int rotate = int(doc.number(doc.inherited(page, "/Rotate"), 0));
    map.rotate = ((rotate % 360) + 360) % 360 / 90 * 90;
    return map;
}

// ---- the kinds ---------------------------------------------------------------------------

struct Kind {
    const char *subtype;
    const char *name;
};
// The subtypes Preview edits, and what it calls each. A rounded rectangle is a Square the
// PDF marks as rounded (WOS_Shape), an arrow a Line with an arrowhead at its end.
const Kind kinds[] = {
    {"/Highlight", "highlight"}, {"/Underline", "underline"}, {"/StrikeOut", "strikeout"},
    {"/Text", "note"}, {"/Ink", "ink"}, {"/Square", "rect"}, {"/Circle", "oval"},
    {"/Line", "line"}, {"/Polygon", "polygon"}, {"/FreeText", "text"},
};

const char *subtypeOf(const QString &kind)
{
    if (kind == QLatin1String("roundrect")) {
        return "/Square";
    }
    if (kind == QLatin1String("arrow")) {
        return "/Line";
    }
    for (const Kind &k : kinds) {
        if (kind == QLatin1String(k.name)) {
            return k.subtype;
        }
    }
    return nullptr;
}

bool isMarkupKind(const QString &kind)
{
    return kind == QLatin1String("highlight") || kind == QLatin1String("underline") || kind == QLatin1String("strikeout");
}

QColor colourOf(const QList<double> &c)
{
    if (c.size() == 1) {
        return QColor::fromRgbF(c[0], c[0], c[0]);
    }
    if (c.size() == 3) {
        return QColor::fromRgbF(c[0], c[1], c[2]);
    }
    if (c.size() == 4) {
        return QColor::fromCmykF(c[0], c[1], c[2], c[3]).toRgb();
    }
    return {};
}

QString pdfDate(const QDateTime &utcOrLocal)
{
    const QDateTime when = utcOrLocal.toLocalTime();
    const int offset = when.offsetFromUtc() / 60;
    return QStringLiteral("D:%1%2%3'%4'")
        .arg(when.toString(QStringLiteral("yyyyMMddHHmmss")), offset < 0 ? QStringLiteral("-") : QStringLiteral("+"))
        .arg(qAbs(offset) / 60, 2, 10, QLatin1Char('0'))
        .arg(qAbs(offset) % 60, 2, 10, QLatin1Char('0'));
}

QDateTime fromPdfDate(QString text)
{
    if (text.startsWith(QLatin1String("D:"))) {
        text.remove(0, 2);
    }
    QDateTime when = QDateTime::fromString(text.left(14), QStringLiteral("yyyyMMddHHmmss"));
    if (!when.isValid()) {
        return QDateTime::fromString(text.left(8), QStringLiteral("yyyyMMdd"));
    }
    // Its zone: Z, or +hh'mm' (or -).
    const QString zone = text.mid(14);
    if (zone.startsWith(QLatin1Char('Z'))) {
        when.setTimeZone(QTimeZone::UTC);
    } else if (zone.startsWith(QLatin1Char('+')) || zone.startsWith(QLatin1Char('-'))) {
        const int sign = zone.startsWith(QLatin1Char('-')) ? -1 : 1;
        const int seconds = zone.mid(1, 2).toInt() * 3600 + zone.mid(4, 2).toInt() * 60;
        when.setTimeZone(QTimeZone::fromSecondsAheadOfUtc(sign * seconds));
    }
    return when;
}

// ---- drawing an appearance ----------------------------------------------------------------

// A content stream, written in the appearance's space (the page as shown, y upward).
class Content
{
public:
    explicit Content(double height)
        : m_height(height)
    {
    }
    Content &n(double value)
    {
        QByteArray text = QByteArray::number(value, 'f', 3);
        while (text.contains('.') && (text.endsWith('0') || text.endsWith('.'))) {
            text.chop(1);
        }
        if (text == "-0") {
            text = "0";
        }
        m_data += text + ' ';
        return *this;
    }
    // A point of the page as shown, in the appearance's space.
    Content &p(QPointF shown) { return n(shown.x()).n(m_height - shown.y()); }
    Content &op(const char *op)
    {
        m_data += op;
        m_data += '\n';
        return *this;
    }
    Content &raw(const QByteArray &text)
    {
        m_data += text;
        return *this;
    }
    Content &fillColour(const QColor &c) { return n(c.redF()).n(c.greenF()).n(c.blueF()).op("rg"); }
    Content &strokeColour(const QColor &c) { return n(c.redF()).n(c.greenF()).n(c.blueF()).op("RG"); }
    Content &rect(const QRectF &r) { return p(r.bottomLeft()).n(r.width()).n(r.height()).op("re"); }
    Content &path(const QPainterPath &path)
    {
        for (int i = 0; i < path.elementCount(); ++i) {
            const QPainterPath::Element e = path.elementAt(i);
            if (e.type == QPainterPath::MoveToElement) {
                p(e).op("m");
            } else if (e.type == QPainterPath::LineToElement) {
                p(e).op("l");
            } else if (e.type == QPainterPath::CurveToElement) {
                p(e).p(path.elementAt(i + 1)).p(path.elementAt(i + 2)).op("c");
                i += 2;
            }
        }
        return *this;
    }
    QByteArray data() const { return m_data; }

private:
    double m_height;
    QByteArray m_data;
};

// Text as Helvetica's WinAnsi bytes, in a PDF string.
QByteArray pdfString(const QString &text)
{
    QByteArray out = "(";
    for (const QChar c : text) {
        uchar byte = '?';
        const char16_t u = c.unicode();
        static const QHash<char16_t, uchar> winAnsi{
            {0x2018, 0x91}, {0x2019, 0x92}, {0x201C, 0x93}, {0x201D, 0x94}, {0x2022, 0x95},
            {0x2013, 0x96}, {0x2014, 0x97}, {0x2026, 0x85}, {0x20AC, 0x80}, {0x2122, 0x99},
        };
        if (u >= 0x20 && u < 0x7F) {
            byte = uchar(u);
        } else if (u >= 0xA0 && u <= 0xFF) {
            byte = uchar(u);
        } else if (winAnsi.contains(u)) {
            byte = winAnsi.value(u);
        }
        if (byte == '(' || byte == ')' || byte == '\\') {
            out += '\\';
        }
        out += char(byte);
    }
    return out + ')';
}

QRectF boxOf(const QVariantMap &a)
{
    return QRectF(a.value(QStringLiteral("x")).toDouble(), a.value(QStringLiteral("y")).toDouble(),
                  a.value(QStringLiteral("w")).toDouble(), a.value(QStringLiteral("h")).toDouble());
}

// The fractions of the box an annotation keeps (`strokes`' or `points`'), on the page.
QList<QPointF> pointsIn(const QVariantList &fractions, const QRectF &box)
{
    QList<QPointF> points;
    for (int i = 0; i + 1 < fractions.size(); i += 2) {
        points.append(QPointF(box.x() + fractions[i].toDouble() * box.width(), box.y() + fractions[i + 1].toDouble() * box.height()));
    }
    return points;
}

QList<QRectF> quadsOf(const QVariantMap &a)
{
    const QVariantList flat = a.value(QStringLiteral("quads")).toList();
    QList<QRectF> quads;
    for (int i = 0; i + 3 < flat.size(); i += 4) {
        quads.append(QRectF(flat[i].toDouble(), flat[i + 1].toDouble(), flat[i + 2].toDouble(), flat[i + 3].toDouble()));
    }
    return quads;
}

// A line's arrowhead: its length, for a line `width` wide, as Preview draws it.
qreal arrowLength(qreal width)
{
    return 4 * width + 6;
}

// The shapes, as paths on the page as shown (in points): a rounded rectangle's corners, an
// arrow's head.
QPainterPath shapePath(const QString &kind, const QRectF &r)
{
    QPainterPath path;
    if (kind == QLatin1String("oval")) {
        path.addEllipse(r);
    } else if (kind == QLatin1String("roundrect")) {
        const qreal radius = qMin(r.width(), r.height()) * 0.18;
        path.addRoundedRect(r, radius, radius);
    } else {
        path.addRect(r);
    }
    return path;
}

QPolygonF arrowHead(QPointF from, QPointF to, qreal width)
{
    const qreal length = arrowLength(width);
    const QPointF d = to - from;
    const qreal span = std::hypot(d.x(), d.y());
    if (span < 0.01) {
        return {};
    }
    const QPointF along = d / span;
    const QPointF across(-along.y(), along.x());
    const QPointF base = to - along * length;
    return QPolygonF({to, base + across * length * 0.5, base - across * length * 0.5});
}

QColor colourValue(const QVariantMap &a, const char *key)
{
    const QString text = a.value(QLatin1String(key)).toString();
    return text.isEmpty() ? QColor() : QColor(text);
}

// What each kind's appearance draws, and the room round its box it needs (for a line's
// width, and the arrowhead).
QByteArray appearance(const QVariantMap &a, const PageMap &map, QRectF *bounds, QByteArray *resources)
{
    const QString kind = a.value(QStringLiteral("kind")).toString();
    const QRectF box = boxOf(a);
    const QColor colour = colourValue(a, "color");
    const QColor fill = colourValue(a, "fill");
    const qreal width = a.value(QStringLiteral("width"), 1).toDouble();
    Content c(map.shownHeight());
    *bounds = box;
    *resources = "<< >>";

    if (kind == QLatin1String("highlight")) {
        *resources = "<< /ExtGState << /GS0 << /Type /ExtGState /BM /Multiply /CA 1 /ca 1 >> >> >>";
        c.raw("/GS0 gs\n").fillColour(colour);
        for (const QRectF &q : quadsOf(a)) {
            c.rect(q);
        }
        c.op("f");
    } else if (kind == QLatin1String("underline") || kind == QLatin1String("strikeout")) {
        const bool under = kind == QLatin1String("underline");
        c.strokeColour(colour);
        for (const QRectF &q : quadsOf(a)) {
            const qreal thick = qMax(0.75, q.height() / 16);
            const qreal y = q.y() + q.height() * (under ? 0.92 : 0.55);
            c.n(thick).op("w").p({q.left(), y}).op("m").p({q.right(), y}).op("l").op("S");
        }
    } else if (kind == QLatin1String("ink")) {
        c.op("1 J 1 j").n(width).op("w").strokeColour(colour);
        for (const QVariant &stroke : a.value(QStringLiteral("strokes")).toList()) {
            const QList<QPointF> points = pointsIn(stroke.toList(), box);
            if (points.isEmpty()) {
                continue;
            }
            c.p(points[0]).op("m");
            for (int i = points.size() == 1 ? 0 : 1; i < points.size(); ++i) {
                c.p(points[i]).op("l");
            }
            c.op("S");
        }
        *bounds = box.adjusted(-width, -width, width, width);
    } else if (kind == QLatin1String("rect") || kind == QLatin1String("roundrect") || kind == QLatin1String("oval")) {
        // The line inside the box, as a Square's border is.
        const qreal inset = colour.isValid() ? width / 2 : 0;
        c.path(shapePath(kind, box.adjusted(inset, inset, -inset, -inset)));
        if (fill.isValid()) {
            c.fillColour(fill);
        }
        if (colour.isValid() && width > 0) {
            c.n(width).op("w").strokeColour(colour).op(fill.isValid() ? "B" : "S");
        } else {
            c.op(fill.isValid() ? "f" : "n");
        }
    } else if (kind == QLatin1String("line") || kind == QLatin1String("arrow")) {
        const QList<QPointF> ends = pointsIn(a.value(QStringLiteral("points")).toList(), box);
        if (ends.size() == 2) {
            QPointF to = ends[1];
            const QPolygonF head = kind == QLatin1String("arrow") ? arrowHead(ends[0], ends[1], width) : QPolygonF();
            if (!head.isEmpty()) {
                // The line stops inside the head, so that its end does not show past the point.
                to = (head[1] + head[2]) / 2 * 0.5 + ends[1] * 0.5;
            }
            c.op("1 J").n(width).op("w").strokeColour(colour).p(ends[0]).op("m").p(to).op("l").op("S");
            if (!head.isEmpty()) {
                c.fillColour(colour).p(head[0]).op("m").p(head[1]).op("l").p(head[2]).op("l").op("h f");
            }
            const qreal room = width + (head.isEmpty() ? 0 : arrowLength(width));
            *bounds = QRectF(ends[0], ends[1]).normalized().adjusted(-room, -room, room, room);
        }
    } else if (kind == QLatin1String("polygon")) {
        const QList<QPointF> corners = pointsIn(a.value(QStringLiteral("points")).toList(), box);
        if (!corners.isEmpty()) {
            c.op("1 j").p(corners[0]).op("m");
            for (int i = 1; i < corners.size(); ++i) {
                c.p(corners[i]).op("l");
            }
            c.op("h");
            if (fill.isValid()) {
                c.fillColour(fill);
            }
            if (colour.isValid() && width > 0) {
                c.n(width).op("w").strokeColour(colour).op(fill.isValid() ? "B" : "S");
            } else {
                c.op(fill.isValid() ? "f" : "n");
            }
        }
        *bounds = box.adjusted(-width, -width, width, width);
    } else if (kind == QLatin1String("text")) {
        *resources = "<< /Font << /Helv << /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >> >> >>";
        if (fill.isValid()) {
            c.fillColour(fill).rect(box).op("f");
        }
        if (colour.isValid() && width > 0 && a.value(QStringLiteral("border")).toBool()) {
            c.n(width).op("w").strokeColour(colour).rect(box.adjusted(width / 2, width / 2, -width / 2, -width / 2)).op("S");
        }
        const qreal size = a.value(QStringLiteral("size"), 14).toDouble();
        const QColor ink = colourValue(a, "textColor").isValid() ? colourValue(a, "textColor") : QColor(Qt::black);
        const QStringList lines = Markup::wrap(a.value(QStringLiteral("text")).toString(), size, box.width() - 2 * Markup::textInset);
        c.op("BT").raw("/Helv ").n(size).op("Tf").fillColour(ink);
        for (int i = 0; i < lines.size(); ++i) {
            const QPointF at(box.x() + Markup::textInset, box.y() + Markup::textInset + size * 0.8 + i * size * Markup::lineHeight);
            c.op("1 0 0 1").p(at).op("Tm").raw(pdfString(lines[i])).raw(" Tj\n");
        }
        c.op("ET");
    } else if (kind == QLatin1String("note")) {
        // A note's square, as Preview draws one: yellow with a deeper rim and three lines.
        const QRectF r = box.adjusted(0.5, 0.5, -0.5, -0.5);
        c.fillColour(QColor(252, 232, 104)).strokeColour(QColor(214, 180, 60)).op("1 w")
            .path(shapePath(QStringLiteral("roundrect"), r)).op("B");
        c.strokeColour(QColor(160, 130, 30)).op("0.8 w");
        for (int i = 1; i <= 3; ++i) {
            const qreal y = r.y() + r.height() * (0.2 + 0.2 * i);
            c.p({r.x() + r.width() * 0.22, y}).op("m").p({r.right() - r.width() * 0.22, y}).op("l").op("S");
        }
    }
    return c.data();
}

QByteArray numberList(const QList<double> &values)
{
    QByteArray out = "[";
    for (int i = 0; i < values.size(); ++i) {
        out += (i ? " " : "") + QByteArray::number(values[i], 'f', 3);
    }
    return out + ']';
}

QByteArray colourArray(const QColor &c)
{
    return numberList({c.redF(), c.greenF(), c.blueF()});
}

QByteArray rectArray(const QRectF &r)
{
    return numberList({r.left(), r.top(), r.right(), r.bottom()});
}

// The annotation `a` as a PDF annotation on `page`.
qpdf_oh makeAnnotation(const Document &doc, qpdf_oh page, const PageMap &map, const QVariantMap &a)
{
    const QString kind = a.value(QStringLiteral("kind")).toString();
    const QColor colour = colourValue(a, "color");
    const QColor fill = colourValue(a, "fill");
    const qreal width = a.value(QStringLiteral("width"), 1).toDouble();
    const QRectF box = boxOf(a);

    QRectF bounds;
    QByteArray resources;
    const QByteArray content = appearance(a, map, &bounds, &resources);
    const QRectF rect = map.userRect(bounds);

    QByteArray dict = "<< /Type /Annot /Subtype " + QByteArray(subtypeOf(kind)) + " /Rect " + rectArray(rect) + " /F 4";
    if (colour.isValid() && kind != QLatin1String("text")) {
        dict += " /C " + colourArray(colour);
    }
    if (kind == QLatin1String("text")) {
        const qreal size = a.value(QStringLiteral("size"), 14).toDouble();
        const QColor ink = colourValue(a, "textColor").isValid() ? colourValue(a, "textColor") : QColor(Qt::black);
        dict += " /DA (/Helv " + QByteArray::number(size, 'f', 1) + " Tf " + QByteArray::number(ink.redF(), 'f', 3) + ' '
              + QByteArray::number(ink.greenF(), 'f', 3) + ' ' + QByteArray::number(ink.blueF(), 'f', 3) + " rg)";
        if (fill.isValid()) {
            dict += " /C " + colourArray(fill);
        }
        dict += " /BS << /W " + QByteArray(a.value(QStringLiteral("border")).toBool() ? QByteArray::number(width) : "0") + " >>";
    } else if (fill.isValid()) {
        dict += " /IC " + colourArray(fill);
    }
    if (kind == QLatin1String("rect") || kind == QLatin1String("roundrect") || kind == QLatin1String("oval")
        || kind == QLatin1String("ink") || kind == QLatin1String("line") || kind == QLatin1String("arrow")
        || kind == QLatin1String("polygon")) {
        dict += " /BS << /W " + QByteArray::number(colour.isValid() ? width : 0) + " /S /S >>";
    }
    if (kind == QLatin1String("roundrect")) {
        dict += " /WOS_Shape /RoundedRectangle";
    }
    if (isMarkupKind(kind)) {
        QList<double> quads;
        for (const QRectF &q : quadsOf(a)) {
            for (const QPointF corner : {q.topLeft(), q.topRight(), q.bottomLeft(), q.bottomRight()}) {
                const QPointF u = map.toUser(corner);
                quads << u.x() << u.y();
            }
        }
        dict += " /QuadPoints " + numberList(quads);
    } else if (kind == QLatin1String("ink")) {
        dict += " /InkList [";
        for (const QVariant &stroke : a.value(QStringLiteral("strokes")).toList()) {
            QList<double> values;
            for (const QPointF point : pointsIn(stroke.toList(), box)) {
                const QPointF u = map.toUser(point);
                values << u.x() << u.y();
            }
            dict += numberList(values) + ' ';
        }
        dict += ']';
    } else if (kind == QLatin1String("line") || kind == QLatin1String("arrow")) {
        QList<double> values;
        for (const QPointF point : pointsIn(a.value(QStringLiteral("points")).toList(), box)) {
            const QPointF u = map.toUser(point);
            values << u.x() << u.y();
        }
        dict += " /L " + numberList(values);
        if (kind == QLatin1String("arrow")) {
            dict += " /LE [/None /ClosedArrow]";
            if (!fill.isValid() && colour.isValid()) {
                dict += " /IC " + colourArray(colour);
            }
        }
    } else if (kind == QLatin1String("polygon")) {
        QList<double> values;
        for (const QPointF point : pointsIn(a.value(QStringLiteral("points")).toList(), box)) {
            const QPointF u = map.toUser(point);
            values << u.x() << u.y();
        }
        dict += " /Vertices " + numberList(values);
    } else if (kind == QLatin1String("note")) {
        dict += " /Name /Note /Open false";
    }
    const QDateTime when = QDateTime::fromString(a.value(QStringLiteral("date")).toString(), Qt::ISODate);
    const QByteArray date = pdfDate(when.isValid() ? when : QDateTime::currentDateTime()).toLatin1();
    dict += " /M (" + date + ") /CreationDate (" + date + ") >>";

    const qpdf_oh annotation = doc.parse(dict);
    doc.set(annotation, "/P", page);
    const QString id = a.value(QStringLiteral("id")).toString();
    doc.setText(annotation, "/NM", id.isEmpty() ? QUuid::createUuid().toString(QUuid::WithoutBraces) : id);
    if (!a.value(QStringLiteral("author")).toString().isEmpty()) {
        doc.setText(annotation, "/T", a.value(QStringLiteral("author")).toString());
    }
    // A highlight's Contents is a note on it, which Preview does not write; a note's and a
    // text box's are their words.
    if (kind == QLatin1String("note") || kind == QLatin1String("text")) {
        doc.setText(annotation, "/Contents", a.value(QStringLiteral("text")).toString());
    }

    // Its appearance, in the page's space as shown (turned onto the page by its matrix).
    const qpdf_oh stream = doc.q.new_stream(doc.data);
    const qpdf_oh streamDict = doc.q.get_dict(doc.data, stream);
    const double h = map.shownHeight();
    const QByteArray bbox = numberList({bounds.left(), h - bounds.bottom(), bounds.right(), h - bounds.top()});
    doc.set(streamDict, "/Type", doc.parse("/XObject"));
    doc.set(streamDict, "/Subtype", doc.parse("/Form"));
    doc.set(streamDict, "/BBox", doc.parse(bbox));
    doc.set(streamDict, "/Matrix", doc.parse(map.matrix()));
    doc.set(streamDict, "/Resources", doc.parse(resources));
    doc.q.replace_stream_data(doc.data, stream, reinterpret_cast<const unsigned char *>(content.constData()), size_t(content.size()),
                              doc.q.new_null(doc.data), doc.q.new_null(doc.data));
    const qpdf_oh ap = doc.parse("<< >>");
    doc.set(ap, "/N", stream);
    doc.set(annotation, "/AP", ap);
    return doc.q.make_indirect_object(doc.data, annotation);
}

// Whether an annotation already on a page is one of the kinds Preview edits (or the pop-up
// of one), and so is replaced on saving.
bool isEdited(const Document &doc, qpdf_oh annotation)
{
    const auto subtype = doc.key(annotation, "/Subtype");
    if (doc.isName(subtype, "/Popup")) {
        const auto parent = doc.key(annotation, "/Parent");
        return parent && isEdited(doc, *parent);
    }
    for (const Kind &k : kinds) {
        if (doc.isName(subtype, k.subtype)) {
            return true;
        }
    }
    return false;
}

// Points of a PDF (x, y after one another) as shown on the page.
QList<QPointF> shownPoints(const QList<double> &values, const PageMap &map)
{
    QList<QPointF> points;
    for (int i = 0; i + 1 < values.size(); i += 2) {
        points.append(map.toShown({values[i], values[i + 1]}));
    }
    return points;
}

QRectF boundsOf(const QList<QPointF> &points)
{
    if (points.isEmpty()) {
        return {};
    }
    // (QRectF::united would pass over the points, being rectangles of no size.)
    qreal x0 = points[0].x(), y0 = points[0].y(), x1 = x0, y1 = y0;
    for (const QPointF &p : points) {
        x0 = qMin(x0, p.x());
        y0 = qMin(y0, p.y());
        x1 = qMax(x1, p.x());
        y1 = qMax(y1, p.y());
    }
    QRectF r(QPointF(x0, y0), QPointF(x1, y1));
    // A box of no width or height still has fractions to keep.
    if (r.width() < 1) {
        r.adjust(-0.5, 0, 0.5, 0);
    }
    if (r.height() < 1) {
        r.adjust(0, -0.5, 0, 0.5);
    }
    return r;
}

QVariantList fractions(const QList<QPointF> &points, const QRectF &box)
{
    QVariantList out;
    for (const QPointF &p : points) {
        out << (p.x() - box.x()) / box.width() << (p.y() - box.y()) / box.height();
    }
    return out;
}

QString hexOf(const QColor &c)
{
    return c.isValid() ? c.name(QColor::HexRgb) : QString();
}
}

namespace Markup
{
bool canWrite()
{
    return qpdf().loaded;
}

QStringList wrap(const QString &text, qreal size, qreal width)
{
    // Measured ten times as large, for widths true to a fraction of a point.
    QFont font(QStringLiteral("Helvetica"));
    font.setPixelSize(qMax(1, qRound(size * 10)));
    const QFontMetricsF metrics(font);
    const qreal room = qMax<qreal>(1, width) * 10;
    QStringList lines;
    for (const QString &paragraph : text.split(QLatin1Char('\n'))) {
        QString line;
        for (const QString &word : paragraph.split(QLatin1Char(' '))) {
            const QString tried = line.isEmpty() ? word : line + QLatin1Char(' ') + word;
            if (!line.isEmpty() && metrics.horizontalAdvance(tried) > room) {
                lines.append(line);
                line = word;
            } else {
                line = tried;
            }
        }
        lines.append(line);
    }
    return lines;
}

qreal textHeight(const QString &text, qreal size, qreal width)
{
    const int lines = qMax<qsizetype>(1, wrap(text, size, width - 2 * textInset).size());
    return 2 * textInset + lines * size * lineHeight;
}

QVariantList read(const QString &path)
{
    QVariantList found;
    if (!canWrite()) {
        return found;
    }
    Document doc;
    if (doc.q.read(doc.data, QFile::encodeName(path).constData(), "") & QPDF_ERRORS) {
        return found;
    }
    // The text under a highlight, for the sidebar, from Qt PDF.
    QPdfDocument pdf;
    const bool textToo = pdf.load(path) == QPdfDocument::Error::None;

    const int pages = doc.q.get_num_pages(doc.data);
    for (int index = 0; index < pages; ++index) {
        const qpdf_oh page = doc.q.get_page_n(doc.data, size_t(index));
        const auto annots = doc.key(page, "/Annots");
        if (!annots || !doc.q.is_array(doc.data, *annots)) {
            continue;
        }
        const PageMap map = pageMap(doc, page);
        const int count = doc.q.get_array_n_items(doc.data, *annots);
        for (int i = 0; i < count; ++i) {
            const qpdf_oh annotation = doc.q.get_array_item(doc.data, *annots, i);
            const auto subtype = doc.key(annotation, "/Subtype");
            QString kind;
            for (const Kind &k : kinds) {
                if (doc.isName(subtype, k.subtype)) {
                    kind = QString::fromLatin1(k.name);
                }
            }
            if (kind.isEmpty()) {
                continue;
            }
            QVariantMap a;
            const QList<double> rect = doc.numbers(doc.key(annotation, "/Rect"));
            QRectF box = rect.size() == 4 ? boundsOf(shownPoints(rect, map)) : QRectF();
            const QColor colour = colourOf(doc.numbers(doc.key(annotation, "/C")));
            const QColor inner = colourOf(doc.numbers(doc.key(annotation, "/IC")));
            double width = doc.number(doc.key(annotation, "/BS") ? doc.key(*doc.key(annotation, "/BS"), "/W") : std::nullopt, -1);
            if (width < 0) {
                const QList<double> border = doc.numbers(doc.key(annotation, "/Border"));
                width = border.size() >= 3 ? border[2] : 1;
            }

            if (isMarkupKind(kind)) {
                const QList<QPointF> points = shownPoints(doc.numbers(doc.key(annotation, "/QuadPoints")), map);
                QVariantList quads;
                QStringList words;
                for (int q = 0; q + 3 < points.size(); q += 4) {
                    const QRectF r = boundsOf(points.mid(q, 4));
                    quads << r.x() << r.y() << r.width() << r.height();
                    if (textToo) {
                        const QPdfSelection s = pdf.getSelection(index, QPointF(r.left() + 0.5, r.center().y()), QPointF(r.right() - 0.5, r.center().y()));
                        words.append(s.text().simplified());
                    }
                }
                a.insert(QStringLiteral("quads"), quads);
                a.insert(QStringLiteral("text"), words.join(QLatin1Char(' ')).simplified());
                a.insert(QStringLiteral("color"), hexOf(colour.isValid() ? colour : QColor(248, 208, 106)));
            } else if (kind == QLatin1String("ink")) {
                const auto list = doc.key(annotation, "/InkList");
                QList<QList<QPointF>> strokes;
                QList<QPointF> all;
                if (list && doc.q.is_array(doc.data, *list)) {
                    for (int s = 0; s < doc.q.get_array_n_items(doc.data, *list); ++s) {
                        strokes.append(shownPoints(doc.numbers(doc.q.get_array_item(doc.data, *list, s)), map));
                        all += strokes.last();
                    }
                }
                box = boundsOf(all);
                QVariantList kept;
                for (const auto &stroke : std::as_const(strokes)) {
                    kept.append(QVariant(fractions(stroke, box)));
                }
                a.insert(QStringLiteral("strokes"), kept);
                a.insert(QStringLiteral("color"), hexOf(colour));
                a.insert(QStringLiteral("width"), width);
            } else if (kind == QLatin1String("line") || kind == QLatin1String("polygon")) {
                const QList<QPointF> points = shownPoints(doc.numbers(doc.key(annotation, kind == QLatin1String("line") ? "/L" : "/Vertices")), map);
                box = boundsOf(points);
                a.insert(QStringLiteral("points"), fractions(points, box));
                a.insert(QStringLiteral("color"), hexOf(colour));
                a.insert(QStringLiteral("width"), width);
                if (kind == QLatin1String("line")) {
                    const auto ends = doc.key(annotation, "/LE");
                    if (ends && doc.q.is_array(doc.data, *ends) && doc.q.get_array_n_items(doc.data, *ends) == 2) {
                        const qpdf_oh end = doc.q.get_array_item(doc.data, *ends, 1);
                        if (doc.isName(end, "/ClosedArrow") || doc.isName(end, "/OpenArrow")) {
                            kind = QStringLiteral("arrow");
                        }
                    }
                } else {
                    a.insert(QStringLiteral("fill"), hexOf(inner));
                }
            } else if (kind == QLatin1String("rect") || kind == QLatin1String("oval")) {
                if (kind == QLatin1String("rect") && doc.isName(doc.key(annotation, "/WOS_Shape"), "/RoundedRectangle")) {
                    kind = QStringLiteral("roundrect");
                }
                a.insert(QStringLiteral("color"), hexOf(colour));
                a.insert(QStringLiteral("fill"), hexOf(inner));
                a.insert(QStringLiteral("width"), width);
            } else if (kind == QLatin1String("text")) {
                const QString da = doc.text(doc.key(annotation, "/DA"));
                const QRegularExpressionMatch size = QRegularExpression(QStringLiteral("([0-9.]+)\\s+Tf")).match(da);
                const QRegularExpressionMatch rgb = QRegularExpression(QStringLiteral("([0-9.]+)\\s+([0-9.]+)\\s+([0-9.]+)\\s+rg")).match(da);
                a.insert(QStringLiteral("size"), size.hasMatch() && size.captured(1).toDouble() > 0 ? size.captured(1).toDouble() : 12.0);
                a.insert(QStringLiteral("textColor"), rgb.hasMatch() ? hexOf(QColor::fromRgbF(rgb.captured(1).toFloat(), rgb.captured(2).toFloat(), rgb.captured(3).toFloat())) : QStringLiteral("#000000"));
                a.insert(QStringLiteral("fill"), hexOf(colour));
                a.insert(QStringLiteral("color"), QStringLiteral("#000000"));
                a.insert(QStringLiteral("width"), width > 0 ? width : 1);
                a.insert(QStringLiteral("border"), width > 0);
                a.insert(QStringLiteral("text"), doc.text(doc.key(annotation, "/Contents")));
            } else if (kind == QLatin1String("note")) {
                // Drawn the size Preview draws a note, wherever its box says.
                box = QRectF(box.topLeft(), QSizeF(20, 20));
                a.insert(QStringLiteral("color"), hexOf(colour.isValid() ? colour : QColor(252, 232, 104)));
                a.insert(QStringLiteral("text"), doc.text(doc.key(annotation, "/Contents")));
            }
            QString id = doc.text(doc.key(annotation, "/NM"));
            if (id.isEmpty()) {
                id = QUuid::createUuid().toString(QUuid::WithoutBraces);
            }
            const QDateTime when = fromPdfDate(doc.text(doc.key(annotation, "/M")));
            a.insert(QStringLiteral("id"), id);
            a.insert(QStringLiteral("page"), index);
            a.insert(QStringLiteral("kind"), kind);
            a.insert(QStringLiteral("x"), box.x());
            a.insert(QStringLiteral("y"), box.y());
            a.insert(QStringLiteral("w"), box.width());
            a.insert(QStringLiteral("h"), box.height());
            a.insert(QStringLiteral("author"), doc.text(doc.key(annotation, "/T")));
            a.insert(QStringLiteral("date"), when.isValid() ? when.toString(Qt::ISODate) : QString());
            found.append(a);
        }
    }
    return found;
}

bool write(const QString &source, const QVariantList &annotations, const QString &target, QString *error)
{
    if (!canWrite()) {
        *error = QStringLiteral("The PDF library (libqpdf) isn’t installed.");
        return false;
    }
    const QFileInfo targetInfo(target);
    if (targetInfo.isSymLink()) {
        *error = QStringLiteral("The file is a link, so it wasn’t replaced.");
        return false;
    }
    // The file keeps its permissions; a new one gets what a new file is given. Read from the
    // opened file itself, never through a name that may since have become a link.
    const QByteArray targetName = QFile::encodeName(target);
    mode_t mode;
    const int existing = ::open(targetName.constData(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW);
    if (existing >= 0) {
        struct stat targetStat;
        const bool whole = ::fstat(existing, &targetStat) == 0 && S_ISREG(targetStat.st_mode);
        ::close(existing);
        if (!whole) {
            *error = QStringLiteral("The file couldn’t be replaced.");
            return false;
        }
        mode = targetStat.st_mode & 07777;
    } else if (errno == ELOOP) {
        *error = QStringLiteral("The file is a link, so it wasn’t replaced.");
        return false;
    } else if (errno == ENOENT) {
        const mode_t before = ::umask(0);
        ::umask(before);
        mode = 0666 & ~before;
    } else {
        *error = QStringLiteral("The file couldn’t be replaced.");
        return false;
    }
    // Written beside the file, then put in its place at once, so that a file is never
    // left half written. The temporary name is new and random and the file is opened by
    // us alone: another account cannot have put a link there or swap it while it is written.
    QTemporaryFile temporary(targetInfo.absolutePath() + QStringLiteral("/.") + targetInfo.fileName() + QStringLiteral(".saving-XXXXXX"));
    if (!temporary.open()) {
        *error = QStringLiteral("The file couldn’t be replaced.");
        return false;
    }
    const QByteArray temporaryName = QFile::encodeName(temporary.fileName());
    {
        Document doc;
        if (doc.q.read(doc.data, QFile::encodeName(source).constData(), "") & QPDF_ERRORS) {
            *error = doc.error();
            return false;
        }
        QHash<int, QVariantList> byPage;
        for (const QVariant &annotation : annotations) {
            const QVariantMap a = annotation.toMap();
            if (subtypeOf(a.value(QStringLiteral("kind")).toString())) {
                byPage[a.value(QStringLiteral("page")).toInt()].append(a);
            }
        }
        const int pages = doc.q.get_num_pages(doc.data);
        for (int index = 0; index < pages; ++index) {
            const qpdf_oh page = doc.q.get_page_n(doc.data, size_t(index));
            const auto old = doc.key(page, "/Annots");
            const qpdf_oh kept = doc.q.new_array(doc.data);
            int count = 0;
            if (old && doc.q.is_array(doc.data, *old)) {
                for (int i = 0; i < doc.q.get_array_n_items(doc.data, *old); ++i) {
                    const qpdf_oh annotation = doc.q.get_array_item(doc.data, *old, i);
                    if (!isEdited(doc, annotation)) {
                        doc.q.append_item(doc.data, kept, annotation);
                        ++count;
                    }
                }
            }
            if (!old && !byPage.contains(index)) {
                continue;
            }
            const PageMap map = pageMap(doc, page);
            for (const QVariant &annotation : byPage.value(index)) {
                doc.q.append_item(doc.data, kept, makeAnnotation(doc, page, map, annotation.toMap()));
                ++count;
            }
            if (count > 0) {
                doc.set(page, "/Annots", kept);
            } else {
                doc.q.remove_key(doc.data, page, "/Annots");
            }
        }
        if ((doc.q.init_write(doc.data, temporaryName.constData()) & QPDF_ERRORS)
            || (doc.q.write(doc.data) & QPDF_ERRORS)) {
            *error = doc.error();
            return false;
        }
    }
    // Only the file this put there by name, still the file it opened, is given the old mode
    // and moved over the target.
    struct stat made, now;
    if (::fstat(temporary.handle(), &made) != 0 || ::lstat(temporaryName.constData(), &now) != 0
        || !S_ISREG(now.st_mode) || made.st_dev != now.st_dev || made.st_ino != now.st_ino
        || ::fchmod(temporary.handle(), mode) != 0) {
        *error = QStringLiteral("The file couldn’t be replaced.");
        return false;
    }
    if (std::rename(temporaryName.constData(), targetName.constData()) != 0) {
        *error = QStringLiteral("The file couldn’t be replaced.");
        return false;
    }
    temporary.setAutoRemove(false);
    return true;
}

void paint(QPainter &painter, const QVariantMap &a, qreal scale)
{
    const QString kind = a.value(QStringLiteral("kind")).toString();
    const QRectF box = boxOf(a);
    const QColor colour = colourValue(a, "color");
    const QColor fill = colourValue(a, "fill");
    const qreal width = a.value(QStringLiteral("width"), 1).toDouble();
    painter.save();
    painter.setRenderHint(QPainter::Antialiasing);
    painter.scale(scale, scale);

    const auto pen = [&](const QColor &c, qreal w) {
        QPen p(c, w);
        p.setCapStyle(Qt::RoundCap);
        p.setJoinStyle(Qt::RoundJoin);
        return p;
    };

    if (kind == QLatin1String("highlight")) {
        painter.setCompositionMode(QPainter::CompositionMode_Multiply);
        for (const QRectF &q : quadsOf(a)) {
            painter.fillRect(q, colour);
        }
    } else if (kind == QLatin1String("underline") || kind == QLatin1String("strikeout")) {
        const bool under = kind == QLatin1String("underline");
        for (const QRectF &q : quadsOf(a)) {
            const qreal thick = qMax(0.75, q.height() / 16);
            const qreal y = q.y() + q.height() * (under ? 0.92 : 0.55);
            QPen p(colour, thick);
            p.setCapStyle(Qt::FlatCap);
            painter.setPen(p);
            painter.drawLine(QPointF(q.left(), y), QPointF(q.right(), y));
        }
    } else if (kind == QLatin1String("ink")) {
        painter.setPen(pen(colour, width));
        for (const QVariant &stroke : a.value(QStringLiteral("strokes")).toList()) {
            const QList<QPointF> points = pointsIn(stroke.toList(), box);
            if (points.size() == 1) {
                painter.drawPoint(points[0]);
            } else {
                painter.drawPolyline(points.constData(), int(points.size()));
            }
        }
    } else if (kind == QLatin1String("rect") || kind == QLatin1String("roundrect") || kind == QLatin1String("oval")) {
        const qreal inset = colour.isValid() ? width / 2 : 0;
        painter.setPen(colour.isValid() && width > 0 ? pen(colour, width) : QPen(Qt::NoPen));
        painter.setBrush(fill.isValid() ? QBrush(fill) : QBrush(Qt::NoBrush));
        painter.drawPath(shapePath(kind, box.adjusted(inset, inset, -inset, -inset)));
    } else if (kind == QLatin1String("line") || kind == QLatin1String("arrow")) {
        const QList<QPointF> ends = pointsIn(a.value(QStringLiteral("points")).toList(), box);
        if (ends.size() == 2) {
            QPointF to = ends[1];
            const QPolygonF head = kind == QLatin1String("arrow") ? arrowHead(ends[0], ends[1], width) : QPolygonF();
            if (!head.isEmpty()) {
                to = (head[1] + head[2]) / 2 * 0.5 + ends[1] * 0.5;
            }
            painter.setPen(pen(colour, width));
            painter.drawLine(ends[0], to);
            if (!head.isEmpty()) {
                painter.setPen(Qt::NoPen);
                painter.setBrush(colour);
                painter.drawPolygon(head);
            }
        }
    } else if (kind == QLatin1String("polygon")) {
        painter.setPen(colour.isValid() && width > 0 ? pen(colour, width) : QPen(Qt::NoPen));
        painter.setBrush(fill.isValid() ? QBrush(fill) : QBrush(Qt::NoBrush));
        painter.drawPolygon(QPolygonF(pointsIn(a.value(QStringLiteral("points")).toList(), box)));
    } else if (kind == QLatin1String("text")) {
        if (fill.isValid()) {
            painter.fillRect(box, fill);
        }
        if (colour.isValid() && width > 0 && a.value(QStringLiteral("border")).toBool()) {
            painter.setPen(QPen(colour, width));
            painter.drawRect(box.adjusted(width / 2, width / 2, -width / 2, -width / 2));
        }
        const qreal size = a.value(QStringLiteral("size"), 14).toDouble();
        const QColor ink = colourValue(a, "textColor").isValid() ? colourValue(a, "textColor") : QColor(Qt::black);
        // Drawn at the screen's size and placed in points, so the type is sharp at any zoom.
        painter.restore();
        painter.save();
        painter.setRenderHint(QPainter::Antialiasing);
        QFont font(QStringLiteral("Helvetica"));
        font.setPixelSize(qMax(1, qRound(size * scale)));
        painter.setFont(font);
        painter.setPen(ink);
        const QStringList lines = wrap(a.value(QStringLiteral("text")).toString(), size, box.width() - 2 * textInset);
        for (int i = 0; i < lines.size(); ++i) {
            const QPointF at(box.x() + textInset, box.y() + textInset + size * 0.8 + i * size * lineHeight);
            painter.drawText(at * scale, lines[i]);
        }
    } else if (kind == QLatin1String("note")) {
        const QRectF r = box.adjusted(0.5, 0.5, -0.5, -0.5);
        painter.setPen(QPen(QColor(214, 180, 60), 1));
        painter.setBrush(QColor(252, 232, 104));
        painter.drawPath(shapePath(QStringLiteral("roundrect"), r));
        painter.setPen(QPen(QColor(160, 130, 30), 0.8));
        for (int i = 1; i <= 3; ++i) {
            const qreal y = r.y() + r.height() * (0.2 + 0.2 * i);
            painter.drawLine(QPointF(r.x() + r.width() * 0.22, y), QPointF(r.right() - r.width() * 0.22, y));
        }
    }
    painter.restore();
}
}

// ---- MarkupShape -------------------------------------------------------------------------

MarkupShape::MarkupShape(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
}

void MarkupShape::setAnnotation(const QVariantMap &annotation)
{
    if (annotation == m_annotation) {
        return;
    }
    m_annotation = annotation;
    Q_EMIT annotationChanged();
    update();
}

void MarkupShape::setZoom(qreal zoom)
{
    if (qFuzzyCompare(zoom, m_zoom)) {
        return;
    }
    m_zoom = zoom;
    Q_EMIT zoomChanged();
    update();
}

void MarkupShape::setPad(qreal pad)
{
    if (qFuzzyCompare(pad, m_pad)) {
        return;
    }
    m_pad = pad;
    Q_EMIT padChanged();
    update();
}

void MarkupShape::paint(QPainter *painter)
{
    if (m_annotation.value(QStringLiteral("kind")).toString() == QLatin1String("highlight")) {
        return;
    }
    // The item starts `pad` before the annotation's box.
    QVariantMap here = m_annotation;
    here.insert(QStringLiteral("x"), m_pad / m_zoom);
    here.insert(QStringLiteral("y"), m_pad / m_zoom);
    const QRectF box = boxOf(m_annotation);
    if (m_annotation.contains(QStringLiteral("quads"))) {
        QVariantList moved;
        for (const QRectF &q : quadsOf(m_annotation)) {
            moved << q.x() - box.x() + m_pad / m_zoom << q.y() - box.y() + m_pad / m_zoom << q.width() << q.height();
        }
        here.insert(QStringLiteral("quads"), moved);
    }
    Markup::paint(*painter, here, m_zoom);
}

// ---- MultiplyRects -----------------------------------------------------------------------
//
// Qt Quick draws with plain alpha; a highlighter's ink multiplies. The scene graph's own
// flat colour shaders (which Qt Quick carries inside itself) are used, with the blending
// set to multiply the colour into what is drawn under it: premultiplied, out = src × dst +
// dst × (1 − src alpha), which is dst × mix(1, colour, alpha).

namespace
{
class MultiplyMaterial : public QSGMaterial
{
public:
    MultiplyMaterial() { setFlag(Blending); }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType type;
        return &type;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;
    int compare(const QSGMaterial *other) const override
    {
        const QRgb a = color.rgba();
        const QRgb b = static_cast<const MultiplyMaterial *>(other)->color.rgba();
        return a == b ? 0 : (a < b ? -1 : 1);
    }
    QColor color;
};

class MultiplyShader : public QSGMaterialShader
{
public:
    MultiplyShader()
    {
        setShaderFileName(VertexStage, QStringLiteral(":/qt-project.org/scenegraph/shaders_ng/flatcolor.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt-project.org/scenegraph/shaders_ng/flatcolor.frag.qsb"));
        setFlag(UpdatesGraphicsPipelineState);
    }
    bool updateUniformData(RenderState &state, QSGMaterial *newMaterial, QSGMaterial *oldMaterial) override
    {
        QByteArray *buffer = state.uniformData();
        bool changed = false;
        if (state.isMatrixDirty()) {
            const QMatrix4x4 m = state.combinedMatrix();
            memcpy(buffer->data(), m.constData(), 64);
            changed = true;
        }
        auto *now = static_cast<MultiplyMaterial *>(newMaterial);
        auto *before = static_cast<MultiplyMaterial *>(oldMaterial);
        if (!before || before->color != now->color || state.isOpacityDirty()) {
            float r, g, b, a;
            now->color.getRgbF(&r, &g, &b, &a);
            const float o = state.opacity() * a;
            const float v[4] = {r * o, g * o, b * o, o};
            memcpy(buffer->data() + 64, v, 16);
            changed = true;
        }
        return changed;
    }
    bool updateGraphicsPipelineState(RenderState &, GraphicsPipelineState *ps, QSGMaterial *, QSGMaterial *) override
    {
        ps->blendEnable = true;
        ps->srcColor = GraphicsPipelineState::DstColor;
        ps->dstColor = GraphicsPipelineState::OneMinusSrcAlpha;
        ps->srcAlpha = GraphicsPipelineState::Zero;
        ps->dstAlpha = GraphicsPipelineState::One;
        return true;
    }
};

QSGMaterialShader *MultiplyMaterial::createShader(QSGRendererInterface::RenderMode) const
{
    return new MultiplyShader;
}
}

MultiplyRects::MultiplyRects(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
}

void MultiplyRects::setRects(const QVariantList &rects)
{
    if (rects == m_rects) {
        return;
    }
    m_rects = rects;
    Q_EMIT rectsChanged();
    update();
}

void MultiplyRects::setColor(const QColor &color)
{
    if (color == m_color) {
        return;
    }
    m_color = color;
    Q_EMIT colorChanged();
    update();
}

void MultiplyRects::setZoom(qreal zoom)
{
    if (qFuzzyCompare(zoom, m_zoom)) {
        return;
    }
    m_zoom = zoom;
    Q_EMIT zoomChanged();
    update();
}

QSGNode *MultiplyRects::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    const int count = int(m_rects.size() / 4);
    if (count == 0) {
        delete old;
        return nullptr;
    }
    auto *node = static_cast<QSGGeometryNode *>(old);
    if (!node) {
        node = new QSGGeometryNode;
        node->setGeometry(new QSGGeometry(QSGGeometry::defaultAttributes_Point2D(), 0));
        node->setFlag(QSGNode::OwnsGeometry);
        node->setMaterial(new MultiplyMaterial);
        node->setFlag(QSGNode::OwnsMaterial);
    }
    QSGGeometry *geometry = node->geometry();
    geometry->setDrawingMode(QSGGeometry::DrawTriangles);
    geometry->allocate(count * 6);
    QSGGeometry::Point2D *v = geometry->vertexDataAsPoint2D();
    for (int i = 0; i < count; ++i) {
        const float x0 = float(m_rects[i * 4].toDouble() * m_zoom);
        const float y0 = float(m_rects[i * 4 + 1].toDouble() * m_zoom);
        const float x1 = x0 + float(m_rects[i * 4 + 2].toDouble() * m_zoom);
        const float y1 = y0 + float(m_rects[i * 4 + 3].toDouble() * m_zoom);
        v[i * 6 + 0].set(x0, y0);
        v[i * 6 + 1].set(x1, y0);
        v[i * 6 + 2].set(x0, y1);
        v[i * 6 + 3].set(x1, y0);
        v[i * 6 + 4].set(x1, y1);
        v[i * 6 + 5].set(x0, y1);
    }
    node->markDirty(QSGNode::DirtyGeometry);
    static_cast<MultiplyMaterial *>(node->material())->color = m_color;
    node->markDirty(QSGNode::DirtyMaterial);
    return node;
}
