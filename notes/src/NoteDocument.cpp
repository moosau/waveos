#include "NoteDocument.h"

#include <QFileInfo>
#include <QFontDatabase>
#include <QImageReader>
#include <QTextBlock>
#include <QTextDocument>
#include <QTextDocumentFragment>
#include <QTextList>
#include <QTextTable>
#include <QUrl>

namespace
{
// The paragraph styles' sizes, from body text's (14): Title 24 bold, Heading 18 bold,
// Subheading 15 semibold, as Notes sets them; Monostyled in the fixed font, a point smaller.
struct StyleLook {
    qreal scale;
    int weight;
    int heading;
};
const StyleLook looks[] = {
    {24.0 / 14, QFont::Bold, 1},
    {18.0 / 14, QFont::Bold, 2},
    {15.0 / 14, QFont::DemiBold, 3},
    {1.0, QFont::Normal, 0},
    {13.0 / 14, QFont::Normal, 0},
};
}

NoteDocument::NoteDocument(QObject *parent)
    : QObject(parent)
{
    // The checklist's boxes are found again once a change has settled.
    m_checks.setSingleShot(true);
    m_checks.setInterval(0);
    connect(&m_checks, &QTimer::timeout, this, &NoteDocument::checksChanged);
}

QQuickTextDocument *NoteDocument::document() const
{
    return m_document;
}

void NoteDocument::setDocument(QQuickTextDocument *document)
{
    if (document == m_document) {
        return;
    }
    if (textDocument()) {
        disconnect(textDocument(), nullptr, this, nullptr);
    }
    m_document = document;
    if (QTextDocument *doc = textDocument()) {
        connect(doc, &QTextDocument::contentsChanged, this, [this] {
            m_checks.start();
            if (!m_loading) {
                Q_EMIT edited();
            }
            Q_EMIT formatChanged();
        });
    }
    Q_EMIT documentChanged();
}

QTextDocument *NoteDocument::textDocument() const
{
    return m_document ? m_document->textDocument() : nullptr;
}

void NoteDocument::setCursorPosition(int position)
{
    if (position != m_cursor) {
        m_cursor = position;
        Q_EMIT cursorChanged();
        Q_EMIT formatChanged();
    }
}

void NoteDocument::setSelectionStart(int position)
{
    if (position != m_start) {
        m_start = position;
        Q_EMIT cursorChanged();
        Q_EMIT formatChanged();
    }
}

void NoteDocument::setSelectionEnd(int position)
{
    if (position != m_end) {
        m_end = position;
        Q_EMIT cursorChanged();
        Q_EMIT formatChanged();
    }
}

void NoteDocument::setTextColor(const QColor &color)
{
    m_textColor = color;
    Q_EMIT documentChanged();
}

QTextCursor NoteDocument::cursor() const
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return {};
    }
    QTextCursor cursor(doc);
    const int last = doc->characterCount() - 1;
    if (m_start != m_end) {
        cursor.setPosition(qBound(0, m_start, last));
        cursor.setPosition(qBound(0, m_end, last), QTextCursor::KeepAnchor);
    } else {
        cursor.setPosition(qBound(0, m_cursor, last));
    }
    return cursor;
}

QTextCharFormat NoteDocument::styleFormat(int style) const
{
    const StyleLook &look = looks[qBound(0, style, 4)];
    QTextCharFormat format;
    QFont font;
    if (style == Monostyled) {
        font = QFontDatabase::systemFont(QFontDatabase::FixedFont);
        format.setFontFamilies(font.families());
        format.setFontFixedPitch(true);
    } else {
        format.setFontFamilies(QStringList());
        format.setFontFixedPitch(false);
    }
    QFont sized;
    sized.setPixelSize(qRound(m_bodySize * look.scale));
    format.setFont(sized, QTextCharFormat::FontPropertiesSpecifiedOnly);
    format.setFontWeight(look.weight);
    return format;
}

int NoteDocument::paragraphStyle() const
{
    const QTextCursor c = cursor();
    if (c.isNull()) {
        return Body;
    }
    const int level = c.blockFormat().headingLevel();
    if (level >= 1 && level <= 3) {
        return level - 1;
    }
    return c.charFormat().fontFixedPitch() ? Monostyled : Body;
}

bool NoteDocument::bold() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontWeight() >= QFont::Bold && paragraphStyle() == Body;
}

bool NoteDocument::italic() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontItalic();
}

