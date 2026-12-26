#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickTextDocument>
#include <QTextCursor>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

class QTextDocument;

// What the note's editor does to its text beyond typing, on the QTextDocument of its
// TextEdit: the paragraph styles (Title, Heading, Subheading, Body, Monostyled), bold,
// italic, underline and strikethrough, bulleted and numbered lists and
// checklists, tables, pictures and links. A note's first line is its title, in the Title
// style; Return after a heading goes on in Body, as Notes does, and in a list starts the
// next item (a checklist's not ticked), or ends the list when the item is empty.
//
// The checklists' round boxes are drawn by the editor over the text (checkItems says where
// they are); a click there ticks or unticks the item (toggleCheck).
class NoteDocument : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(int cursorPosition MEMBER m_cursor WRITE setCursorPosition NOTIFY cursorChanged)
    Q_PROPERTY(int selectionStart MEMBER m_start WRITE setSelectionStart NOTIFY cursorChanged)
    Q_PROPERTY(int selectionEnd MEMBER m_end WRITE setSelectionEnd NOTIFY cursorChanged)
    // The pixel size of body text, from which the others are measured.
    Q_PROPERTY(int bodySize MEMBER m_bodySize NOTIFY documentChanged)
    Q_PROPERTY(QColor textColor MEMBER m_textColor WRITE setTextColor NOTIFY documentChanged)
    Q_PROPERTY(QColor linkColor MEMBER m_linkColor NOTIFY documentChanged)

    Q_PROPERTY(int paragraphStyle READ paragraphStyle NOTIFY formatChanged)
    Q_PROPERTY(bool bold READ bold NOTIFY formatChanged)
    Q_PROPERTY(bool italic READ italic NOTIFY formatChanged)
    Q_PROPERTY(bool underline READ underline NOTIFY formatChanged)
    Q_PROPERTY(bool strikeout READ strikeout NOTIFY formatChanged)
    Q_PROPERTY(int listKind READ listKind NOTIFY formatChanged)
    Q_PROPERTY(bool inTable READ inTable NOTIFY formatChanged)
    Q_PROPERTY(QString link READ link NOTIFY formatChanged)
    // [{position, checked}]: each checklist item, by where its text starts.
    Q_PROPERTY(QVariantList checkItems READ checkItems NOTIFY checksChanged)
    // [{rows, columns, cells: [{row, column, first, last}]}]: each table, and where each of
    // its cells' text begins and ends, for the editor to draw the table's lines (Qt Quick's
    // text draws no borders of a table's own).
    Q_PROPERTY(QVariantList tables READ tables NOTIFY checksChanged)

public:
    enum Style { Title, Heading, Subheading, Body, Monostyled };
    Q_ENUM(Style)
    enum List { NoList = -1, Bulleted, Numbered, Checklist };
    Q_ENUM(List)

    explicit NoteDocument(QObject *parent = nullptr);

    QQuickTextDocument *document() const;
    void setDocument(QQuickTextDocument *document);
    void setCursorPosition(int position);
    void setSelectionStart(int position);
    void setSelectionEnd(int position);
    void setTextColor(const QColor &color);

    int paragraphStyle() const;
    bool bold() const;
    bool italic() const;
    bool underline() const;
    bool strikeout() const;
    int listKind() const;
    bool inTable() const;
    QString link() const;
    QVariantList checkItems() const;
    QVariantList tables() const;

    // The note's text in and out. An empty note starts in the Title style.
    Q_INVOKABLE void load(const QString &html);
    Q_INVOKABLE QString html() const;
    Q_INVOKABLE QString plainText() const;

    Q_INVOKABLE void setStyle(int style);
    Q_INVOKABLE void toggleBold();
    Q_INVOKABLE void toggleItalic();
    Q_INVOKABLE void toggleUnderline();
    Q_INVOKABLE void toggleStrikeout();
    Q_INVOKABLE void toggleList(int kind);
    Q_INVOKABLE void toggleCheck(int position);
    // Ticks off or clears every item of the checklist at the cursor.
    Q_INVOKABLE void checkAll(bool checked);
    Q_INVOKABLE void insertTable(int rows, int columns);
    Q_INVOKABLE void addTableRow();
    Q_INVOKABLE void addTableColumn();
    Q_INVOKABLE void insertImage(const QString &url, qreal maxWidth);
    Q_INVOKABLE void insertFileLink(const QString &url, const QString &name);
    Q_INVOKABLE void setLink(const QString &url, const QString &text);
    Q_INVOKABLE void removeLink();
    // Return pressed: handled here (true) where Notes does something of its own.
    Q_INVOKABLE bool handleReturn();
    // Tab and Shift-Tab in a list: the item one level in or out.
    Q_INVOKABLE bool indent(int by);
    // The link at a place in the text, or "".
    Q_INVOKABLE QString linkAt(int position) const;

Q_SIGNALS:
    void documentChanged();
    void cursorChanged();
    void formatChanged();
    void checksChanged();
    // The text changed (not by load()).
    void edited();
    // Where the cursor should go after a change made here.
    void cursorMoved(int position);

private:
    QTextDocument *textDocument() const;
    QTextCursor cursor() const;
    QTextCharFormat styleFormat(int style) const;
    void applyCharFormat(const QTextCharFormat &format);
    void setBodyFormat(QTextCursor &cursor);

    QPointer<QQuickTextDocument> m_document;
    int m_cursor = 0;
    int m_start = 0;
    int m_end = 0;
    int m_bodySize = 14;
    QColor m_textColor = Qt::black;
    QColor m_linkColor = QColor(0xD9, 0x92, 0x00);
    bool m_loading = false;
    QTimer m_checks;
};
