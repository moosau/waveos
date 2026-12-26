#include "DocumentHandler.h"

#include "Rtf.h"

#include <QAbstractTextDocumentLayout>
#include <QClipboard>
#include <QLocale>
#include <QPageSetupDialog>
#include <QPainter>
#include <QPrintDialog>
#include <QPrinter>
#include <QSettings>
#include <QStandardPaths>
#include <QTextFrame>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QFontInfo>
#include <QGuiApplication>
#include <QMimeDatabase>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStringDecoder>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextDocumentWriter>
#include <QTextFragment>
#include <QTextList>
#include <QTimer>

namespace
{
enum class Kind {
    Rtf,
    Html,
    Markdown,
    Odt,
    Plain,
};

Kind kindOf(const QString &path, const QByteArray &start = QByteArray())
{
    const QString suffix = QFileInfo(path).suffix().toLower();
    if (suffix == QLatin1String("rtf") || start.trimmed().startsWith("{\\rtf")) {
        return Kind::Rtf;
    }
    if (suffix == QLatin1String("html") || suffix == QLatin1String("htm") || suffix == QLatin1String("xhtml")) {
        return Kind::Html;
    }
    if (suffix == QLatin1String("md") || suffix == QLatin1String("markdown")) {
        return Kind::Markdown;
    }
    if (suffix == QLatin1String("odt")) {
        return Kind::Odt;
    }
    return Kind::Plain;
}

// A text file's characters: UTF-8 (or UTF-16 with its byte-order mark), else Latin-1.
QString decodeText(const QByteArray &data)
{
    if (const auto encoding = QStringConverter::encodingForData(data)) {
        QStringDecoder decoder(*encoding);
        return decoder(data);
    }
    QStringDecoder utf8(QStringDecoder::Utf8);
    const QString text = utf8(data);
    if (!utf8.hasError()) {
        return text;
    }
    return QString::fromLatin1(data);
}

QString resolvedFamily(const QString &family)
{
    return QFontInfo(QFont(family)).family();
}
}

DocumentHandler::DocumentHandler(QObject *parent)
    : QObject(parent)
{
    const bool letter = QLocale::system().measurementSystem() == QLocale::ImperialUSSystem
        || QLocale::system().territory() == QLocale::Canada;
    m_pageLayout = QPageLayout(QPageSize(letter ? QPageSize::Letter : QPageSize::A4), QPageLayout::Portrait,
                               QMarginsF(72, 90, 72, 90), QPageLayout::Point);
}

QTextDocument *DocumentHandler::textDocument() const
{
    return m_document ? m_document->textDocument() : nullptr;
}

void DocumentHandler::setDocument(QQuickTextDocument *document)
{
    if (document == m_document) {
        return;
    }
    if (QTextDocument *old = textDocument()) {
        disconnect(old, nullptr, this, nullptr);
    }
    m_document = document;
    if (QTextDocument *doc = textDocument()) {
        // The text runs from the view's edges; the view sets its own padding.
        doc->setDocumentMargin(0);
        connect(doc, &QTextDocument::modificationChanged, this, &DocumentHandler::modifiedChanged);
        connect(doc->documentLayout(), &QAbstractTextDocumentLayout::pageCountChanged, this, &DocumentHandler::pageCountChanged);
        connect(doc, &QTextDocument::contentsChanged, this, &DocumentHandler::formatChanged);
        connect(doc, &QTextDocument::contentsChange, this, [this](int position, int removed, int added) {
            if (m_applying || m_pendingAt < 0) {
                return;
            }
            // Typed where the chosen format waits: that text takes it.
            if (added > removed && position <= m_pendingAt && m_pendingAt <= position + added) {
                if (m_pendingFrom < 0) {
                    m_pendingFrom = m_pendingAt;
                }
                m_pendingTo = m_pendingAt + (added - removed);
                m_pendingAt = m_pendingTo;
                if (!m_pendingQueued) {
                    m_pendingQueued = true;
                    QTimer::singleShot(0, this, &DocumentHandler::applyPending);
                }
            } else {
                m_pendingAt = -1;
            }
        });
    }
    Q_EMIT documentChanged();
    Q_EMIT formatChanged();
    Q_EMIT modifiedChanged();
}

void DocumentHandler::applyPending()
{
    QTextDocument *doc = textDocument();
    if (doc && m_pendingFrom >= 0 && m_pendingTo > m_pendingFrom && m_pendingTo < doc->characterCount()) {
        QTextCursor cursor(doc);
        cursor.setPosition(m_pendingFrom);
        cursor.setPosition(m_pendingTo, QTextCursor::KeepAnchor);
        // Part of the typing, for Undo.
        m_applying = true;
        cursor.joinPreviousEditBlock();
        cursor.mergeCharFormat(m_pending);
        cursor.endEditBlock();
        m_applying = false;
    }
    m_pendingFrom = -1;
    m_pendingTo = -1;
    m_pendingQueued = false;
    Q_EMIT formatChanged();
}

void DocumentHandler::setCursorPosition(int position)
{
    if (position == m_cursorPosition) {
        return;
    }
    m_cursorPosition = position;
    // The cursor went somewhere else: the format chosen for typing is forgotten.
    if (position != m_pendingAt && !m_pendingQueued) {
        m_pendingAt = -1;
    }
    Q_EMIT selectionChanged();
    Q_EMIT formatChanged();
}

void DocumentHandler::setSelectionStart(int position)
{
    if (position == m_selectionStart) {
        return;
    }
    m_selectionStart = position;
    Q_EMIT selectionChanged();
    Q_EMIT formatChanged();
}