bool NoteDocument::underline() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontUnderline() && !c.charFormat().isAnchor();
}

bool NoteDocument::strikeout() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontStrikeOut();
}

int NoteDocument::listKind() const
{
    const QTextCursor c = cursor();
    if (c.isNull() || !c.currentList()) {
        return NoList;
    }
    if (c.blockFormat().marker() != QTextBlockFormat::MarkerType::NoMarker) {
        return Checklist;
    }
    const auto style = c.currentList()->format().style();
    return style == QTextListFormat::ListDecimal ? Numbered : Bulleted;
}

bool NoteDocument::inTable() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.currentTable();
}

QString NoteDocument::link() const
{
    const QTextCursor c = cursor();
    return c.isNull() ? QString() : c.charFormat().anchorHref();
}

QString NoteDocument::linkAt(int position) const
{
    QTextDocument *doc = textDocument();
    if (!doc || position < 0 || position >= doc->characterCount()) {
        return {};
    }
    QTextCursor c(doc);
    c.setPosition(position);
    if (!c.atBlockEnd()) {
        c.movePosition(QTextCursor::NextCharacter);
    }
    return c.charFormat().anchorHref();
}

QVariantList NoteDocument::checkItems() const
{
    QVariantList items;
    QTextDocument *doc = textDocument();
    if (!doc) {
        return items;
    }
    for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
        const auto marker = block.blockFormat().marker();
        if (marker != QTextBlockFormat::MarkerType::NoMarker && block.textList()) {
            items.append(QVariantMap{{QStringLiteral("position"), block.position()},
                                     {QStringLiteral("checked"), marker == QTextBlockFormat::MarkerType::Checked}});
        }
    }
    return items;
}

QVariantList NoteDocument::tables() const
{
    QVariantList list;
    QTextDocument *doc = textDocument();
    if (!doc) {
        return list;
    }
    QList<QTextTable *> found;
    for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
        QTextCursor c(block);
        QTextTable *table = c.currentTable();
        if (table && !found.contains(table)) {
            found.append(table);
        }
    }
    for (QTextTable *table : std::as_const(found)) {
        QVariantList cells;
        for (int row = 0; row < table->rows(); ++row) {
            for (int column = 0; column < table->columns(); ++column) {
                const QTextTableCell cell = table->cellAt(row, column);
                cells.append(QVariantMap{
                    {QStringLiteral("row"), row},
                    {QStringLiteral("column"), column},
                    {QStringLiteral("first"), cell.firstCursorPosition().position()},
                    {QStringLiteral("last"), cell.lastCursorPosition().position()},
                });
            }
        }
        list.append(QVariantMap{
            {QStringLiteral("rows"), table->rows()},
            {QStringLiteral("columns"), table->columns()},
            {QStringLiteral("padding"), table->format().cellPadding()},
            {QStringLiteral("cells"), cells},
        });
    }
    return list;
}

void NoteDocument::load(const QString &html)
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return;
    }
    m_loading = true;
    QFont base = doc->defaultFont();
    base.setPixelSize(m_bodySize);
    doc->setDefaultFont(base);
    doc->setDocumentMargin(0);
    if (html.isEmpty()) {
        doc->clear();
        // A new note: its first line is its title.
        QTextCursor c(doc);
        QTextBlockFormat block;
        block.setHeadingLevel(1);
        c.setBlockFormat(block);
        c.setBlockCharFormat(styleFormat(Title));
        c.setCharFormat(styleFormat(Title));
    } else {
        doc->setHtml(html);
    }
    doc->setModified(false);
    m_loading = false;
    m_checks.start();
    Q_EMIT formatChanged();
}

QString NoteDocument::html() const
{
    QTextDocument *doc = textDocument();
    return doc ? doc->toHtml() : QString();
}

QString NoteDocument::plainText() const
{
    QTextDocument *doc = textDocument();
    return doc ? doc->toPlainText() : QString();
}

