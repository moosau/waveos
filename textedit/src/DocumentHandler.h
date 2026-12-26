#pragma once

#include <QColor>
#include <QObject>
#include <QPageLayout>
#include <QVariantList>
#include <QVariantMap>
#include <QPointer>
#include <QQuickTextDocument>
#include <QStringList>
#include <QTextCharFormat>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

#include <memory>

class QPrinter;
class QTextDocument;
class QTextCursor;

// One document's text and file, behind a window's text view: what is loaded from and
// saved to the file (RTF, HTML, Markdown, plain text), and the formatting of what is
// selected, which the format bar shows and changes. The view (a TextEdit) gives it its
// QTextDocument and where its cursor and selection are.
//
// Sizes are pixels, which on WaveOS's screen are points (Rtf.h).
class DocumentHandler : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(int cursorPosition READ cursorPosition WRITE setCursorPosition NOTIFY selectionChanged)
    Q_PROPERTY(int selectionStart READ selectionStart WRITE setSelectionStart NOTIFY selectionChanged)
    Q_PROPERTY(int selectionEnd READ selectionEnd WRITE setSelectionEnd NOTIFY selectionChanged)
    // The colour links are drawn in (they are set in it when a document is read).
    Q_PROPERTY(QColor linkColor READ linkColor WRITE setLinkColor NOTIFY linkColorChanged)

    // The formatting of the selection, or where text typed now would go.
    Q_PROPERTY(QString fontFamily READ fontFamily NOTIFY formatChanged)
    Q_PROPERTY(QString typeface READ typeface NOTIFY formatChanged)
    Q_PROPERTY(QStringList typefaces READ typefaces NOTIFY formatChanged)
    Q_PROPERTY(int fontSize READ fontSize NOTIFY formatChanged)
    Q_PROPERTY(bool bold READ bold NOTIFY formatChanged)
    Q_PROPERTY(bool italic READ italic NOTIFY formatChanged)
    Q_PROPERTY(bool underline READ underline NOTIFY formatChanged)
    Q_PROPERTY(bool strikeOut READ strikeOut NOTIFY formatChanged)
    // Invalid when the text has no colour of its own (it is drawn in the text's colour).
    Q_PROPERTY(QColor textColor READ textColor NOTIFY formatChanged)
    // Transparent when the text has no background.
    Q_PROPERTY(QColor backgroundColor READ backgroundColor NOTIFY formatChanged)
    // 0 left, 1 centre, 2 right, 3 justified: the format bar's order.
    Q_PROPERTY(int alignment READ alignment NOTIFY formatChanged)
    // Lines as a multiple of the font's (1, 1.15, 1.5, 2...).
    Q_PROPERTY(qreal lineSpacing READ lineSpacing NOTIFY formatChanged)
    // The first paragraph selected's left indent, first-line indent and right indent.
    Q_PROPERTY(qreal leftIndent READ leftIndent NOTIFY formatChanged)
    Q_PROPERTY(qreal firstLineIndent READ firstLineIndent NOTIFY formatChanged)
    Q_PROPERTY(qreal rightIndent READ rightIndent NOTIFY formatChanged)
    // The paragraph's list: its marker's name and what follows a number ("disc", "decimal.",
    // "decimal)", "upper-alpha."); empty for none.
    Q_PROPERTY(QString listStyle READ listStyle NOTIFY formatChanged)
    // The paragraph's tab stops, from the text's left edge.
    Q_PROPERTY(QVariantList tabStops READ tabStops NOTIFY formatChanged)

    Q_PROPERTY(QUrl fileUrl READ fileUrl NOTIFY fileChanged)
    // The name the window shows: the file's name, or "Untitled" before it has one.
    Q_PROPERTY(QString fileName READ fileName NOTIFY fileChanged)
    Q_PROPERTY(QString untitledName READ untitledName WRITE setUntitledName NOTIFY fileChanged)
    // The icon of the file's type, in the icon theme.
    Q_PROPERTY(QString iconName READ iconName NOTIFY fileChanged)
    // Rich text (formatting, the ruler and format bar) or plain text.
    Q_PROPERTY(bool richText READ richText NOTIFY richTextChanged)
    Q_PROPERTY(bool modified READ modified NOTIFY modifiedChanged)
    // Every font family there is, for the font pop-up.
    Q_PROPERTY(QStringList families READ families CONSTANT)

    // Edit > Substitutions: what typing changes as it goes (typeCharacter).
    Q_PROPERTY(bool smartQuotes MEMBER m_smartQuotes NOTIFY substitutionsChanged)
    Q_PROPERTY(bool smartDashes MEMBER m_smartDashes NOTIFY substitutionsChanged)
    Q_PROPERTY(bool smartLinks MEMBER m_smartLinks NOTIFY substitutionsChanged)
    Q_PROPERTY(bool textReplacement MEMBER m_textReplacement NOTIFY substitutionsChanged)
    // Text Replacement's list: what is typed, and what it is replaced with.
    Q_PROPERTY(QVariantMap replacements MEMBER m_replacements NOTIFY substitutionsChanged)

    // Format > Wrap to Page: the text laid out on pages of the paper Page Setup chose, inside
    // its margins, each page `pageGap` below the last (setWrapToPage).
    Q_PROPERTY(bool wrapToPage READ wrapToPage NOTIFY pageChanged)
    // The paper and its margins, in points: {width, height, left, top, right, bottom}.
    Q_PROPERTY(QVariantMap page READ page NOTIFY pageChanged)
    // How many pages the text takes, wrapped to the page.
    Q_PROPERTY(int pageCount READ pageCount NOTIFY pageCountChanged)

