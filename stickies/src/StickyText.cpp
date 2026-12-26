#include "StickyText.h"

#include <QTextBlock>
#include <QTextBlockFormat>
#include <QTextCursor>
#include <QTextDocument>

namespace
{
// The sizes Bigger and Smaller step through.
const int sizes[] = {9, 10, 11, 12, 13, 14, 18, 24, 36, 48, 64, 72};
}

StickyText::StickyText(QObject *parent)
    : QObject(parent)
{
}

QTextCursor StickyText::cursor() const
{
    QTextDocument *doc = m_document ? m_document->textDocument() : nullptr;
    if (!doc) {
        return {};
    }
    QTextCursor c(doc);
    const int last = doc->characterCount() - 1;
    if (m_start != m_end) {
        c.setPosition(qBound(0, m_start, last));
        c.setPosition(qBound(0, m_end, last), QTextCursor::KeepAnchor);
    } else {
        c.setPosition(qBound(0, m_cursor, last));
    }
    return c;
}

bool StickyText::bold() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontWeight() >= QFont::Bold;
}

bool StickyText::italic() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontItalic();
}

bool StickyText::underline() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontUnderline();
}

bool StickyText::strikeout() const
{
    const QTextCursor c = cursor();
    return !c.isNull() && c.charFormat().fontStrikeOut();
}

void StickyText::load(const QString &html, int pixelSize)
{
    QTextDocument *doc = m_document ? m_document->textDocument() : nullptr;
    if (!doc) {
        return;
    }
    QFont font(QStringLiteral("Helvetica"));
    font.setPixelSize(pixelSize);
    doc->setDefaultFont(font);
    doc->setDocumentMargin(0);
    if (html.isEmpty()) {
        doc->clear();
    } else {
        doc->setHtml(html);
    }
    // Lines 14 apart at 12-point and no room between paragraphs, as the reference sets them;
    // the Helvetica here stands 17 apart on its own.
    doc->setUndoRedoEnabled(false);
    QTextCursor all(doc);
    all.select(QTextCursor::Document);
    QTextBlockFormat lines;
    lines.setTopMargin(0);
    lines.setBottomMargin(0);
    lines.setLineHeight(82.5, QTextBlockFormat::ProportionalHeight);
    all.mergeBlockFormat(lines);
    doc->setUndoRedoEnabled(true);
    Q_EMIT formatChanged();
}

QString StickyText::html() const
{
    QTextDocument *doc = m_document ? m_document->textDocument() : nullptr;
    return doc ? doc->toHtml() : QString();
}

QString StickyText::firstLine() const
{
    QTextDocument *doc = m_document ? m_document->textDocument() : nullptr;
    if (!doc) {
        return {};
    }
    for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
        const QString text = block.text().simplified();
        if (!text.isEmpty()) {
            return text;
        }
    }
    return {};
}

void StickyText::apply(const QTextCharFormat &format)
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return;
    }
    if (!c.hasSelection()) {
        c.select(QTextCursor::WordUnderCursor);
    }
    c.mergeCharFormat(format);
    Q_EMIT formatChanged();
}

void StickyText::toggleBold()
{
    QTextCharFormat f;
    f.setFontWeight(bold() ? QFont::Normal : QFont::Bold);
    apply(f);
}

void StickyText::toggleItalic()
{
    QTextCharFormat f;
    f.setFontItalic(!italic());
    apply(f);
}

void StickyText::toggleUnderline()
{
    QTextCharFormat f;
    f.setFontUnderline(!underline());
    apply(f);
}

void StickyText::toggleStrikeout()
{
    QTextCharFormat f;
    f.setFontStrikeOut(!strikeout());
    apply(f);
}

void StickyText::resize(int step)
{
    QTextCursor c = cursor();
    if (c.isNull()) {
        return;
    }
    if (!c.hasSelection()) {
        c.select(QTextCursor::WordUnderCursor);
    }
    const QFont current = c.charFormat().font();
    const int size = current.pixelSize() > 0 ? current.pixelSize() : 12;
    int next = size;
    if (step > 0) {
        for (int s : sizes) {
            if (s > size) {
                next = s;
                break;
            }
        }
    } else {
        for (int i = int(std::size(sizes)) - 1; i >= 0; --i) {
            if (sizes[i] < size) {
                next = sizes[i];
                break;
            }
        }
    }
    QFont sized;
    sized.setPixelSize(next);
    QTextCharFormat f;
    f.setFont(sized, QTextCharFormat::FontPropertiesSpecifiedOnly);
    c.mergeCharFormat(f);
    Q_EMIT formatChanged();
}