void NoteDocument::setStyle(int style)
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return;
    }
    c.beginEditBlock();
    QTextCursor blocks = c;
    const int end = c.selectionEnd();
    blocks.setPosition(c.selectionStart());
    blocks.movePosition(QTextCursor::StartOfBlock);
    while (true) {
        QTextBlockFormat block = blocks.blockFormat();
        block.setHeadingLevel(looks[style].heading);
        blocks.setBlockFormat(block);
        QTextCursor whole = blocks;
        whole.movePosition(QTextCursor::EndOfBlock, QTextCursor::KeepAnchor);
        const QTextCharFormat format = styleFormat(style);
        whole.mergeCharFormat(format);
        // Bold from Title or a heading does not stay on when the paragraph goes back to Body.
        QTextCharFormat weight;
        weight.setFontWeight(looks[style].weight);
        whole.mergeCharFormat(weight);
        if (style != Monostyled) {
            QTextCharFormat plain;
            plain.setFontFixedPitch(false);
            plain.setFontFamilies(QStringList{QFont().family()});
            whole.mergeCharFormat(plain);
        }
        blocks.setBlockCharFormat(format);
        if (!blocks.movePosition(QTextCursor::NextBlock) || blocks.position() > end) {
            break;
        }
    }
    c.endEditBlock();
    Q_EMIT formatChanged();
}

void NoteDocument::applyCharFormat(const QTextCharFormat &format)
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return;
    }
    if (!c.hasSelection()) {
        // No selection: the word under the cursor; between words, what is typed next (the
        // editor's own cursor keeps that).
        c.select(QTextCursor::WordUnderCursor);
    }
    c.mergeCharFormat(format);
    Q_EMIT formatChanged();
}

void NoteDocument::toggleBold()
{
    QTextCharFormat f;
    f.setFontWeight(bold() ? QFont::Normal : QFont::Bold);
    applyCharFormat(f);
}

void NoteDocument::toggleItalic()
{
    QTextCharFormat f;
    f.setFontItalic(!italic());
    applyCharFormat(f);
}

void NoteDocument::toggleUnderline()
{
    QTextCharFormat f;
    f.setFontUnderline(!underline());
    applyCharFormat(f);
}

void NoteDocument::toggleStrikeout()
{
    QTextCharFormat f;
    f.setFontStrikeOut(!strikeout());
    applyCharFormat(f);
}

void NoteDocument::toggleList(int kind)
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return;
    }
    c.beginEditBlock();
    const bool same = listKind() == kind;
    const int start = c.selectionStart();
    const int end = c.selectionEnd();
    QTextCursor walk(c.document());
    walk.setPosition(start);
    walk.movePosition(QTextCursor::StartOfBlock);
    QTextList *list = nullptr;
    while (true) {
        QTextBlock block = walk.block();
        QTextBlockFormat format = block.blockFormat();
        if (same) {
            // Off: the paragraphs leave the list.
            if (QTextList *old = block.textList()) {
                old->remove(block);
            }
            format.setMarker(QTextBlockFormat::MarkerType::NoMarker);
            format.setIndent(0);
            format.setTopMargin(0);
            format.setBottomMargin(0);
            walk.setBlockFormat(format);
        } else {
            // A list is not a heading.
            if (format.headingLevel() > 0) {
                format.setHeadingLevel(0);
                QTextCursor whole = walk;
                whole.movePosition(QTextCursor::EndOfBlock, QTextCursor::KeepAnchor);
                whole.mergeCharFormat(styleFormat(Body));
                walk.setBlockCharFormat(styleFormat(Body));
            }
            format.setMarker(kind == Checklist ? QTextBlockFormat::MarkerType::Unchecked : QTextBlockFormat::MarkerType::NoMarker);
            // A checklist's items are further apart than a list's, room for their boxes.
            format.setTopMargin(kind == Checklist ? 3 : 0);
            format.setBottomMargin(kind == Checklist ? 3 : 0);
            walk.setBlockFormat(format);
            if (!list) {
                QTextListFormat listFormat;
                listFormat.setStyle(kind == Numbered ? QTextListFormat::ListDecimal : QTextListFormat::ListDisc);
                listFormat.setIndent(1);
                if (QTextList *old = block.textList()) {
                    old->setFormat(listFormat);
                    list = old;
                } else {
                    list = walk.createList(listFormat);
                }
            } else if (block.textList() != list) {
                if (QTextList *old = block.textList()) {
                    old->remove(block);
                }
                list->add(block);
            }
        }
        if (!walk.movePosition(QTextCursor::NextBlock) || walk.position() > end) {
            break;
        }
    }
    c.endEditBlock();
    m_checks.start();
    Q_EMIT formatChanged();
}