public:
    explicit DocumentHandler(QObject *parent = nullptr);

    QQuickTextDocument *document() const { return m_document; }
    void setDocument(QQuickTextDocument *document);
    int cursorPosition() const { return m_cursorPosition; }
    void setCursorPosition(int position);
    int selectionStart() const { return m_selectionStart; }
    void setSelectionStart(int position);
    int selectionEnd() const { return m_selectionEnd; }
    void setSelectionEnd(int position);
    QColor linkColor() const { return m_linkColor; }
    void setLinkColor(const QColor &color);

    QString fontFamily() const;
    QString typeface() const;
    QStringList typefaces() const;
    int fontSize() const;
    bool bold() const;
    bool italic() const;
    bool underline() const;
    bool strikeOut() const;
    QColor textColor() const;
    QColor backgroundColor() const;
    int alignment() const;
    qreal lineSpacing() const;
    QString listStyle() const;
    QVariantList tabStops() const;
    qreal leftIndent() const;
    qreal firstLineIndent() const;
    qreal rightIndent() const;

    QUrl fileUrl() const { return m_fileUrl; }
    QString fileName() const;
    QString untitledName() const { return m_untitledName; }
    void setUntitledName(const QString &name);
    QString iconName() const;
    bool richText() const { return m_richText; }
    bool modified() const;
    QStringList families() const;

    // A new, empty document: rich (in `font`, at `size`) or plain.
    Q_INVOKABLE void newDocument(bool rich);
    // Reads the file at `url`. False (with `failed`) if it cannot be read.
    Q_INVOKABLE bool load(const QUrl &url);
    // Writes it to its file, or to `url` (and makes that its file), in the format the
    // file's extension names: .rtf, .html/.htm, .odt, .md, anything else plain text.
    Q_INVOKABLE bool save();
    Q_INVOKABLE bool saveAs(const QUrl &url);
    // Throws away the changes since it was last saved.
    Q_INVOKABLE bool revert();

    Q_INVOKABLE void setFontFamily(const QString &family);
    Q_INVOKABLE void setTypeface(const QString &style);
    Q_INVOKABLE void setFontSize(int size);
    Q_INVOKABLE void changeFontSize(int by);
    Q_INVOKABLE void setBold(bool on);
    Q_INVOKABLE void setItalic(bool on);
    Q_INVOKABLE void setUnderline(bool on);
    Q_INVOKABLE void setStrikeOut(bool on);
    Q_INVOKABLE void setTextColor(const QColor &color);
    Q_INVOKABLE void setBackgroundColor(const QColor &color);
    Q_INVOKABLE void setAlignment(int alignment);
    Q_INVOKABLE void setLineSpacing(qreal multiple);
    Q_INVOKABLE void setIndents(qreal left, qreal firstLine, qreal right);
    // Makes the paragraphs selected a list of style (listStyle's names), or, empty, no list.
    Q_INVOKABLE void setListStyle(const QString &style);
    Q_INVOKABLE void setTabStops(const QVariantList &positions);

    // Turns the document into plain text (its formatting is lost) or rich text.
    Q_INVOKABLE void makePlainText();
    Q_INVOKABLE void makeRichText();
    // Puts `text` (the clipboard's when empty) in place of the selection, unformatted, in
    // the formatting there; returns where the cursor goes after it.
    Q_INVOKABLE int insertPlain(const QString &text = QString());
    // The next (or previous) place `text` is found from `from`, going round the end; -1
    // if it is nowhere.
    Q_INVOKABLE int find(const QString &text, int from, bool backwards, bool caseSensitive) const;
    // How many times `text` is in the document.
    Q_INVOKABLE int count(const QString &text, bool caseSensitive) const;
    // Replaces `text` everywhere with `replacement`; how many were replaced.
    Q_INVOKABLE int replaceAll(const QString &text, const QString &replacement, bool caseSensitive);
    // The selection's text, for Use Selection for Find.
    Q_INVOKABLE QString selectedText() const;
    // The link at a place in the text, or "".
    Q_INVOKABLE QString linkAt(int position) const;
    // Marks the document saved as it is (after it was set up by the window).
    Q_INVOKABLE void markClean();
    // Puts `text` in place of [start, end) in the formatting of the text there (a guess for a
    // misspelt word); returns where the replacement ends.
    Q_INVOKABLE int replaceText(int start, int end, const QString &text);
    // A character typed at the insertion point, before the view puts it in, as Edit >
    // Substitutions has it: a quote is put in curly (opening or closing) and a second hyphen
    // makes the first an em dash, and the position the insertion point goes to is returned;
    // a space, a return or a punctuation mark ends the word before it, which Text
    // Replacement may replace and Smart Links make a link, and -1 is returned, the view
    // putting the character in itself. -1 for anything else.
    Q_INVOKABLE int typeCharacter(const QString &text);

    // The Fonts panel: the families of a collection ("all", "english", "fixed", "recent"),
    // a family's typefaces, and both set at once (the family then remembered as used).
    Q_INVOKABLE QStringList familiesIn(const QString &collection) const;
    Q_INVOKABLE QStringList stylesOf(const QString &family) const;
    Q_INVOKABLE void setFamilyAndTypeface(const QString &family, const QString &style);

    bool wrapToPage() const { return m_wrapToPage; }
    QVariantMap page() const;
    int pageCount() const;
    // Lays the text out on pages (or across the window again); `gap` is the room between
    // pages.
    Q_INVOKABLE void setWrapToPage(bool on, qreal gap);
    // Lays the pages out again (after the view has set the text's width of its own).
    Q_INVOKABLE void refreshPage() { applyPage(); }
    // File > Page Setup…, File > Print… and File > Export as PDF…: the desktop's page setup
    // and print dialogs, and a PDF of the pages written to `url`, each page as Print sets it.
    Q_INVOKABLE void pageSetup();
    Q_INVOKABLE void print();
    Q_INVOKABLE bool exportPdf(const QUrl &url);

