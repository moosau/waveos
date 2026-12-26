#include "Rtf.h"

#include <QHash>
#include <cctype>
#include <QList>
#include <QRegularExpression>
#include <QSet>
#include <QStack>
#include <QStringList>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextFragment>
#include <QTextList>
#include <QTextOption>

namespace
{
// RTF's 8-bit text is Windows-1252 (\ansicpg1252); only its 0x80 to 0x9f row differs from
// Latin-1.
const char16_t cp1252Row[32] = {
    0x20AC, 0xFFFD, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160,
    0x2039, 0x0152, 0xFFFD, 0x017D, 0xFFFD, 0xFFFD, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022,
    0x2013, 0x2014, 0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0xFFFD, 0x017E, 0x0178,
};

QChar fromCp1252(uchar byte)
{
    return byte >= 0x80 && byte < 0xA0 ? QChar(cp1252Row[byte - 0x80]) : QChar(byte);
}

// A font of the font table: its family, and the style its name gives, if it gives one
// (fonts are named by their PostScript names: Times-Roman, Helvetica-BoldOblique).
struct Font {
    QString family;
    bool styled = false;
    bool bold = false;
    bool italic = false;
};

Font fontFromName(QString name)
{
    name = name.trimmed();
    if (name.endsWith(QLatin1Char(';'))) {
        name.chop(1);
    }
    Font font;
    // The usual interface font, which documents name: the system's sans.
    if (name.isEmpty() || name.startsWith(QLatin1Char('.'))) {
        font.family = QStringLiteral("Helvetica");
        return font;
    }
    if (name.contains(QLatin1Char(' '))) {
        // A family name as Windows writes it ("Times New Roman").
        font.family = name;
        return font;
    }
    QString family = name;
    QString style;
    const int dash = name.indexOf(QLatin1Char('-'));
    if (dash > 0) {
        family = name.left(dash);
        style = name.mid(dash + 1);
        font.styled = true;
    }
    font.bold = style.contains(QLatin1String("Bold")) || style.contains(QLatin1String("Black"))
                || style.contains(QLatin1String("Heavy"));
    font.italic = style.contains(QLatin1String("Italic")) || style.contains(QLatin1String("Oblique"));
    // PostScript names' suffixes, and the words of the family run together.
    for (const char *suffix : {"PSMT", "PS", "MT"}) {
        if (family.endsWith(QLatin1String(suffix)) && family.size() > int(qstrlen(suffix)) + 2) {
            family.chop(qstrlen(suffix));
            break;
        }
    }
    QString spaced;
    for (int i = 0; i < family.size(); ++i) {
        if (i > 0 && family.at(i).isUpper() && family.at(i - 1).isLower()) {
            spaced += QLatin1Char(' ');
        }
        spaced += family.at(i);
    }
    font.family = spaced;
    return font;
}

QString hyperlinkTarget(const QString &instruction)
{
    static const QRegularExpression quoted(QStringLiteral("HYPERLINK\\s+(?:\\\\l\\s+)?\"([^\"]*)\""));
    static const QRegularExpression bare(QStringLiteral("HYPERLINK\\s+(\\S+)"));
    QRegularExpressionMatch match = quoted.match(instruction);
    if (match.hasMatch()) {
        return match.captured(1);
    }
    match = bare.match(instruction);
    return match.hasMatch() ? match.captured(1) : QString();
}

enum class Destination {
    Text,
    FontTable,
    ColorTable,
    FieldInstruction,
    // The list table, the table of which list each \ls is, and a list level's marker.
    ListTable,
    ListOverrideTable,
    LevelMarker,
    Skip,
};

struct State {
    Destination destination = Destination::Text;
    QTextCharFormat character;
    QTextBlockFormat block;
    int unicodeFallback = 1;
    int fieldDepth = 0;
    int lineSpacing = 0;
    // The paragraph's list (its \ls), 0 for none.
    int list = 0;
};

// What is passed over whole: everything in these groups is no text of the document's.
const QSet<QByteArray> skippedDestinations = {
    "stylesheet", "info", "pict", "header", "headerl", "headerr", "headerf", "footer", "footerl",
    "footerr", "footerf", "footnote", "rsidtbl", "xmlnstbl",
    "themedata", "colorschememapping", "latentstyles", "datastore", "object", "nonshppict",
    "shppict", "generator", "expandedcolortbl", "annotation", "atnid", "atnauthor", "bkmkstart",
    "bkmkend", "revtbl", "filetbl", "pgdsctbl", "userprops", "docvar", "fldtype", "txe", "xe",
    "tc", "objdata", "listtext", "pntext", "pntxta", "pntxtb", "shpinst", "mmathPr",
};

const QHash<QByteArray, char16_t> characterWords = {
    {"emdash", 0x2014}, {"endash", 0x2013}, {"bullet", 0x2022}, {"lquote", 0x2018},
    {"rquote", 0x2019}, {"ldblquote", 0x201C}, {"rdblquote", 0x201D}, {"emspace", 0x2003},
    {"enspace", 0x2002}, {"qmspace", 0x2005}, {"line", 0x2028}, {"tab", u'\t'}, {"cell", u'\t'},
};

class Reader
{
public:
    Reader(const QByteArray &data, QTextDocument *document, const QColor &linkColor)
        : m_data(data)
        , m_document(document)
        , m_cursor(document)
        , m_linkColor(linkColor)
    {
    }