void NoteDocument::toggleCheck(int position)
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return;
    }
    QTextBlock block = doc->findBlock(position);
    if (!block.isValid()) {
        return;
    }
    QTextBlockFormat format = block.blockFormat();
    const auto marker = format.marker();
    if (marker == QTextBlockFormat::MarkerType::NoMarker) {
        return;
    }
    format.setMarker(marker == QTextBlockFormat::MarkerType::Checked ? QTextBlockFormat::MarkerType::Unchecked
                                                                      : QTextBlockFormat::MarkerType::Checked);
    QTextCursor c(block);
    c.setBlockFormat(format);
    m_checks.start();
}

void NoteDocument::checkAll(bool checked)
{
    QTextCursor c = cursor();
    if (c.isNull() || !c.currentList()) {
        return;
    }
    QTextList *list = c.currentList();
    c.beginEditBlock();
    for (int i = 0; i < list->count(); ++i) {
        QTextBlock block = list->item(i);
        QTextBlockFormat format = block.blockFormat();
        if (format.marker() != QTextBlockFormat::MarkerType::NoMarker) {
            format.setMarker(checked ? QTextBlockFormat::MarkerType::Checked : QTextBlockFormat::MarkerType::Unchecked);
            QTextCursor(block).setBlockFormat(format);
        }
    }
    c.endEditBlock();
    m_checks.start();
}

void NoteDocument::insertTable(int rows, int columns)
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return;
    }
    QTextTableFormat format;
    format.setBorder(1);
    format.setBorderStyle(QTextFrameFormat::BorderStyle_Solid);
    format.setBorderBrush(QColor(128, 128, 128, 110));
    format.setBorderCollapse(true);
    format.setCellPadding(6);
    format.setCellSpacing(0);
    format.setWidth(QTextLength(QTextLength::PercentageLength, 100));
    c.beginEditBlock();
    if (c.block().length() > 1) {
        c.movePosition(QTextCursor::EndOfBlock);
        c.insertBlock();
    }
    QTextCursor body = c;
    setBodyFormat(body);
    QTextTable *table = c.insertTable(rows, columns, format);
    c.endEditBlock();
    Q_EMIT cursorMoved(table->cellAt(0, 0).firstCursorPosition().position());
}

void NoteDocument::addTableRow()
{
    QTextCursor c = cursor();
    if (QTextTable *table = c.isNull() ? nullptr : c.currentTable()) {
        table->insertRows(table->cellAt(c).row() + 1, 1);
    }
}

void NoteDocument::addTableColumn()
{
    QTextCursor c = cursor();
    if (QTextTable *table = c.isNull() ? nullptr : c.currentTable()) {
        table->insertColumns(table->cellAt(c).column() + 1, 1);
    }
}

void NoteDocument::insertImage(const QString &url, qreal maxWidth)
{
    QTextCursor c = cursor();
    if (c.isNull() || url.isEmpty()) {
        return;
    }
    QImageReader reader(QUrl(url).toLocalFile());
    const QSize size = reader.size();
    QTextImageFormat image;
    image.setName(url);
    if (size.isValid() && size.width() > maxWidth && maxWidth > 0) {
        image.setWidth(maxWidth);
        image.setHeight(size.height() * maxWidth / size.width());
    }
    c.beginEditBlock();
    c.insertImage(image);
    c.endEditBlock();
    Q_EMIT cursorMoved(c.position());
}

void NoteDocument::insertFileLink(const QString &url, const QString &name)
{
    setLink(url, name);
}

void NoteDocument::setLink(const QString &url, const QString &text)
{
    QTextCursor c = cursor();
    if (c.isNull() || url.trimmed().isEmpty()) {
        return;
    }
    QString target = url.trimmed();
    if (!target.contains(QLatin1Char(':'))) {
        target.prepend(QStringLiteral("https://"));
    }
    QTextCharFormat format;
    format.setAnchor(true);
    format.setAnchorHref(target);
    format.setFontUnderline(true);
    format.setForeground(m_linkColor);
    c.beginEditBlock();
    if (!c.hasSelection()) {
        c.insertText(text.isEmpty() ? url.trimmed() : text, format);
        // What is typed after it is not part of the link.
        QTextCharFormat after = c.charFormat();
        after.setAnchor(false);
        after.setAnchorHref(QString());
        after.setFontUnderline(false);
        after.clearForeground();
        c.insertText(QStringLiteral(" "), after);
    } else {
        c.mergeCharFormat(format);
    }
    c.endEditBlock();
    Q_EMIT cursorMoved(c.position());
    Q_EMIT formatChanged();
}