void DocumentHandler::setSelectionEnd(int position)
{
    if (position == m_selectionEnd) {
        return;
    }
    m_selectionEnd = position;
    Q_EMIT selectionChanged();
    Q_EMIT formatChanged();
}

void DocumentHandler::setLinkColor(const QColor &color)
{
    if (color == m_linkColor) {
        return;
    }
    const QColor old = m_linkColor;
    m_linkColor = color;
    // Links already in the text take the new colour (the appearance changed).
    if (QTextDocument *doc = textDocument()) {
        const bool wasModified = doc->isModified();
        QTextCursor cursor(doc);
        for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
            for (auto it = block.begin(); !it.atEnd(); ++it) {
                const QTextFragment fragment = it.fragment();
                const QTextCharFormat f = fragment.charFormat();
                if (f.isAnchor() && f.foreground().color().rgb() == old.rgb()) {
                    cursor.setPosition(fragment.position());
                    cursor.setPosition(fragment.position() + fragment.length(), QTextCursor::KeepAnchor);
                    QTextCharFormat colour;
                    colour.setForeground(color);
                    cursor.mergeCharFormat(colour);
                }
            }
        }
        doc->setModified(wasModified);
    }
    Q_EMIT linkColorChanged();
}

// ---- the selection's format ---------------------------------------------------------

QTextCursor DocumentHandler::selectionCursor() const
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return QTextCursor();
    }
    QTextCursor cursor(doc);
    const int last = doc->characterCount() - 1;
    const int start = qBound(0, qMin(m_selectionStart, m_selectionEnd), last);
    const int end = qBound(0, qMax(m_selectionStart, m_selectionEnd), last);
    if (start == end) {
        cursor.setPosition(qBound(0, m_cursorPosition, last));
    } else {
        cursor.setPosition(start);
        cursor.setPosition(end, QTextCursor::KeepAnchor);
    }
    return cursor;
}

QTextCharFormat DocumentHandler::currentFormat() const
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return QTextCharFormat();
    }
    QTextCursor cursor = selectionCursor();
    QTextCharFormat format;
    if (cursor.hasSelection()) {
        // The first character selected.
        QTextCursor first(doc);
        first.setPosition(cursor.selectionStart() + 1);
        format = first.charFormat();
    } else {
        format = cursor.charFormat();
        if (m_pendingAt >= 0) {
            format.merge(m_pending);
        }
    }
    return format;
}

QTextBlockFormat DocumentHandler::currentBlockFormat() const
{
    QTextCursor cursor = selectionCursor();
    if (cursor.isNull()) {
        return QTextBlockFormat();
    }
    QTextCursor first(cursor.document());
    first.setPosition(cursor.selectionStart());
    return first.blockFormat();
}

QString DocumentHandler::fontFamily() const
{
    const QStringList families = currentFormat().fontFamilies().toStringList();
    if (!families.isEmpty() && !families.first().isEmpty()) {
        return families.first();
    }
    QTextDocument *doc = textDocument();
    return doc ? doc->defaultFont().family() : QString();
}

QStringList DocumentHandler::typefaces() const
{
    QStringList styles = QFontDatabase::styles(resolvedFamily(fontFamily()));
    styles.removeDuplicates();
    if (styles.isEmpty()) {
        styles = {QStringLiteral("Regular"), QStringLiteral("Italic"), QStringLiteral("Bold"), QStringLiteral("Bold Italic")};
    }
    return styles;
}

QString DocumentHandler::typeface() const
{
    const QTextCharFormat format = currentFormat();
    QTextDocument *doc = textDocument();
    const int weight = format.hasProperty(QTextFormat::FontWeight) ? format.fontWeight() : (doc ? doc->defaultFont().weight() : QFont::Normal);
    const bool isItalic = format.fontItalic();
    const QString family = resolvedFamily(fontFamily());
    QString best;
    int bestDistance = 10000;
    for (const QString &style : typefaces()) {
        if (QFontDatabase::italic(family, style) != isItalic) {
            continue;
        }
        const int distance = qAbs(QFontDatabase::weight(family, style) - weight);
        if (distance < bestDistance) {
            best = style;
            bestDistance = distance;
        }
    }
    if (!best.isEmpty()) {
        return best;
    }
    const bool isBold = weight >= QFont::DemiBold;
    return isBold ? (isItalic ? QStringLiteral("Bold Italic") : QStringLiteral("Bold"))
                  : (isItalic ? QStringLiteral("Italic") : QStringLiteral("Regular"));
}

int DocumentHandler::fontSize() const
{
    const QTextCharFormat format = currentFormat();
    if (format.hasProperty(QTextFormat::FontPixelSize)) {
        return format.intProperty(QTextFormat::FontPixelSize);
    }
    if (format.hasProperty(QTextFormat::FontPointSize)) {
        return qRound(format.doubleProperty(QTextFormat::FontPointSize));
    }
    QTextDocument *doc = textDocument();
    if (!doc) {
        return 12;
    }
    const QFont font = doc->defaultFont();
    return font.pixelSize() > 0 ? font.pixelSize() : qRound(font.pointSizeF());
}

bool DocumentHandler::bold() const
{
    const QTextCharFormat format = currentFormat();
    return format.hasProperty(QTextFormat::FontWeight) && format.fontWeight() >= QFont::DemiBold;
}

bool DocumentHandler::italic() const
{
    return currentFormat().fontItalic();
}

bool DocumentHandler::underline() const
{
    const QTextCharFormat format = currentFormat();
    // A link's underline is how links are drawn, not the text's own.
    return format.fontUnderline() && !(format.isAnchor() && format.foreground().color().rgb() == m_linkColor.rgb());
}

