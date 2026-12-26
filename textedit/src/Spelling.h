#pragma once

#include <QList>
#include <QObject>
#include <QPointer>
#include <QQuickPaintedItem>
#include <QQuickTextDocument>
#include <QSet>
#include <QStringList>
#include <QSyntaxHighlighter>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

#include <memory>

struct SpellerPrivate;

// The words of a language, as the system's spelling dictionaries have them: Enchant, the
// spelling library every desktop on Linux shares (its hunspell and aspell dictionaries,
// and the words learned in any program, ~/.config/enchant/<language>.dic). It is loaded
// when it is first needed rather than linked to, so TextEdit runs, checking nothing,
// where it is missing. One for the program: every window checks against it.
class Speller : public QObject
{
    Q_OBJECT

public:
    static Speller *instance();
    ~Speller() override;

    bool available() const;
    // The language chosen ("en_GB"), or "" for Automatic by Language (the system's).
    QString language() const;
    void setLanguage(const QString &tag);
    // The language the words are checked in now.
    QString effectiveLanguage() const;
    // The languages there are dictionaries for, by tag, in order.
    QStringList languages() const;

    // Whether `word` is spelt right (true when there is nothing to check it with).
    bool check(const QString &word);
    QStringList suggest(const QString &word);
    // Learn Spelling: added to the user's own words, which every program shares.
    void learn(const QString &word);
    void unlearn(const QString &word);
    bool learned(const QString &word);

Q_SIGNALS:
    // The language or the words learned changed: what is marked is checked again.
    void wordsChanged();

private:
    Speller();
    void openDictionary();

    std::unique_ptr<SpellerPrivate> d;
};

// A document's spelling, checked as it is typed: a syntax highlighter on the text view's
// QTextDocument that sets no formats of its own but notes, for each paragraph, which of its
// words are misspelt; SpellingMarks draws them under the words. The word being typed is
// left alone until the insertion point leaves it.
class SpellChecker : public QSyntaxHighlighter
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QQuickTextDocument *document READ quickDocument WRITE setQuickDocument NOTIFY documentChanged)
    // Check Spelling While Typing: whether misspelt words are marked.
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(int cursorPosition READ cursorPosition WRITE setCursorPosition NOTIFY marksChanged)
    // Whether there is a dictionary to check with.
    Q_PROPERTY(bool available READ available CONSTANT)
    // The language, "" for Automatic by Language; and those there are, as {tag, name}.
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    Q_PROPERTY(QVariantList languages READ languages CONSTANT)
    Q_PROPERTY(QString automaticName READ automaticName CONSTANT)

public:
    explicit SpellChecker(QObject *parent = nullptr);

    QQuickTextDocument *quickDocument() const { return m_quickDocument; }
    void setQuickDocument(QQuickTextDocument *document);
    bool active() const { return m_active; }
    void setActive(bool active);
    int cursorPosition() const { return m_cursorPosition; }
    void setCursorPosition(int position);
    bool available() const;
    QString language() const;
    void setLanguage(const QString &tag);
    QVariantList languages() const;
    QString automaticName() const;

    // The misspelt word at `position` (in it or just after it): {start, end, word}, or
    // an empty map.
    Q_INVOKABLE QVariantMap misspellingAt(int position) const;
    // The first misspelt word after `from`, going round the end, whether or not words are
    // marked as they are typed (Check Document Now, the panel's Find Next); empty if none.
    Q_INVOKABLE QVariantMap nextMisspelling(int from) const;
    Q_INVOKABLE QStringList suggestions(const QString &word) const;
    Q_INVOKABLE bool isMisspelt(const QString &word) const;
    // Ignore Spelling: the word is right in this document from now on.
    Q_INVOKABLE void ignore(const QString &word);
    Q_INVOKABLE void learn(const QString &word);
    Q_INVOKABLE void unlearn(const QString &word);
    Q_INVOKABLE bool isLearned(const QString &word) const;

    struct Mark {
        int start;
        int end;
    };
    // The misspelt words to draw marks under, in the document's order.
    QList<Mark> marks() const;

Q_SIGNALS:
    void documentChanged();
    void activeChanged();
    void languageChanged();
    void marksChanged();

protected:
    void highlightBlock(const QString &text) override;

private:
    // The misspelt words of a paragraph's text, from its start.
    QList<Mark> misspellingsIn(const QString &text, int blockPosition) const;
    bool wordIsRight(const QString &word) const;
    void recheck();

    QPointer<QQuickTextDocument> m_quickDocument;
    bool m_active = true;
    int m_cursorPosition = 0;
    // Where the text was last typed or deleted, while the insertion point is still in that
    // word: the word is not marked yet. -1 when it has been left.
    int m_editAt = -1;
    QSet<QString> m_ignored;
    bool m_marksQueued = false;
};

// The marks under a document's misspelt words: a row of round red dots under each. It lies
// over the text view's visible part (the Flickable), and draws the marks of the part of the
// document scrolled into it.
class SpellingMarks : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(SpellChecker *checker READ checker WRITE setChecker NOTIFY checkerChanged)
    // Where the document's top left corner is in this item: the text view's padding, less
    // how far it is scrolled.
    Q_PROPERTY(QPointF origin READ origin WRITE setOrigin NOTIFY originChanged)
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY colorChanged)

public:
    explicit SpellingMarks(QQuickItem *parent = nullptr);

    SpellChecker *checker() const { return m_checker; }
    void setChecker(SpellChecker *checker);
    QPointF origin() const { return m_origin; }
    void setOrigin(const QPointF &origin);
    QColor color() const { return m_color; }
    void setColor(const QColor &color);

    void paint(QPainter *painter) override;

Q_SIGNALS:
    void checkerChanged();
    void originChanged();
    void colorChanged();

private:
    QPointer<SpellChecker> m_checker;
    QPointF m_origin;
    QColor m_color = QColor(0xff, 0x38, 0x3c);
};