    bool run()
    {
        if (!m_data.trimmed().startsWith("{\\rtf")) {
            return false;
        }
        m_document->clear();
        m_cursor = QTextCursor(m_document);
        m_cursor.beginEditBlock();
        while (m_pos < m_data.size()) {
            const char c = m_data.at(m_pos++);
            switch (c) {
            case '{':
                flush();
                m_stack.push(m_state);
                m_ignorable = false;
                m_skip = 0;
                break;
            case '}':
                flush();
                endGroup();
                m_skip = 0;
                break;
            case '\\':
                control();
                break;
            case '\r':
            case '\n':
                break;
            default:
                character(fromCp1252(uchar(c)));
                break;
            }
        }
        flush();
        m_cursor.setBlockFormat(m_lastBlock);
        applyList(m_lastList);
        m_cursor.endEditBlock();
        return true;
    }

private:
    void endGroup()
    {
        if (m_stack.isEmpty()) {
            return;
        }
        const State inner = m_state;
        m_state = m_stack.pop();
        if (inner.destination == Destination::FontTable && !m_fontName.trimmed().isEmpty()) {
            commitFont();
        }
        if (inner.fieldDepth > m_state.fieldDepth && !m_fieldInstructions.isEmpty()) {
            m_fieldInstructions.removeLast();
        }
    }

    void control()
    {
        if (m_pos >= m_data.size()) {
            return;
        }
        const char c = m_data.at(m_pos);
        if (!std::isalpha(uchar(c))) {
            ++m_pos;
            switch (c) {
            case '\\':
            case '{':
            case '}':
                character(QLatin1Char(c));
                break;
            case '~':
                character(QChar(0x00A0));
                break;
            case '_':
                character(QChar(0x2011));
                break;
            case '*':
                m_ignorable = true;
                break;
            case '\'': {
                const QByteArray hex = m_data.mid(m_pos, 2);
                m_pos += 2;
                bool ok = false;
                const int byte = hex.toInt(&ok, 16);
                if (m_skip > 0) {
                    --m_skip;
                } else if (ok) {
                    character(fromCp1252(uchar(byte)));
                }
                break;
            }
            case '\n':
            case '\r':
                word("par", 0, false);
                break;
            default:
                // \- (an optional hyphen), \| and \: (formulas): nothing to show.
                break;
            }
            return;
        }
        const int start = m_pos;
        while (m_pos < m_data.size() && std::isalpha(uchar(m_data.at(m_pos)))) {
            ++m_pos;
        }
        const QByteArray name = m_data.mid(start, m_pos - start);
        int parameter = 0;
        bool hasParameter = false;
        const int numberStart = m_pos;
        if (m_pos < m_data.size() && m_data.at(m_pos) == '-') {
            ++m_pos;
        }
        while (m_pos < m_data.size() && std::isdigit(uchar(m_data.at(m_pos)))) {
            ++m_pos;
        }
        if (m_pos > numberStart && !(m_pos == numberStart + 1 && m_data.at(numberStart) == '-')) {
            parameter = m_data.mid(numberStart, m_pos - numberStart).toInt();
            hasParameter = true;
        } else {
            m_pos = numberStart;
        }
        // One space ends a control word and is part of it.
        if (m_pos < m_data.size() && m_data.at(m_pos) == ' ') {
            ++m_pos;
        }
        word(name, parameter, hasParameter);
    }