bool DocumentHandler::strikeOut() const
{
    return currentFormat().fontStrikeOut();
}

QColor DocumentHandler::textColor() const
{
    const QTextCharFormat format = currentFormat();
    return format.foreground().style() != Qt::NoBrush ? format.foreground().color() : QColor();
}

QColor DocumentHandler::backgroundColor() const
{
    const QTextCharFormat format = currentFormat();
    return format.background().style() != Qt::NoBrush ? format.background().color() : QColor(Qt::transparent);
}

int DocumentHandler::alignment() const
{
    const Qt::Alignment a = currentBlockFormat().alignment() & Qt::AlignHorizontal_Mask;
    if (a & Qt::AlignJustify) {
        return 3;
    }
    if (a & Qt::AlignHCenter) {
        return 1;
    }
    if (a & Qt::AlignRight) {
        return 2;
    }
    return 0;
}

qreal DocumentHandler::lineSpacing() const
{
    const QTextBlockFormat format = currentBlockFormat();
    if (format.lineHeightType() == QTextBlockFormat::ProportionalHeight && format.lineHeight() > 0) {
        return format.lineHeight() / 100.0;
    }
    return 1.0;
}

qreal DocumentHandler::leftIndent() const
{
    return currentBlockFormat().leftMargin();
}

qreal DocumentHandler::firstLineIndent() const
{
    const QTextBlockFormat format = currentBlockFormat();
    return format.leftMargin() + format.textIndent();
}

qreal DocumentHandler::rightIndent() const
{
    return currentBlockFormat().rightMargin();
}

QString DocumentHandler::listStyle() const
{
    QTextCursor cursor = selectionCursor();
    if (cursor.isNull()) {
        return {};
    }
    QTextCursor first(cursor.document());
    first.setPosition(cursor.selectionStart());
    const QTextList *list = first.currentList();
    if (!list) {
        return {};
    }
    const QTextListFormat format = list->format();
    return Rtf::markerName(format.style()) + (Rtf::isNumbered(format.style()) ? format.numberSuffix() : QString());
}

QVariantList DocumentHandler::tabStops() const
{
    QVariantList stops;
    for (const QTextOption::Tab &tab : currentBlockFormat().tabPositions()) {
        stops.append(tab.position);
    }
    return stops;
}

// ---- changing it --------------------------------------------------------------------

void DocumentHandler::mergeFormat(const QTextCharFormat &format)
{
    QTextCursor cursor = selectionCursor();
    if (cursor.isNull()) {
        return;
    }
    if (!cursor.hasSelection()) {
        // Nothing selected: what is typed next takes it.
        if (m_pendingAt != m_cursorPosition) {
            m_pending = QTextCharFormat();
        }
        m_pending.merge(format);
        m_pendingAt = m_cursorPosition;
        Q_EMIT formatChanged();
        return;
    }
    cursor.mergeCharFormat(format);
    Q_EMIT formatChanged();
}

void DocumentHandler::mergeBlockFormat(const QTextBlockFormat &format)
{
    QTextCursor cursor = selectionCursor();
    if (cursor.isNull()) {
        return;
    }
    cursor.mergeBlockFormat(format);
    Q_EMIT formatChanged();
}

void DocumentHandler::setFontFamily(const QString &family)
{
    QTextCharFormat format;
    format.setFontFamilies(QStringList{family});
    // The typeface stays if the new family has it; otherwise its nearest.
    mergeFormat(format);
}

void DocumentHandler::setTypeface(const QString &style)
{
    const QString family = resolvedFamily(fontFamily());
    QTextCharFormat format;
    format.setFontWeight(QFontDatabase::weight(family, style));
    format.setFontItalic(QFontDatabase::italic(family, style));
    mergeFormat(format);
}

void DocumentHandler::setFontSize(int size)
{
    if (size <= 0) {
        return;
    }
    QTextCharFormat format;
    format.setProperty(QTextFormat::FontPixelSize, qMin(size, 999));
    mergeFormat(format);
}

void DocumentHandler::changeFontSize(int by)
{
    setFontSize(qMax(1, fontSize() + by));
}

void DocumentHandler::setBold(bool on)
{
    QTextCharFormat format;
    format.setFontWeight(on ? QFont::Bold : QFont::Normal);
    mergeFormat(format);
}

void DocumentHandler::setItalic(bool on)
{
    QTextCharFormat format;
    format.setFontItalic(on);
    mergeFormat(format);
}

void DocumentHandler::setUnderline(bool on)
{
    QTextCharFormat format;
    format.setFontUnderline(on);
    mergeFormat(format);
}

void DocumentHandler::setStrikeOut(bool on)
{
    QTextCharFormat format;
    format.setFontStrikeOut(on);
    mergeFormat(format);
}

void DocumentHandler::setTextColor(const QColor &color)
{
    QTextCharFormat format;
    format.setForeground(color);
    mergeFormat(format);
}

void DocumentHandler::setBackgroundColor(const QColor &color)
{
    QTextCursor cursor = selectionCursor();
    if (!color.isValid() || color.alpha() == 0) {
        // No background: taken off, which merging cannot do.
        if (cursor.hasSelection()) {
            QTextCursor walk(cursor.document());
            const int end = cursor.selectionEnd();
            cursor.beginEditBlock();
            for (int at = cursor.selectionStart(); at < end; ++at) {
                walk.setPosition(at);
                walk.setPosition(at + 1, QTextCursor::KeepAnchor);
                QTextCharFormat format = walk.charFormat();
                if (format.background().style() != Qt::NoBrush) {
                    format.clearBackground();
                    walk.setCharFormat(format);
                }
            }
            cursor.endEditBlock();
            Q_EMIT formatChanged();
        } else {
            m_pending.clearBackground();
            QTextCharFormat none;
            none.setBackground(Qt::transparent);
            mergeFormat(none);
        }
        return;
    }
    QTextCharFormat format;
    format.setBackground(color);
    mergeFormat(format);
}