Q_SIGNALS:
    void documentChanged();
    void selectionChanged();
    void linkColorChanged();
    void formatChanged();
    void fileChanged();
    void richTextChanged();
    void modifiedChanged();
    void substitutionsChanged();
    void pageChanged();
    void pageCountChanged();
    // Something could not be read or written: what to tell the user.
    void failed(const QString &title, const QString &message);
    // A document was read into it (the view puts its cursor at the start).
    void loaded();

private:
    QTextDocument *textDocument() const;
    QTextCursor selectionCursor() const;
    QTextCharFormat currentFormat() const;
    QTextBlockFormat currentBlockFormat() const;
    void mergeFormat(const QTextCharFormat &format);
    void mergeBlockFormat(const QTextBlockFormat &format);
    void applyPending();
    void setRichText(bool rich);
    void setFileUrl(const QUrl &url);
    void resetDocument(bool rich);
    void applyPage();
    // The document laid out on the paper with its margins, for printing: a copy of it.
    std::unique_ptr<QTextDocument> pagedCopy() const;
    void printTo(QPrinter &printer) const;

    QPointer<QQuickTextDocument> m_document;
    int m_cursorPosition = 0;
    int m_selectionStart = 0;
    int m_selectionEnd = 0;
    QColor m_linkColor = QColor(0x00, 0x68, 0xda);
    QUrl m_fileUrl;
    QString m_untitledName = QStringLiteral("Untitled");
    bool m_richText = true;
    // The format text typed at m_pendingAt takes: what was chosen in the format bar with
    // nothing selected. The view's own cursor cannot be reached from here, so what is
    // typed is formatted after it is put in.
    QTextCharFormat m_pending;
    int m_pendingAt = -1;
    int m_pendingFrom = -1;
    int m_pendingTo = -1;
    bool m_pendingQueued = false;
    bool m_applying = false;
    bool m_smartQuotes = true;
    bool m_smartDashes = true;
    bool m_smartLinks = false;
    bool m_textReplacement = true;
    QVariantMap m_replacements;
    bool m_wrapToPage = false;
    qreal m_pageGap = 0;
    // Page Setup's paper and margins: the country's paper (US Letter or A4), 72 points to
    // each side and 90 above and below.
    QPageLayout m_pageLayout;
};
