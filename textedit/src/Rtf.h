#pragma once

#include <QByteArray>
#include <QColor>
#include <QString>
#include <QTextListFormat>

class QTextDocument;

// Rich Text Format, which Qt has no reader or writer for: the part of it TextEdit's own
// documents use. Reading takes fonts, sizes, bold, italic, underline, strikethrough,
// super- and subscript, text and background colours, alignment, indents, paragraph
// spacing, line spacing, tab stops, lists (the common form: a list table, and \ls on
// each of a list's paragraphs), links (HYPERLINK fields) and Unicode; what it does not
// know (pictures, tables, styles, headers) it passes over, keeping the text. Writing puts
// out the same.
//
// Sizes: RTF counts in points (\fs in half points, the rest in twentieths). WaveOS's screen
// has a point to a pixel, so a 12-point font is set 12 pixels high and a twentieth of a
// point is a twentieth of a pixel.
namespace Rtf
{
// Fills `document` (emptied first) from `data`. Links are coloured `linkColor` and
// underlined. False if `data` is not RTF.
bool read(const QByteArray &data, QTextDocument *document, const QColor &linkColor);
// The document as RTF. Links coloured `linkColor` are written without that colour and
// underline, which reading gives them back.
QByteArray write(const QTextDocument *document, const QColor &linkColor);

// A list's kind of marker by the name RTF gives it (disc, circle, square, decimal,
// lower-alpha, upper-alpha, lower-roman, upper-roman), and back. A name it has no marker
// for (hyphen, check) is a disc.
QString markerName(QTextListFormat::Style style);
QTextListFormat::Style markerStyle(const QString &name);
// Whether a kind of marker counts (1. 2. 3.) rather than being a bullet.
bool isNumbered(QTextListFormat::Style style);
}