    void character(QChar ch)
    {
        if (m_skip > 0) {
            --m_skip;
            return;
        }
        switch (m_state.destination) {
        case Destination::Skip:
            return;
        case Destination::FontTable:
            if (ch == QLatin1Char(';')) {
                commitFont();
            } else {
                m_fontName += ch;
            }
            return;
        case Destination::ColorTable:
            if (ch == QLatin1Char(';')) {
                m_colors.append(m_colorSeen ? QColor(m_red, m_green, m_blue) : QColor());
                m_red = m_green = m_blue = 0;
                m_colorSeen = false;
            }
            return;
        case Destination::FieldInstruction:
            if (!m_fieldInstructions.isEmpty()) {
                m_fieldInstructions.last() += ch;
            }
            return;
        case Destination::ListTable:
        case Destination::ListOverrideTable:
            return;
        case Destination::LevelMarker:
            if (!m_listDefs.isEmpty()) {
                m_listDefs.last().marker += ch;
            }
            return;
        case Destination::Text:
            m_text += ch;
            return;
        }
    }

    void commitFont()
    {
        if (m_fontNumber >= 0) {
            m_fonts.insert(m_fontNumber, fontFromName(m_fontName));
        }
        m_fontName.clear();
        m_fontNumber = -1;
    }

    // The format text is set in: what the RTF said, with the default font and size where
    // it said none, and a link's colour and underline.
    QTextCharFormat effective(const QTextCharFormat &format) const
    {
        QTextCharFormat made = format;
        if (!made.hasProperty(QTextFormat::FontFamilies)) {
            const Font font = m_fonts.value(m_defaultFont, Font{QStringLiteral("Helvetica")});
            made.setFontFamilies(QStringList{font.family});
        }
        if (!made.hasProperty(QTextFormat::FontPixelSize) && !made.hasProperty(QTextFormat::FontPointSize)) {
            made.setProperty(QTextFormat::FontPixelSize, 12);
        }
        if (made.isAnchor()) {
            made.setForeground(m_linkColor);
            made.setFontUnderline(true);
        }
        return made;
    }

    void flush()
    {
        if (m_text.isEmpty()) {
            return;
        }
        m_cursor.insertText(m_text, effective(m_state.character));
        m_text.clear();
        m_lastBlock = m_state.block;
        m_lastList = m_state.list;
    }

    // The list a list table's entry makes: its marker ("\{decimal\}." is 1. 2. 3.), or the
    // number format it gives (\levelnfc) where it has none.
    QTextListFormat listFormat(int listId) const
    {
        ListDef def;
        for (const ListDef &each : m_listDefs) {
            if (each.id == listId) {
                def = each;
            }
        }
        QTextListFormat format;
        format.setIndent(1);
        static const QRegularExpression named(QStringLiteral("\\{([a-z-]+)\\}"));
        const QRegularExpressionMatch match = named.match(def.marker);
        if (match.hasMatch()) {
            format.setStyle(Rtf::markerStyle(match.captured(1)));
            format.setNumberPrefix(def.marker.left(match.capturedStart()));
            format.setNumberSuffix(def.marker.mid(match.capturedEnd()));
        } else {
            static const QHash<int, QTextListFormat::Style> numbering = {
                {0, QTextListFormat::ListDecimal}, {1, QTextListFormat::ListUpperRoman}, {2, QTextListFormat::ListLowerRoman},
                {3, QTextListFormat::ListUpperAlpha}, {4, QTextListFormat::ListLowerAlpha}};
            format.setStyle(numbering.value(def.nfc, QTextListFormat::ListDisc));
            format.setNumberSuffix(QStringLiteral("."));
        }
        if (def.start > 1) {
            format.setStart(def.start);
        }
        return format;
    }

    // Puts the paragraph the cursor is in into its list (\ls), the list made at its first
    // paragraph. The list's own indent takes the place of the paragraph's, written as well
    // for readers that know no lists.
    void applyList(int ls)
    {
        if (ls <= 0) {
            return;
        }
        QTextList *&list = m_madeLists[ls];
        if (!list) {
            list = m_cursor.createList(listFormat(m_overrides.value(ls, ls)));
        } else {
            list->add(m_cursor.block());
        }
        QTextBlockFormat format = m_cursor.blockFormat();
        format.setLeftMargin(0);
        format.setTextIndent(0);
        // The two for the marker and the text go; the paragraph's own stay.
        QList<QTextOption::Tab> tabs = format.tabPositions();
        tabs.removeIf([](const QTextOption::Tab &tab) { return tab.position <= 36; });
        format.setTabPositions(tabs);
        m_cursor.setBlockFormat(format);
    }