void DocumentHandler::setAlignment(int alignment)
{
    static const Qt::Alignment alignments[] = {Qt::AlignLeft, Qt::AlignHCenter, Qt::AlignRight, Qt::AlignJustify};
    QTextBlockFormat format;
    format.setAlignment(alignments[qBound(0, alignment, 3)]);
    mergeBlockFormat(format);
}

void DocumentHandler::setLineSpacing(qreal multiple)
{
    QTextBlockFormat format;
    if (qFuzzyCompare(multiple, 1.0)) {
        format.setLineHeight(100, QTextBlockFormat::ProportionalHeight);
    } else {
        format.setLineHeight(multiple * 100, QTextBlockFormat::ProportionalHeight);
    }
    mergeBlockFormat(format);
}

void DocumentHandler::setIndents(qreal left, qreal firstLine, qreal right)
{
    QTextBlockFormat format;
    format.setLeftMargin(qMax<qreal>(0, left));
    format.setTextIndent(qMax<qreal>(0, firstLine) - qMax<qreal>(0, left));
    format.setRightMargin(qMax<qreal>(0, right));
    mergeBlockFormat(format);
}

void DocumentHandler::setListStyle(const QString &style)
{
    QTextCursor cursor = selectionCursor();
    if (cursor.isNull()) {
        return;
    }
    QTextCursor first(cursor.document());
    first.setPosition(cursor.selectionStart());
    cursor.beginEditBlock();
    if (style.isEmpty()) {
        // No list: each paragraph selected taken out of its own.
        QTextBlock block = first.block();
        const int end = cursor.selectionEnd();
        while (block.isValid() && block.position() <= end) {
            if (QTextList *list = block.textList()) {
                list->remove(block);
                QTextCursor at(block);
                QTextBlockFormat format = at.blockFormat();
                format.setIndent(0);
                at.setBlockFormat(format);
            }
            block = block.next();
        }
    } else {
        // "decimal)": a number and ")"; "disc": a bullet.
        int nameEnd = 0;
        while (nameEnd < style.size() && (style.at(nameEnd).isLetter() || style.at(nameEnd) == QLatin1Char('-'))) {
            ++nameEnd;
        }
        QTextListFormat format;
        format.setStyle(Rtf::markerStyle(style.left(nameEnd)));
        format.setIndent(1);
        format.setNumberSuffix(style.mid(nameEnd));
        if (QTextList *list = first.currentList()) {
            // A list already: it changes its kind, as TextEdit's does.
            list->setFormat(format);
        } else {
            cursor.createList(format);
        }
    }
    cursor.endEditBlock();
    Q_EMIT formatChanged();
}

void DocumentHandler::setTabStops(const QVariantList &positions)
{
    QList<QTextOption::Tab> tabs;
    for (const QVariant &position : positions) {
        tabs.append(QTextOption::Tab(position.toReal(), QTextOption::LeftTab));
    }
    std::sort(tabs.begin(), tabs.end(), [](const QTextOption::Tab &a, const QTextOption::Tab &b) {
        return a.position < b.position;
    });
    QTextBlockFormat format;
    format.setTabPositions(tabs);
    mergeBlockFormat(format);
}

// ---- the file -----------------------------------------------------------------------

QString DocumentHandler::fileName() const
{
    if (m_fileUrl.isEmpty()) {
        return m_untitledName;
    }
    return m_fileUrl.isLocalFile() ? QFileInfo(m_fileUrl.toLocalFile()).fileName() : m_fileUrl.fileName();
}

void DocumentHandler::setUntitledName(const QString &name)
{
    if (name == m_untitledName) {
        return;
    }
    m_untitledName = name;
    Q_EMIT fileChanged();
}

QString DocumentHandler::iconName() const
{
    if (m_fileUrl.isEmpty()) {
        return QString();
    }
    const QMimeType type = QMimeDatabase().mimeTypeForFile(m_fileUrl.toLocalFile());
    return type.iconName();
}

bool DocumentHandler::modified() const
{
    QTextDocument *doc = textDocument();
    return doc && doc->isModified();
}

QStringList DocumentHandler::families() const
{
    QStringList all;
    for (const QString &family : QFontDatabase::families()) {
        if (!QFontDatabase::isPrivateFamily(family)) {
            all.append(family);
        }
    }
    // The names documents commonly ask for, which the font configuration answers with
    // fonts of the same measurements.
    for (const char *alias : {"Helvetica", "Times", "Courier"}) {
        all.append(QLatin1String(alias));
    }
    all.removeDuplicates();
    std::sort(all.begin(), all.end(), [](const QString &a, const QString &b) {
        return a.compare(b, Qt::CaseInsensitive) < 0;
    });
    return all;
}

void DocumentHandler::setRichText(bool rich)
{
    if (rich == m_richText) {
        return;
    }
    m_richText = rich;
    Q_EMIT richTextChanged();
}

void DocumentHandler::setFileUrl(const QUrl &url)
{
    m_fileUrl = url;
    Q_EMIT fileChanged();
}