void NoteDocument::removeLink()
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return;
    }
    if (!c.hasSelection()) {
        // The whole link the cursor is in.
        const QString href = c.charFormat().anchorHref();
        if (href.isEmpty()) {
            return;
        }
        QTextBlock block = c.block();
        for (auto it = block.begin(); !it.atEnd(); ++it) {
            const QTextFragment fragment = it.fragment();
            if (fragment.charFormat().anchorHref() == href && fragment.contains(c.position())) {
                c.setPosition(fragment.position());
                c.setPosition(fragment.position() + fragment.length(), QTextCursor::KeepAnchor);
                break;
            }
        }
    }
    QTextCharFormat format;
    format.setAnchor(false);
    format.setAnchorHref(QString());
    format.setFontUnderline(false);
    c.mergeCharFormat(format);
    QTextCharFormat plain = c.charFormat();
    plain.clearForeground();
    c.setCharFormat(plain);
    Q_EMIT formatChanged();
}

void NoteDocument::setBodyFormat(QTextCursor &c)
{
    QTextBlockFormat block = c.blockFormat();
    block.setHeadingLevel(0);
    c.setBlockFormat(block);
    c.setBlockCharFormat(styleFormat(Body));
    c.setCharFormat(styleFormat(Body));
}

bool NoteDocument::handleReturn()
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return false;
    }
    if (c.hasSelection()) {
        c.removeSelectedText();
    }
    QTextBlock block = c.block();
    QTextList *list = block.textList();
    if (list) {
        if (block.text().trimmed().isEmpty()) {
            // An empty item: the list ends here.
            c.beginEditBlock();
            list->remove(block);
            QTextBlockFormat format = c.blockFormat();
            format.setMarker(QTextBlockFormat::MarkerType::NoMarker);
            format.setIndent(0);
            format.setTopMargin(0);
            format.setBottomMargin(0);
            c.setBlockFormat(format);
            c.endEditBlock();
            m_checks.start();
            Q_EMIT cursorMoved(c.position());
            return true;
        }
        if (block.blockFormat().marker() != QTextBlockFormat::MarkerType::NoMarker) {
            // The next item of a checklist is not ticked.
            c.beginEditBlock();
            QTextBlockFormat format = block.blockFormat();
            format.setMarker(QTextBlockFormat::MarkerType::Unchecked);
            c.insertBlock(format, c.charFormat());
            c.endEditBlock();
            m_checks.start();
            Q_EMIT cursorMoved(c.position());
            return true;
        }
        return false;
    }
    if (block.blockFormat().headingLevel() > 0 && c.atBlockEnd()) {
        // After a title or a heading, body text.
        c.beginEditBlock();
        QTextBlockFormat format = block.blockFormat();
        format.setHeadingLevel(0);
        c.insertBlock(format, styleFormat(Body));
        c.setBlockCharFormat(styleFormat(Body));
        c.endEditBlock();
        Q_EMIT cursorMoved(c.position());
        return true;
    }
    return false;
}

bool NoteDocument::indent(int by)
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return false;
    }
    // In a table, Tab goes to the next cell and Shift-Tab to the one before; Tab in the
    // last cell adds a row, as Notes does.
    if (QTextTable *table = c.currentTable()) {
        const QTextTableCell cell = table->cellAt(c);
        int index = cell.row() * table->columns() + cell.column() + (by > 0 ? 1 : -1);
        if (index >= table->rows() * table->columns()) {
            table->appendRows(1);
        }
        index = qMax(0, index);
        const QTextTableCell next = table->cellAt(index / table->columns(), index % table->columns());
        Q_EMIT cursorMoved(next.lastCursorPosition().position());
        return true;
    }
    if (!c.currentList()) {
        return false;
    }
    QTextList *list = c.currentList();
    QTextListFormat format = list->format();
    const int level = qBound(1, format.indent() + by, 6);
    if (level == format.indent()) {
        return true;
    }
    format.setIndent(level);
    if (format.style() != QTextListFormat::ListDecimal) {
        format.setStyle(level % 2 == 0 ? QTextListFormat::ListCircle : QTextListFormat::ListDisc);
    }
    c.beginEditBlock();
    const auto marker = c.blockFormat().marker();
    list->remove(c.block());
    QTextList *made = c.createList(format);
    Q_UNUSED(made)
    QTextBlockFormat block = c.blockFormat();
    block.setMarker(marker);
    c.setBlockFormat(block);
    c.endEditBlock();
    m_checks.start();
    return true;
}