    void paragraph()
    {
        flush();
        QTextCharFormat plain = effective(m_state.character);
        plain.setAnchor(false);
        plain.clearProperty(QTextFormat::AnchorHref);
        if (m_cursor.block().length() <= 1) {
            // An empty paragraph is as tall as the font it was set in.
            m_cursor.setBlockCharFormat(plain);
        }
        m_cursor.setBlockFormat(m_state.block);
        applyList(m_state.list);
        m_cursor.insertBlock(m_state.block, plain);
        m_lastBlock = m_state.block;
        m_lastList = 0;
    }

    void word(const QByteArray &name, int parameter, bool hasParameter)
    {
        const bool ignorable = m_ignorable;
        m_ignorable = false;
        State &s = m_state;

        if (name == "fonttbl") {
            s.destination = Destination::FontTable;
            return;
        }
        if (name == "colortbl") {
            s.destination = Destination::ColorTable;
            return;
        }
        if (name == "field") {
            ++s.fieldDepth;
            m_fieldInstructions.append(QString());
            return;
        }
        if (name == "fldinst") {
            s.destination = Destination::FieldInstruction;
            return;
        }
        if (name == "fldrslt") {
            s.destination = Destination::Text;
            const QString target = m_fieldInstructions.isEmpty() ? QString() : hyperlinkTarget(m_fieldInstructions.last());
            if (!target.isEmpty()) {
                s.character.setAnchor(true);
                s.character.setAnchorHref(target);
            }
            return;
        }
        // The lists: their table, and which list each \ls is.
        if (name == "listtable") {
            s.destination = Destination::ListTable;
            return;
        }
        if (name == "listoverridetable") {
            s.destination = Destination::ListOverrideTable;
            return;
        }
        if (name == "levelmarker" && s.destination == Destination::ListTable) {
            // The first level's only: a nested list's levels are not kept.
            s.destination = !m_listDefs.isEmpty() && m_listDefs.last().levels == 1 ? Destination::LevelMarker : Destination::Skip;
            return;
        }
        if (ignorable || skippedDestinations.contains(name)) {
            s.destination = Destination::Skip;
            return;
        }
        switch (s.destination) {
        case Destination::Skip:
        case Destination::FieldInstruction:
            return;
        case Destination::FontTable:
            if (name == "f") {
                m_fontNumber = parameter;
            }
            return;
        case Destination::ColorTable:
            if (name == "red") {
                m_red = parameter;
                m_colorSeen = true;
            } else if (name == "green") {
                m_green = parameter;
                m_colorSeen = true;
            } else if (name == "blue") {
                m_blue = parameter;
                m_colorSeen = true;
            }
            return;
        case Destination::ListTable:
            if (name == "list") {
                m_listDefs.append(ListDef());
            } else if (!m_listDefs.isEmpty()) {
                ListDef &def = m_listDefs.last();
                if (name == "listlevel") {
                    ++def.levels;
                } else if (name == "levelnfc" && def.levels == 1) {
                    def.nfc = parameter;
                } else if (name == "levelstartat" && def.levels == 1) {
                    def.start = parameter;
                } else if (name == "listid") {
                    def.id = parameter;
                }
            }
            return;
        case Destination::ListOverrideTable:
            if (name == "listid") {
                m_overrideListId = parameter;
            } else if (name == "ls") {
                m_overrides.insert(parameter, m_overrideListId);
            }
            return;
        case Destination::LevelMarker:
            return;
        case Destination::Text:
            break;
        }

        if (characterWords.contains(name)) {
            character(QChar(characterWords.value(name)));
            return;
        }
        if (name == "u") {
            const int code = parameter < 0 ? parameter + 65536 : parameter;
            character(QChar(char16_t(code)));
            m_skip = s.unicodeFallback;
            return;
        }

        // Everything else changes how what follows looks.
        flush();
        const bool on = !hasParameter || parameter != 0;
        QTextCharFormat &c = s.character;
        QTextBlockFormat &b = s.block;
        if (name == "par" || name == "sect" || name == "page" || name == "row") {
            paragraph();
        } else if (name == "uc") {
            s.unicodeFallback = parameter;
        } else if (name == "deff") {
            m_defaultFont = parameter;
        } else if (name == "plain") {
            const bool anchor = c.isAnchor();
            const QString href = c.anchorHref();
            c = QTextCharFormat();
            if (anchor) {
                c.setAnchor(true);
                c.setAnchorHref(href);
            }
        } else if (name == "f") {
            const Font font = m_fonts.value(parameter, Font{QStringLiteral("Helvetica")});
            c.setFontFamilies(QStringList{font.family});
            if (font.styled) {
                c.setFontWeight(font.bold ? QFont::Bold : QFont::Normal);
                c.setFontItalic(font.italic);
            }
        } else if (name == "fs") {
            c.setProperty(QTextFormat::FontPixelSize, hasParameter ? qMax(1, qRound(parameter / 2.0)) : 12);
            c.clearProperty(QTextFormat::FontPointSize);
        } else if (name == "b") {
            c.setFontWeight(on ? QFont::Bold : QFont::Normal);
        } else if (name == "i") {
            c.setFontItalic(on);
        } else if (name == "ul" || name == "uld" || name == "uldb" || name == "ulw" || name == "uldash" || name == "ulth"
                   || name == "ulwave") {
            c.setFontUnderline(on);
        } else if (name == "ulnone") {
            c.setFontUnderline(false);
        } else if (name == "strike" || name == "striked") {
            c.setFontStrikeOut(on);
        } else if (name == "super") {
            c.setVerticalAlignment(on ? QTextCharFormat::AlignSuperScript : QTextCharFormat::AlignNormal);
        } else if (name == "sub") {
            c.setVerticalAlignment(on ? QTextCharFormat::AlignSubScript : QTextCharFormat::AlignNormal);
        } else if (name == "nosupersub") {
            c.setVerticalAlignment(QTextCharFormat::AlignNormal);
        } else if (name == "cf") {
            const QColor color = m_colors.value(parameter);
            // Black is the text's own colour (\cssrgb\c0\c0\c0): left unset, so it is white
            // in the dark appearance.
            if (parameter > 0 && color.isValid() && color.rgb() != qRgb(0, 0, 0)) {
                c.setForeground(color);
            } else {
                c.clearForeground();
            }
        } else if (name == "cb" || name == "highlight" || name == "chcbpat") {
            const QColor color = m_colors.value(parameter);
            if (parameter > 0 && color.isValid()) {
                c.setBackground(color);
            } else {
                c.clearBackground();
            }
        } else if (name == "pard") {
            b = QTextBlockFormat();
            s.lineSpacing = 0;
            s.list = 0;
        } else if (name == "ls") {
            s.list = parameter;
        } else if (name == "ql") {
            b.setAlignment(Qt::AlignLeft);
        } else if (name == "qc") {
            b.setAlignment(Qt::AlignHCenter);
        } else if (name == "qr") {
            b.setAlignment(Qt::AlignRight);
        } else if (name == "qj") {
            b.setAlignment(Qt::AlignJustify);
        } else if (name == "li") {
            b.setLeftMargin(parameter / 20.0);
        } else if (name == "ri") {
            b.setRightMargin(parameter / 20.0);
        } else if (name == "fi") {
            b.setTextIndent(parameter / 20.0);
        } else if (name == "sb") {
            b.setTopMargin(parameter / 20.0);
        } else if (name == "sa") {
            b.setBottomMargin(parameter / 20.0);
        } else if (name == "sl") {
            s.lineSpacing = parameter;
            if (parameter == 0) {
                b.setLineHeight(0, QTextBlockFormat::SingleHeight);
            } else if (parameter > 0) {
                b.setLineHeight(parameter / 20.0, QTextBlockFormat::MinimumHeight);
            } else {
                b.setLineHeight(-parameter / 20.0, QTextBlockFormat::FixedHeight);
            }
        } else if (name == "slmult") {
            if (parameter == 1 && s.lineSpacing > 0) {
                b.setLineHeight(s.lineSpacing * 100.0 / 240.0, QTextBlockFormat::ProportionalHeight);
            }
        } else if (name == "tx") {
            QList<QTextOption::Tab> tabs = b.tabPositions();
            tabs.append(QTextOption::Tab(parameter / 20.0, QTextOption::LeftTab));
            b.setTabPositions(tabs);
        }
        // Anything else (page size, view, kerning, language) does not change the text.
    }