void DocumentHandler::resetDocument(bool rich)
{
    m_pendingAt = -1;
    m_pending = QTextCharFormat();
    // The view's font (the document's default) follows richText, so it is set first.
    setRichText(rich);
    if (QTextDocument *doc = textDocument()) {
        doc->clear();
        // A list's text 36 in.
        doc->setIndentWidth(36);
        if (rich) {
            // A new rich document's tab stops: twelve, 28 apart.
            QList<QTextOption::Tab> tabs;
            for (int i = 1; i <= 12; ++i) {
                tabs.append(QTextOption::Tab(28 * i, QTextOption::LeftTab));
            }
            QTextBlockFormat format;
            format.setTabPositions(tabs);
            QTextCursor(doc).setBlockFormat(format);
        }
        applyPage();
    }
}

void DocumentHandler::markClean()
{
    if (QTextDocument *doc = textDocument()) {
        doc->clearUndoRedoStacks();
        doc->setModified(false);
    }
}

void DocumentHandler::newDocument(bool rich)
{
    resetDocument(rich);
    setFileUrl(QUrl());
    markClean();
    Q_EMIT loaded();
}

bool DocumentHandler::load(const QUrl &url)
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return false;
    }
    const QString path = url.isLocalFile() ? url.toLocalFile() : url.toString();
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        Q_EMIT failed(QStringLiteral("The document “%1” could not be opened.").arg(QFileInfo(path).fileName()),
                      file.errorString());
        return false;
    }
    const QByteArray data = file.readAll();
    const Kind kind = kindOf(path, data.left(16));
    switch (kind) {
    case Kind::Rtf:
        resetDocument(true);
        if (!Rtf::read(data, doc, m_linkColor)) {
            doc->setPlainText(decodeText(data));
        }
        break;
    case Kind::Html:
        resetDocument(true);
        doc->setHtml(decodeText(data));
        break;
    case Kind::Markdown:
        resetDocument(true);
        doc->setMarkdown(decodeText(data));
        break;
    case Kind::Odt:
        Q_EMIT failed(QStringLiteral("The document “%1” could not be opened.").arg(QFileInfo(path).fileName()),
                      QStringLiteral("TextEdit can save OpenDocument text but not open it."));
        return false;
    case Kind::Plain:
        resetDocument(false);
        doc->setPlainText(decodeText(data));
        break;
    }
    if (kind == Kind::Html || kind == Kind::Markdown) {
        // Links in the link colour.
        const QColor wanted = m_linkColor;
        m_linkColor = QColor();
        QTextCursor cursor(doc);
        for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
            for (auto it = block.begin(); !it.atEnd(); ++it) {
                const QTextFragment fragment = it.fragment();
                if (fragment.charFormat().isAnchor() && !fragment.charFormat().anchorHref().isEmpty()) {
                    cursor.setPosition(fragment.position());
                    cursor.setPosition(fragment.position() + fragment.length(), QTextCursor::KeepAnchor);
                    QTextCharFormat link;
                    link.setForeground(wanted);
                    link.setFontUnderline(true);
                    cursor.mergeCharFormat(link);
                }
            }
        }
        m_linkColor = wanted;
    }
    // Reading the file may have set the document's margins of its own.
    applyPage();
    setFileUrl(QUrl::fromLocalFile(QFileInfo(path).absoluteFilePath()));
    markClean();
    Q_EMIT loaded();
    Q_EMIT formatChanged();
    return true;
}

bool DocumentHandler::save()
{
    return saveAs(m_fileUrl);
}

bool DocumentHandler::saveAs(const QUrl &url)
{
    QTextDocument *doc = textDocument();
    if (!doc || url.isEmpty()) {
        return false;
    }
    const QString path = url.isLocalFile() ? url.toLocalFile() : url.toString();
    const QString name = QFileInfo(path).fileName();
    const Kind kind = kindOf(path);
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        Q_EMIT failed(QStringLiteral("The document “%1” could not be saved.").arg(name), file.errorString());
        return false;
    }
    switch (kind) {
    case Kind::Rtf:
        file.write(Rtf::write(doc, m_linkColor));
        break;
    case Kind::Html:
        file.write(doc->toHtml().toUtf8());
        break;
    case Kind::Markdown:
        file.write(doc->toMarkdown().toUtf8());
        break;
    case Kind::Odt: {
        QTextDocumentWriter writer(&file, "odf");
        if (!writer.write(doc)) {
            file.cancelWriting();
            Q_EMIT failed(QStringLiteral("The document “%1” could not be saved.").arg(name),
                          QStringLiteral("OpenDocument text could not be written."));
            return false;
        }
        break;
    }
    case Kind::Plain:
        file.write(doc->toPlainText().toUtf8());
        break;
    }
    if (!file.commit()) {
        Q_EMIT failed(QStringLiteral("The document “%1” could not be saved.").arg(name), file.errorString());
        return false;
    }
    setFileUrl(QUrl::fromLocalFile(QFileInfo(path).absoluteFilePath()));
    doc->setModified(false);
    return true;
}

bool DocumentHandler::revert()
{
    if (m_fileUrl.isEmpty()) {
        return false;
    }
    return load(m_fileUrl);
}

void DocumentHandler::makePlainText()
{
    QTextDocument *doc = textDocument();
    if (!doc || !m_richText) {
        return;
    }
    const QString text = doc->toPlainText();
    resetDocument(false);
    doc->setPlainText(text);
    doc->setModified(true);
    Q_EMIT formatChanged();
}

void DocumentHandler::makeRichText()
{
    QTextDocument *doc = textDocument();
    if (!doc || m_richText) {
        return;
    }
    const QString text = doc->toPlainText();
    resetDocument(true);
    doc->setPlainText(text);
    doc->setModified(true);
    Q_EMIT formatChanged();
}

