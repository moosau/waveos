#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickTextDocument>
#include <QtQml/qqmlregistration.h>

class QTextCursor;
class QTextCharFormat;

// What Stickies' Font menu does to a note's text: bold, italic, underline and
// strikethrough, and the text bigger or smaller; on the selection, or the word at the
// cursor. And the note's text in and out as rich text.
class StickyText : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickTextDocument *document MEMBER m_document NOTIFY documentChanged)
    Q_PROPERTY(int cursorPosition MEMBER m_cursor NOTIFY formatChanged)
    Q_PROPERTY(int selectionStart MEMBER m_start NOTIFY formatChanged)
    Q_PROPERTY(int selectionEnd MEMBER m_end NOTIFY formatChanged)
    Q_PROPERTY(bool bold READ bold NOTIFY formatChanged)
    Q_PROPERTY(bool italic READ italic NOTIFY formatChanged)
    Q_PROPERTY(bool underline READ underline NOTIFY formatChanged)
    Q_PROPERTY(bool strikeout READ strikeout NOTIFY formatChanged)

public:
    explicit StickyText(QObject *parent = nullptr);

    bool bold() const;
    bool italic() const;
    bool underline() const;
    bool strikeout() const;

    Q_INVOKABLE void load(const QString &html, int pixelSize);
    Q_INVOKABLE QString html() const;
    // The first line of the text: what a folded-up note shows in its title bar.
    Q_INVOKABLE QString firstLine() const;
    Q_INVOKABLE void toggleBold();
    Q_INVOKABLE void toggleItalic();
    Q_INVOKABLE void toggleUnderline();
    Q_INVOKABLE void toggleStrikeout();
    // Bigger (+1) or Smaller (-1): each size a step along the list of sizes.
    Q_INVOKABLE void resize(int step);

Q_SIGNALS:
    void documentChanged();
    void formatChanged();

private:
    QTextCursor cursor() const;
    void apply(const QTextCharFormat &format);

    QPointer<QQuickTextDocument> m_document;
    int m_cursor = 0;
    int m_start = 0;
    int m_end = 0;
};