    const QByteArray &m_data;
    int m_pos = 0;
    QTextDocument *m_document;
    QTextCursor m_cursor;
    QColor m_linkColor;
    State m_state;
    QStack<State> m_stack;
    bool m_ignorable = false;
    int m_skip = 0;
    QString m_text;
    QTextBlockFormat m_lastBlock;
    QHash<int, Font> m_fonts;
    int m_defaultFont = 0;
    int m_fontNumber = -1;
    QString m_fontName;
    QList<QColor> m_colors;
    int m_red = 0;
    int m_green = 0;
    int m_blue = 0;
    bool m_colorSeen = false;
    QStringList m_fieldInstructions;
    // The list table's lists, \ls to list, and the lists made of them.
    struct ListDef {
        int id = 0;
        int nfc = 23;
        int levels = 0;
        int start = 1;
        QString marker;
    };
    QList<ListDef> m_listDefs;
    QHash<int, int> m_overrides;
    int m_overrideListId = 0;
    QHash<int, QTextList *> m_madeLists;
    int m_lastList = 0;
};

// ---- writing ------------------------------------------------------------------------

QByteArray escaped(const QString &text)
{
    QByteArray out;
    out.reserve(text.size());
    for (const QChar ch : text) {
        const char16_t u = ch.unicode();
        if (u == u'\\' || u == u'{' || u == u'}') {
            out += '\\';
            out += char(u);
        } else if (u == u'\t') {
            out += "\\tab ";
        } else if (u == 0x2028 || u == u'\n') {
            out += "\\line ";
        } else if (u == 0x00A0) {
            out += "\\~";
        } else if (u == 0xFFFC) {
            // An embedded object: not written.
        } else if (u >= 0x20 && u < 0x80) {
            out += char(u);
        } else if (u < 0x20) {
            // Other control characters are not text.
        } else {
            out += "\\u" + QByteArray::number(u > 32767 ? int(u) - 65536 : int(u)) + " ?";
        }
    }
    return out;
}

QString familyOf(const QTextCharFormat &format, const QTextDocument *document)
{
    const QStringList families = format.fontFamilies().toStringList();
    if (!families.isEmpty() && !families.first().isEmpty()) {
        return families.first();
    }
    return document->defaultFont().family();
}

int sizeOf(const QTextCharFormat &format, const QTextDocument *document)
{
    if (format.hasProperty(QTextFormat::FontPixelSize)) {
        return format.intProperty(QTextFormat::FontPixelSize);
    }
    if (format.hasProperty(QTextFormat::FontPointSize)) {
        return qRound(format.doubleProperty(QTextFormat::FontPointSize));
    }
    const QFont font = document->defaultFont();
    return font.pixelSize() > 0 ? font.pixelSize() : qRound(font.pointSizeF());
}

QByteArray twips(qreal pixels)
{
    return QByteArray::number(qRound(pixels * 20));
}
}