int DocumentHandler::insertPlain(const QString &given)
{
    QTextCursor cursor = selectionCursor();
    if (cursor.isNull()) {
        return m_cursorPosition;
    }
    const QString text = given.isEmpty() ? QGuiApplication::clipboard()->text() : given;
    if (text.isEmpty()) {
        return m_cursorPosition;
    }
    QTextCharFormat format = currentFormat();
    format.setAnchor(false);
    format.clearProperty(QTextFormat::AnchorHref);
    if (format.isAnchor() || format.foreground().color().rgb() == m_linkColor.rgb()) {
        format.clearForeground();
        format.setFontUnderline(false);
    }
    cursor.beginEditBlock();
    cursor.removeSelectedText();
    if (m_richText) {
        cursor.insertText(text, format);
    } else {
        cursor.insertText(text);
    }
    cursor.endEditBlock();
    return cursor.position();
}

int DocumentHandler::find(const QString &text, int from, bool backwards, bool caseSensitive) const
{
    QTextDocument *doc = textDocument();
    if (!doc || text.isEmpty()) {
        return -1;
    }
    QTextDocument::FindFlags flags;
    if (backwards) {
        flags |= QTextDocument::FindBackward;
    }
    if (caseSensitive) {
        flags |= QTextDocument::FindCaseSensitively;
    }
    QTextCursor found = doc->find(text, from, flags);
    if (found.isNull()) {
        // Round the end when the search reaches the last match.
        found = doc->find(text, backwards ? doc->characterCount() - 1 : 0, flags);
    }
    return found.isNull() ? -1 : found.selectionStart();
}

int DocumentHandler::count(const QString &text, bool caseSensitive) const
{
    QTextDocument *doc = textDocument();
    if (!doc || text.isEmpty()) {
        return 0;
    }
    const QTextDocument::FindFlags flags = caseSensitive ? QTextDocument::FindCaseSensitively : QTextDocument::FindFlags();
    int n = 0;
    QTextCursor found = doc->find(text, 0, flags);
    while (!found.isNull()) {
        ++n;
        found = doc->find(text, found, flags);
    }
    return n;
}

int DocumentHandler::replaceAll(const QString &text, const QString &replacement, bool caseSensitive)
{
    QTextDocument *doc = textDocument();
    if (!doc || text.isEmpty()) {
        return 0;
    }
    const QTextDocument::FindFlags flags = caseSensitive ? QTextDocument::FindCaseSensitively : QTextDocument::FindFlags();
    int n = 0;
    QTextCursor edit(doc);
    edit.beginEditBlock();
    QTextCursor found = doc->find(text, 0, flags);
    while (!found.isNull()) {
        found.insertText(replacement, found.charFormat());
        ++n;
        found = doc->find(text, found, flags);
    }
    edit.endEditBlock();
    return n;
}

QString DocumentHandler::selectedText() const
{
    QTextCursor cursor = selectionCursor();
    QString text = cursor.selectedText();
    text.replace(QChar::ParagraphSeparator, QLatin1Char('\n'));
    return text;
}

int DocumentHandler::replaceText(int start, int end, const QString &text)
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return end;
    }
    const int last = doc->characterCount() - 1;
    start = qBound(0, start, last);
    end = qBound(start, end, last);
    QTextCursor first(doc);
    first.setPosition(qMin(start + 1, end));
    const QTextCharFormat format = first.charFormat();
    QTextCursor cursor(doc);
    cursor.setPosition(start);
    cursor.setPosition(end, QTextCursor::KeepAnchor);
    cursor.beginEditBlock();
    if (m_richText) {
        cursor.insertText(text, format);
    } else {
        cursor.insertText(text);
    }
    cursor.endEditBlock();
    return cursor.position();
}

int DocumentHandler::typeCharacter(const QString &text)
{
    QTextDocument *doc = textDocument();
    if (!doc || text.size() != 1) {
        return -1;
    }
    const QChar typed = text.at(0);
    QTextCursor cursor = selectionCursor();
    const int at = cursor.selectionStart();
    const QChar before = at > 0 ? doc->characterAt(at - 1) : QChar();
    const auto opens = [](QChar c) {
        // A quote opens after a space, a new line or paragraph, an opening bracket or quote,
        // or a dash.
        return c.isNull() || c.isSpace() || c == QChar::ParagraphSeparator || c == QChar::LineSeparator
            || QStringLiteral("([{<“‘-–—/").contains(c);
    };

    // Smart Quotes: "it's “quoted”".
    if (m_smartQuotes && (typed == QLatin1Char('"') || typed == QLatin1Char('\''))) {
        const bool opening = opens(before);
        const QChar curly = typed == QLatin1Char('"') ? QChar(opening ? 0x201C : 0x201D) : QChar(opening ? 0x2018 : 0x2019);
        return insertPlain(QString(curly));
    }

    // Smart Dashes: two hyphens make an em dash.
    if (m_smartDashes && typed == QLatin1Char('-') && !cursor.hasSelection() && before == QLatin1Char('-')) {
        return replaceText(at - 1, at, QString(QChar(0x2014)));
    }

    // The end of a word: Text Replacement and Smart Links look at the word before it.
    static const QString enders = QStringLiteral(" \r\n\t.,;:!?)]}");
    if (!enders.contains(typed) || cursor.hasSelection() || (!m_textReplacement && !(m_smartLinks && m_richText))) {
        return -1;
    }
    const QTextBlock block = doc->findBlock(at);
    const QString line = block.text().left(at - block.position());
    int start = line.size();
    while (start > 0 && !line.at(start - 1).isSpace()) {
        --start;
    }
    const QString word = line.mid(start);
    if (word.isEmpty()) {
        return -1;
    }
    const int wordStart = block.position() + start;

    if (m_textReplacement && m_replacements.contains(word)) {
        replaceText(wordStart, at, m_replacements.value(word).toString());
        return -1;
    }

    // Smart Links: an address typed in rich text becomes a link to it.
    if (m_smartLinks && m_richText && typed != QLatin1Char('.')) {
        static const QRegularExpression web(QStringLiteral("^(https?://\\S+|www\\.[^\\s.]+\\.\\S+)$"), QRegularExpression::CaseInsensitiveOption);
        static const QRegularExpression mail(QStringLiteral("^[\\w.+-]+@[\\w-]+(\\.[\\w-]+)+$"));
        QString address = word;
        while (!address.isEmpty() && QStringLiteral(".,;:!?'\"”’").contains(address.back())) {
            address.chop(1);
        }
        QString href;
        if (web.match(address).hasMatch()) {
            href = address.startsWith(QLatin1String("www."), Qt::CaseInsensitive) ? QStringLiteral("http://") + address : address;
        } else if (mail.match(address).hasMatch()) {
            href = QStringLiteral("mailto:") + address;
        }
        QTextCursor link(doc);
        link.setPosition(qMin(wordStart + 1, at));
        // The word's own formatting, which what is typed after the link keeps.
        const QTextCharFormat plain = link.charFormat();
        if (!href.isEmpty() && !plain.isAnchor()) {
            link.beginEditBlock();
            link.setPosition(wordStart);
            link.setPosition(wordStart + address.size(), QTextCursor::KeepAnchor);
            QTextCharFormat format;
            format.setAnchor(true);
            format.setAnchorHref(href);
            format.setForeground(m_linkColor);
            format.setFontUnderline(true);
            link.mergeCharFormat(format);
            // The character typed goes in here, outside the link: put in by the view, it
            // would take the link's formatting.
            link.setPosition(at);
            if (typed == QLatin1Char('\r') || typed == QLatin1Char('\n')) {
                link.insertBlock(link.blockFormat(), plain);
            } else {
                link.insertText(QString(typed), plain);
            }
            link.endEditBlock();
            return link.position();
        }
    }
    return -1;
}

// ---- fonts ----------------------------------------------------------------------------

QStringList DocumentHandler::familiesIn(const QString &collection) const
{
    if (collection == QLatin1String("recent")) {
        return QSettings().value(QStringLiteral("Fonts/Recent")).toStringList();
    }
    QStringList all = families();
    if (collection == QLatin1String("english")) {
        all.removeIf([](const QString &family) {
            const QList<QFontDatabase::WritingSystem> systems = QFontDatabase::writingSystems(resolvedFamily(family));
            return !systems.contains(QFontDatabase::Latin);
        });
    } else if (collection == QLatin1String("fixed")) {
        all.removeIf([](const QString &family) {
            return !QFontDatabase::isFixedPitch(resolvedFamily(family));
        });
    }
    return all;
}

QStringList DocumentHandler::stylesOf(const QString &family) const
{
    QStringList styles = QFontDatabase::styles(resolvedFamily(family));
    styles.removeDuplicates();
    if (styles.isEmpty()) {
        styles = {QStringLiteral("Regular"), QStringLiteral("Italic"), QStringLiteral("Bold"), QStringLiteral("Bold Italic")};
    }
    return styles;
}

void DocumentHandler::setFamilyAndTypeface(const QString &family, const QString &style)
{
    const QString real = resolvedFamily(family);
    QTextCharFormat format;
    format.setFontFamilies(QStringList{family});
    if (!style.isEmpty()) {
        format.setFontWeight(QFontDatabase::weight(real, style));
        format.setFontItalic(QFontDatabase::italic(real, style));
    }
    mergeFormat(format);
    // Recently Used, the Fonts panel's collection: the last ten families chosen.
    QSettings settings;
    QStringList recent = settings.value(QStringLiteral("Fonts/Recent")).toStringList();
    recent.removeAll(family);
    recent.prepend(family);
    while (recent.size() > 10) {
        recent.removeLast();
    }
    settings.setValue(QStringLiteral("Fonts/Recent"), recent);
}

// ---- pages ----------------------------------------------------------------------------

QVariantMap DocumentHandler::page() const
{
    const QSizeF paper = m_pageLayout.fullRect(QPageLayout::Point).size();
    const QMarginsF margins = m_pageLayout.margins(QPageLayout::Point);
    return {{QStringLiteral("width"), paper.width()},
            {QStringLiteral("height"), paper.height()},
            {QStringLiteral("left"), margins.left()},
            {QStringLiteral("top"), margins.top()},
            {QStringLiteral("right"), margins.right()},
            {QStringLiteral("bottom"), margins.bottom()}};
}

int DocumentHandler::pageCount() const
{
    QTextDocument *doc = textDocument();
    return doc && m_wrapToPage ? qMax(1, doc->pageCount()) : 1;
}

void DocumentHandler::setWrapToPage(bool on, qreal gap)
{
    if (on == m_wrapToPage && gap == m_pageGap) {
        return;
    }
    m_wrapToPage = on;
    m_pageGap = gap;
    // The view takes its width first (the paper's), then the pages are laid out at it.
    Q_EMIT pageChanged();
    applyPage();
    Q_EMIT pageCountChanged();
}