namespace Rtf
{
namespace
{
struct Marker {
    const char *name;
    QTextListFormat::Style style;
    // RTF's number format for it (\levelnfc): 23 a bullet.
    int nfc;
    // A bullet's character.
    char16_t bullet;
};
const Marker markers[] = {
    {"disc", QTextListFormat::ListDisc, 23, 0x2022},
    {"circle", QTextListFormat::ListCircle, 23, 0x25E6},
    {"square", QTextListFormat::ListSquare, 23, 0x25AA},
    {"decimal", QTextListFormat::ListDecimal, 0, 0},
    {"upper-roman", QTextListFormat::ListUpperRoman, 1, 0},
    {"lower-roman", QTextListFormat::ListLowerRoman, 2, 0},
    {"upper-alpha", QTextListFormat::ListUpperAlpha, 3, 0},
    {"lower-alpha", QTextListFormat::ListLowerAlpha, 4, 0},
};
const Marker &markerOf(QTextListFormat::Style style)
{
    for (const Marker &marker : markers) {
        if (marker.style == style) {
            return marker;
        }
    }
    return markers[0];
}
}

QString markerName(QTextListFormat::Style style)
{
    return QString::fromLatin1(markerOf(style).name);
}

QTextListFormat::Style markerStyle(const QString &name)
{
    for (const Marker &marker : markers) {
        if (name == QLatin1String(marker.name)) {
            return marker.style;
        }
    }
    // Other names for the same.
    if (name == QLatin1String("lower-latin")) {
        return QTextListFormat::ListLowerAlpha;
    }
    if (name == QLatin1String("upper-latin")) {
        return QTextListFormat::ListUpperAlpha;
    }
    return QTextListFormat::ListDisc;
}

bool isNumbered(QTextListFormat::Style style)
{
    return markerOf(style).nfc != 23;
}

bool read(const QByteArray &data, QTextDocument *document, const QColor &linkColor)
{
    Reader reader(data, document, linkColor);
    return reader.run();
}

QByteArray write(const QTextDocument *document, const QColor &linkColor)
{
    // The tables first: every family and colour the text uses.
    QStringList fonts;
    QList<QColor> colors;
    auto colorIndex = [&colors](const QColor &color) {
        const QColor opaque = color.toRgb();
        for (int i = 0; i < colors.size(); ++i) {
            if (colors.at(i).rgb() == opaque.rgb()) {
                return i + 1;
            }
        }
        colors.append(opaque);
        return int(colors.size());
    };
    auto fontIndex = [&fonts](const QString &family) {
        int at = fonts.indexOf(family);
        if (at < 0) {
            fonts.append(family);
            at = fonts.size() - 1;
        }
        return at;
    };
    auto isLink = [](const QTextCharFormat &format) {
        return format.isAnchor() && !format.anchorHref().isEmpty();
    };
    auto plainLinkColor = [&linkColor, &isLink](const QTextCharFormat &format) {
        return isLink(format) && format.foreground().style() != Qt::NoBrush
               && format.foreground().color().rgb() == linkColor.rgb();
    };

    QByteArray body;
    QList<QTextList *> lists;
    for (QTextBlock block = document->begin(); block.isValid(); block = block.next()) {
        const QTextBlockFormat b = block.blockFormat();
        QTextList *list = block.textList();
        body += "\\pard";
        if (list) {
            // A list's paragraph: the marker at 11, the text at 36, for
            // readers that know no lists; then its own tab stops past those.
            body += "\\tx220\\tx720";
            for (const QTextOption::Tab &tab : b.tabPositions()) {
                if (tab.position > 36) {
                    body += "\\tx" + twips(tab.position);
                }
            }
            body += "\\li720\\fi-720";
        } else {
            for (const QTextOption::Tab &tab : b.tabPositions()) {
                body += "\\tx" + twips(tab.position);
            }
            if (b.leftMargin() != 0) {
                body += "\\li" + twips(b.leftMargin());
            }
            if (b.textIndent() != 0) {
                body += "\\fi" + twips(b.textIndent());
            }
        }
        if (b.rightMargin() != 0) {
            body += "\\ri" + twips(b.rightMargin());
        }
        if (b.topMargin() != 0) {
            body += "\\sb" + twips(b.topMargin());
        }
        if (b.bottomMargin() != 0) {
            body += "\\sa" + twips(b.bottomMargin());
        }
        switch (b.lineHeightType()) {
        case QTextBlockFormat::ProportionalHeight:
            if (qRound(b.lineHeight()) != 100) {
                body += "\\sl" + QByteArray::number(qRound(b.lineHeight() * 2.4)) + "\\slmult1";
            }
            break;
        case QTextBlockFormat::FixedHeight:
            body += "\\sl-" + twips(b.lineHeight()) + "\\slmult0";
            break;
        case QTextBlockFormat::MinimumHeight:
            body += "\\sl" + twips(b.lineHeight()) + "\\slmult0";
            break;
        default:
            break;
        }
        const Qt::Alignment alignment = b.alignment() & Qt::AlignHorizontal_Mask;
        body += alignment & Qt::AlignJustify ? "\\qj"
                : alignment & Qt::AlignHCenter ? "\\qc"
                : alignment & Qt::AlignRight ? "\\qr"
                : "\\ql";
        body += "\\partightenfactor0\n";
        if (list) {
            if (!lists.contains(list)) {
                lists.append(list);
            }
            const Marker &marker = markerOf(list->format().style());
            const QString shown = marker.nfc == 23 ? QString(QChar(marker.bullet)) : list->itemText(block);
            body += "\\ls" + QByteArray::number(lists.indexOf(list) + 1) + "\\ilvl0 {\\listtext\\tab " + escaped(shown) + "\\tab}";
        }

        bool any = false;
        for (auto it = block.begin(); !it.atEnd(); ++it) {
            const QTextFragment fragment = it.fragment();
            if (!fragment.isValid()) {
                continue;
            }
            any = true;
            const QTextCharFormat f = fragment.charFormat();
            const bool link = isLink(f);
            if (link) {
                QString href = f.anchorHref();
                href.replace(QLatin1Char('"'), QStringLiteral("%22"));
                body += "{\\field{\\*\\fldinst{HYPERLINK \"" + escaped(href) + "\"}}{\\fldrslt ";
            } else {
                body += '{';
            }
            body += "\\f" + QByteArray::number(fontIndex(familyOf(f, document)));
            body += "\\fs" + QByteArray::number(sizeOf(f, document) * 2);
            if (f.fontWeight() >= QFont::DemiBold) {
                body += "\\b";
            }
            if (f.fontItalic()) {
                body += "\\i";
            }
            if (f.fontUnderline() && !plainLinkColor(f)) {
                body += "\\ul";
            }
            if (f.fontStrikeOut()) {
                body += "\\strike";
            }
            if (f.verticalAlignment() == QTextCharFormat::AlignSuperScript) {
                body += "\\super";
            } else if (f.verticalAlignment() == QTextCharFormat::AlignSubScript) {
                body += "\\sub";
            }
            if (f.foreground().style() != Qt::NoBrush && !plainLinkColor(f)) {
                body += "\\cf" + QByteArray::number(colorIndex(f.foreground().color()));
            } else {
                body += "\\cf0";
            }
            if (f.background().style() != Qt::NoBrush && f.background().color().alpha() > 0) {
                body += "\\cb" + QByteArray::number(colorIndex(f.background().color()));
            }
            body += ' ';
            body += escaped(fragment.text());
            body += link ? "}}" : "}";
        }
        if (!any) {
            // An empty paragraph keeps the size it was set in, which makes its height.
            const QTextCharFormat f = block.charFormat();
            body += "\\f" + QByteArray::number(fontIndex(familyOf(f, document)));
            body += "\\fs" + QByteArray::number(sizeOf(f, document) * 2) + ' ';
        }
        if (block.next().isValid()) {
            body += "\\par\n";
        }
    }

    QByteArray out = "{\\rtf1\\ansi\\ansicpg1252\\deff0\\uc1\n{\\fonttbl";
    if (fonts.isEmpty()) {
        fonts.append(document->defaultFont().family());
    }
    for (int i = 0; i < fonts.size(); ++i) {
        out += "\\f" + QByteArray::number(i) + "\\fnil\\fcharset0 " + escaped(fonts.at(i)) + ';';
    }
    out += "}\n{\\colortbl;";
    for (const QColor &color : std::as_const(colors)) {
        out += "\\red" + QByteArray::number(color.red()) + "\\green" + QByteArray::number(color.green()) + "\\blue"
               + QByteArray::number(color.blue()) + ';';
    }
    out += "}\n";
    // The lists: each with one level, its marker named ("\{disc\}",
    // "\{decimal\}."), and an \ls for each.
    if (!lists.isEmpty()) {
        out += "{\\*\\listtable";
        for (int i = 0; i < lists.size(); ++i) {
            const QTextListFormat format = lists.at(i)->format();
            const Marker &marker = markerOf(format.style());
            const QByteArray id = QByteArray::number(i + 1);
            const QByteArray nfc = QByteArray::number(marker.nfc);
            const bool numbered = marker.nfc != 23;
            const QString suffix = numbered ? format.numberSuffix() : QString();
            const QString prefix = numbered ? format.numberPrefix() : QString();
            out += "{\\list\\listtemplateid" + id + "\\listhybrid{\\listlevel\\levelnfc" + nfc + "\\levelnfcn" + nfc
                   + "\\leveljc0\\leveljcn0\\levelfollow0\\levelstartat" + QByteArray::number(qMax(1, format.start()))
                   + "\\levelspace360\\levelindent0{\\*\\levelmarker " + escaped(prefix) + "\\{" + marker.name + "\\}" + escaped(suffix) + "}";
            if (numbered) {
                // The level's text: its length, the number, what follows it.
                out += "{\\leveltext\\leveltemplateid" + id + "01\\'" + QByteArray::number(1 + suffix.size(), 16).rightJustified(2, '0')
                       + "\\'00" + escaped(suffix) + ";}{\\levelnumbers\\'01;}";
            } else {
                out += "{\\leveltext\\leveltemplateid" + id + "01\\'01\\uc0\\u" + QByteArray::number(int(marker.bullet)) + " ;}{\\levelnumbers;}";
            }
            out += "\\fi-360\\li720\\lin720 }{\\listname ;}\\listid" + id + "}";
        }
        out += "}\n{\\*\\listoverridetable";
        for (int i = 0; i < lists.size(); ++i) {
            const QByteArray id = QByteArray::number(i + 1);
            out += "{\\listoverride\\listid" + id + "\\listoverridecount0\\ls" + id + "}";
        }
        out += "}\n";
    }
    out += "\\viewkind0\n";
    out += body;
    out += "}\n";
    return out;
}
}