void DocumentHandler::applyPage()
{
    QTextDocument *doc = textDocument();
    if (!doc) {
        return;
    }
    // On pages, the document's own margins are the paper's, and below each page the room
    // to the next: the layout starts every page's text the top margin down and ends it the
    // bottom one (and the gap) up. Across the window, the view's padding is the margin.
    QTextFrame *root = doc->rootFrame();
    QTextFrameFormat format = root->frameFormat();
    if (m_wrapToPage) {
        const QMarginsF margins = m_pageLayout.margins(QPageLayout::Point);
        format.setLeftMargin(margins.left());
        format.setRightMargin(margins.right());
        format.setTopMargin(margins.top());
        format.setBottomMargin(margins.bottom() + m_pageGap);
    } else {
        format.setMargin(0);
    }
    if (format != root->frameFormat()) {
        root->setFrameFormat(format);
    }
    if (m_wrapToPage) {
        const QSizeF paper = m_pageLayout.fullRect(QPageLayout::Point).size();
        doc->setPageSize(QSizeF(paper.width(), paper.height() + m_pageGap));
    } else if (doc->pageSize().height() > 0) {
        doc->setTextWidth(doc->textWidth());
    }
}

std::unique_ptr<QTextDocument> DocumentHandler::pagedCopy() const
{
    QTextDocument *doc = textDocument();
    std::unique_ptr<QTextDocument> copy(doc ? doc->clone() : new QTextDocument);
    const QMarginsF margins = m_pageLayout.margins(QPageLayout::Point);
    QTextFrameFormat format = copy->rootFrame()->frameFormat();
    format.setLeftMargin(margins.left());
    format.setRightMargin(margins.right());
    format.setTopMargin(margins.top());
    format.setBottomMargin(margins.bottom());
    copy->rootFrame()->setFrameFormat(format);
    copy->setPageSize(m_pageLayout.fullRect(QPageLayout::Point).size());
    return copy;
}

void DocumentHandler::printTo(QPrinter &printer) const
{
    std::unique_ptr<QTextDocument> copy = pagedCopy();
    printer.setFullPage(true);
    QPainter painter;
    if (!painter.begin(&printer)) {
        return;
    }
    // A point of the page is this many of the printer's dots.
    const QSizeF paper = m_pageLayout.fullRect(QPageLayout::Point).size();
    const QRectF dots = printer.paperRect(QPrinter::DevicePixel);
    const qreal sx = dots.width() / paper.width();
    const qreal sy = dots.height() / paper.height();
    const int pages = copy->pageCount();
    const int first = printer.fromPage() > 0 ? qBound(1, printer.fromPage(), pages) : 1;
    const int last = printer.toPage() > 0 ? qBound(first, printer.toPage(), pages) : pages;
    for (int page = first; page <= last; ++page) {
        if (page > first) {
            printer.newPage();
        }
        const QRectF area(0, (page - 1) * paper.height(), paper.width(), paper.height());
        painter.save();
        painter.scale(sx, sy);
        painter.translate(0, -area.top());
        painter.setClipRect(area);
        QAbstractTextDocumentLayout::PaintContext context;
        context.clip = area;
        // The text in black on paper, whatever the appearance the window is in.
        context.palette.setColor(QPalette::Text, Qt::black);
        copy->documentLayout()->draw(&painter, context);
        painter.restore();
    }
    painter.end();
}

void DocumentHandler::pageSetup()
{
    QPrinter printer(QPrinter::HighResolution);
    printer.setPageLayout(m_pageLayout);
    QPageSetupDialog dialog(&printer);
    dialog.setWindowTitle(QStringLiteral("Page Setup"));
    if (dialog.exec() != QDialog::Accepted) {
        return;
    }
    m_pageLayout = printer.pageLayout();
    m_pageLayout.setUnits(QPageLayout::Point);
    applyPage();
    Q_EMIT pageChanged();
}

void DocumentHandler::print()
{
    QPrinter printer(QPrinter::HighResolution);
    printer.setPageLayout(m_pageLayout);
    printer.setDocName(fileName());
    // Printed to a file (with no printer, the dialog's only choice), it is a PDF named as
    // the document, in Documents.
    const QString name = QFileInfo(fileName()).completeBaseName().isEmpty() ? fileName() : QFileInfo(fileName()).completeBaseName();
    printer.setOutputFileName(QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + QLatin1Char('/') + name + QStringLiteral(".pdf"));
    QPrintDialog dialog(&printer);
    dialog.setWindowTitle(QStringLiteral("Print"));
    dialog.setOptions(QAbstractPrintDialog::PrintPageRange | QAbstractPrintDialog::PrintToFile | QAbstractPrintDialog::PrintShowPageSize);
    dialog.setMinMax(1, pagedCopy()->pageCount());
    if (dialog.exec() != QDialog::Accepted) {
        return;
    }
    printTo(printer);
}

bool DocumentHandler::exportPdf(const QUrl &url)
{
    const QString path = url.isLocalFile() ? url.toLocalFile() : url.toString();
    QPrinter printer(QPrinter::HighResolution);
    printer.setOutputFormat(QPrinter::PdfFormat);
    printer.setOutputFileName(path);
    printer.setPageLayout(m_pageLayout);
    printer.setDocName(fileName());
    printer.setCreator(QStringLiteral("TextEdit"));
    printTo(printer);
    if (!QFileInfo::exists(path)) {
        Q_EMIT failed(QStringLiteral("The document “%1” could not be exported.").arg(QFileInfo(path).fileName()),
                      QStringLiteral("The PDF could not be written."));
        return false;
    }
    return true;
}

QString DocumentHandler::linkAt(int position) const
{
    QTextDocument *doc = textDocument();
    if (!doc || position < 0 || position >= doc->characterCount() - 1) {
        return QString();
    }
    QTextCursor cursor(doc);
    cursor.setPosition(position + 1);
    const QTextCharFormat format = cursor.charFormat();
    return format.isAnchor() ? format.anchorHref() : QString();
}
