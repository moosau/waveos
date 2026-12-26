#include "Spelling.h"

#include <QAbstractTextDocumentLayout>
#include <QLibrary>
#include <QLocale>
#include <QPainter>
#include <QRegularExpression>
#include <QSettings>
#include <QTextBlock>
#include <QTextBoundaryFinder>
#include <QTextDocument>
#include <QTextFragment>
#include <QTextLayout>
#include <QTimer>

#include <sys/types.h>

// ---- Enchant ------------------------------------------------------------------------------

namespace
{
struct EnchantBroker;
struct EnchantDict;
using DescribeFn = void (*)(const char *tag, const char *providerName, const char *providerDescription,
                            const char *providerFile, void *data);
}

struct SpellerPrivate {
    QLibrary library;
    EnchantBroker *broker = nullptr;
    EnchantDict *dict = nullptr;
    QString language;
    QString effective;
    QStringList languages;

    EnchantBroker *(*brokerInit)() = nullptr;
    EnchantDict *(*requestDict)(EnchantBroker *, const char *) = nullptr;
    void (*freeDict)(EnchantBroker *, EnchantDict *) = nullptr;
    int (*dictExists)(EnchantBroker *, const char *) = nullptr;
    void (*listDicts)(EnchantBroker *, DescribeFn, void *) = nullptr;
    int (*check)(EnchantDict *, const char *, ssize_t) = nullptr;
    char **(*suggest)(EnchantDict *, const char *, ssize_t, size_t *) = nullptr;
    void (*freeList)(EnchantDict *, char **) = nullptr;
    void (*add)(EnchantDict *, const char *, ssize_t) = nullptr;
    void (*remove)(EnchantDict *, const char *, ssize_t) = nullptr;
    int (*isAdded)(EnchantDict *, const char *, ssize_t) = nullptr;

    template<typename F>
    bool resolve(F &function, const char *name)
    {
        function = reinterpret_cast<F>(library.resolve(name));
        return function != nullptr;
    }
};

Speller *Speller::instance()
{
    static Speller *speller = new Speller;
    return speller;
}

Speller::Speller()
    : d(std::make_unique<SpellerPrivate>())
{
    d->library.setFileNameAndVersion(QStringLiteral("enchant-2"), 2);
    if (!d->library.load()) {
        return;
    }
    const bool resolved = d->resolve(d->brokerInit, "enchant_broker_init")
        && d->resolve(d->requestDict, "enchant_broker_request_dict")
        && d->resolve(d->freeDict, "enchant_broker_free_dict")
        && d->resolve(d->dictExists, "enchant_broker_dict_exists")
        && d->resolve(d->listDicts, "enchant_broker_list_dicts")
        && d->resolve(d->check, "enchant_dict_check")
        && d->resolve(d->suggest, "enchant_dict_suggest")
        && d->resolve(d->freeList, "enchant_dict_free_string_list")
        && d->resolve(d->add, "enchant_dict_add")
        && d->resolve(d->remove, "enchant_dict_remove")
        && d->resolve(d->isAdded, "enchant_dict_is_added");
    if (!resolved) {
        return;
    }
    d->broker = d->brokerInit();
    if (!d->broker) {
        return;
    }
    // The languages: a dictionary's tag, "en" or "en_GB" (not the variants some
    // dictionaries add, "en-variant_1").
    static const QRegularExpression plainTag(QStringLiteral("^[a-z]{2,3}(_[A-Z]{2})?$"));
    QStringList tags;
    d->listDicts(d->broker, [](const char *tag, const char *, const char *, const char *, void *data) {
        static_cast<QStringList *>(data)->append(QString::fromUtf8(tag));
    }, &tags);
    for (const QString &tag : std::as_const(tags)) {
        if (plainTag.match(tag).hasMatch()) {
            d->languages.append(tag);
        }
    }
    d->languages.removeDuplicates();
    d->languages.sort();
    d->language = QSettings().value(QStringLiteral("Spelling/Language")).toString();
    openDictionary();
}

Speller::~Speller()
{
    // The broker is left to the end of the program: Enchant's providers do not all
    // unload cleanly.
}

void Speller::openDictionary()
{
    if (!d->broker) {
        return;
    }
    if (d->dict) {
        d->freeDict(d->broker, d->dict);
        d->dict = nullptr;
    }
    QStringList wanted;
    if (!d->language.isEmpty()) {
        wanted.append(d->language);
    }
    // Automatic by Language: the system's language, then English.
    const QString system = QLocale::system().name();
    wanted << system << system.section(QLatin1Char('_'), 0, 0) << QStringLiteral("en_US") << QStringLiteral("en");
    for (const QString &tag : std::as_const(wanted)) {
        const QByteArray name = tag.toUtf8();
        if (!tag.isEmpty() && d->dictExists(d->broker, name.constData())) {
            d->dict = d->requestDict(d->broker, name.constData());
            if (d->dict) {
                d->effective = tag;
                return;
            }
        }
    }
    if (!d->languages.isEmpty()) {
        const QByteArray name = d->languages.first().toUtf8();
        d->dict = d->requestDict(d->broker, name.constData());
        d->effective = d->languages.first();
    }
}

bool Speller::available() const
{
    return d->dict != nullptr;
}

QString Speller::language() const
{
    return d->language;
}

QString Speller::effectiveLanguage() const
{
    return d->effective;
}

void Speller::setLanguage(const QString &tag)
{
    if (tag == d->language) {
        return;
    }
    d->language = tag;
    QSettings().setValue(QStringLiteral("Spelling/Language"), tag);
    openDictionary();
    Q_EMIT wordsChanged();
}

QStringList Speller::languages() const
{
    return d->languages;
}

bool Speller::check(const QString &word)
{
    if (!d->dict) {
        return true;
    }
    const QByteArray utf8 = word.toUtf8();
    return d->check(d->dict, utf8.constData(), utf8.size()) <= 0;
}

QStringList Speller::suggest(const QString &word)
{
    QStringList guesses;
    if (!d->dict) {
        return guesses;
    }
    const QByteArray utf8 = word.toUtf8();
    size_t count = 0;
    char **list = d->suggest(d->dict, utf8.constData(), utf8.size(), &count);
    for (size_t i = 0; list && i < count; ++i) {
        guesses.append(QString::fromUtf8(list[i]));
    }
    if (list) {
        d->freeList(d->dict, list);
    }
    return guesses;
}

void Speller::learn(const QString &word)
{
    if (!d->dict) {
        return;
    }
    const QByteArray utf8 = word.toUtf8();
    d->add(d->dict, utf8.constData(), utf8.size());
    Q_EMIT wordsChanged();
}

void Speller::unlearn(const QString &word)
{
    if (!d->dict) {
        return;
    }
    const QByteArray utf8 = word.toUtf8();
    d->remove(d->dict, utf8.constData(), utf8.size());
    Q_EMIT wordsChanged();
}

bool Speller::learned(const QString &word)
{
    if (!d->dict) {
        return false;
    }
    const QByteArray utf8 = word.toUtf8();
    return d->isAdded(d->dict, utf8.constData(), utf8.size()) > 0;
}

// ---- SpellChecker -------------------------------------------------------------------------

namespace
{
// A paragraph's misspelt words, from its start, kept with the paragraph.
struct SpellingData : public QTextBlockUserData {
    QList<SpellChecker::Mark> marks;
};

// A character a word is made of: letters and marks, and the apostrophe inside "don't".
bool isWordCharacter(QChar c)
{
    return c.isLetterOrNumber() || c.isMark() || c == QLatin1Char('\'') || c == QChar(0x2019);
}

// Whether the run of text without spaces round [start, end) is something other than words:
// an address, a path, a file's name, which is not marked.
bool inNonWord(const QString &text, int start, int end)
{
    int from = start;
    while (from > 0 && !text.at(from - 1).isSpace()) {
        --from;
    }
    int to = end;
    while (to < text.size() && !text.at(to).isSpace()) {
        ++to;
    }
    const QStringView token = QStringView(text).mid(from, to - from);
    if (token.contains(u"://") || token.contains(u'@') || token.contains(u'/') || token.contains(u'\\')
        || token.startsWith(u"www.")) {
        return true;
    }
    // "example.com": a dot between letters.
    for (int i = start - from; i < token.size() - 1; ++i) {
        if (i > 0 && token.at(i) == u'.' && token.at(i - 1).isLetterOrNumber() && token.at(i + 1).isLetterOrNumber()) {
            return true;
        }
    }
    return false;
}
}

SpellChecker::SpellChecker(QObject *parent)
    : QSyntaxHighlighter(parent)
{
    connect(Speller::instance(), &Speller::wordsChanged, this, [this] {
        Q_EMIT languageChanged();
        recheck();
    });
}

void SpellChecker::setQuickDocument(QQuickTextDocument *document)
{
    if (document == m_quickDocument) {
        return;
    }
    if (QTextDocument *old = QSyntaxHighlighter::document()) {
        disconnect(old, nullptr, this, nullptr);
    }
    m_quickDocument = document;
    QTextDocument *doc = document ? document->textDocument() : nullptr;
    setDocument(doc);
    if (doc) {
        connect(doc, &QTextDocument::contentsChange, this, [this](int position, int removed, int added) {
            // Typing or deleting: the word there is not marked while it is being typed.
            if (added != removed || (added == 0 && removed == 0)) {
                m_editAt = position + added;
            }
        });
        // The words are marked where the text is laid out: after it moves, so do they.
        connect(doc->documentLayout(), &QAbstractTextDocumentLayout::update, this, [this] {
            if (!m_marksQueued) {
                m_marksQueued = true;
                QTimer::singleShot(0, this, [this] {
                    m_marksQueued = false;
                    Q_EMIT marksChanged();
                });
            }
        });
    }
    Q_EMIT documentChanged();
}

void SpellChecker::setActive(bool active)
{
    if (active == m_active) {
        return;
    }
    m_active = active;
    recheck();
    Q_EMIT activeChanged();
}

void SpellChecker::setCursorPosition(int position)
{
    if (position == m_cursorPosition) {
        return;
    }
    m_cursorPosition = position;
    // The insertion point left the word typed in: it is checked now.
    if (m_editAt >= 0) {
        QTextDocument *doc = QSyntaxHighlighter::document();
        bool sameWord = doc != nullptr;
        if (doc) {
            const QTextBlock block = doc->findBlock(position);
            if (!block.isValid() || doc->findBlock(m_editAt) != block) {
                sameWord = false;
            } else {
                const QString text = block.text();
                const int from = qMin(position, m_editAt) - block.position();
                const int to = qMax(position, m_editAt) - block.position();
                for (int i = from; i < to && i < text.size(); ++i) {
                    if (i >= 0 && !isWordCharacter(text.at(i))) {
                        sameWord = false;
                        break;
                    }
                }
            }
        }
        if (!sameWord) {
            m_editAt = -1;
        }
    }
    Q_EMIT marksChanged();
}

bool SpellChecker::available() const
{
    return Speller::instance()->available();
}

QString SpellChecker::language() const
{
    return Speller::instance()->language();
}

void SpellChecker::setLanguage(const QString &tag)
{
    Speller::instance()->setLanguage(tag);
}

QVariantList SpellChecker::languages() const
{
    QVariantList all;
    for (const QString &tag : Speller::instance()->languages()) {
        const QLocale locale(tag);
        QString name = QLocale::languageToString(locale.language());
        if (tag.contains(QLatin1Char('_'))) {
            name += QStringLiteral(" (%1)").arg(QLocale::territoryToString(locale.territory()));
        }
        all.append(QVariantMap{{QStringLiteral("tag"), tag}, {QStringLiteral("name"), name}});
    }
    return all;
}

QString SpellChecker::automaticName() const
{
    return QStringLiteral("Automatic by Language");
}

bool SpellChecker::wordIsRight(const QString &given) const
{
    QString word = given;
    // The dictionaries know the typewriter's apostrophe.
    word.replace(QChar(0x2019), QLatin1Char('\''));
    while (word.endsWith(QLatin1Char('\''))) {
        word.chop(1);
    }
    while (word.startsWith(QLatin1Char('\''))) {
        word.remove(0, 1);
    }
    if (word.isEmpty() || m_ignored.contains(given) || m_ignored.contains(word)) {
        return true;
    }
    for (const QChar c : std::as_const(word)) {
        if (c.isDigit()) {
            return true;
        }
    }
    return Speller::instance()->check(word);
}

QList<SpellChecker::Mark> SpellChecker::misspellingsIn(const QString &text, int blockPosition) const
{
    QList<Mark> found;
    if (!Speller::instance()->available() || text.isEmpty()) {
        return found;
    }
    // Links are not words to check.
    QList<Mark> links;
    if (QTextDocument *doc = QSyntaxHighlighter::document()) {
        const QTextBlock block = doc->findBlock(blockPosition);
        for (auto it = block.begin(); !it.atEnd(); ++it) {
            const QTextFragment fragment = it.fragment();
            if (fragment.charFormat().isAnchor()) {
                links.append({fragment.position() - blockPosition, fragment.position() + fragment.length() - blockPosition});
            }
        }
    }
    QTextBoundaryFinder finder(QTextBoundaryFinder::Word, text);
    int start = 0;
    while (finder.toNextBoundary() != -1) {
        const int end = finder.position();
        if ((finder.boundaryReasons() & QTextBoundaryFinder::EndOfItem) && end > start) {
            bool letters = false;
            for (int i = start; i < end; ++i) {
                letters = letters || text.at(i).isLetter();
            }
            bool inLink = false;
            for (const Mark &link : std::as_const(links)) {
                inLink = inLink || (start < link.end && end > link.start);
            }
            if (letters && !inLink && !inNonWord(text, start, end) && !wordIsRight(text.mid(start, end - start))) {
                found.append({start, end});
            }
        }
        start = end;
    }
    return found;
}

void SpellChecker::highlightBlock(const QString &text)
{
    auto *data = static_cast<SpellingData *>(currentBlockUserData());
    if (!data) {
        data = new SpellingData;
        setCurrentBlockUserData(data);
    }
    data->marks = m_active ? misspellingsIn(text, currentBlock().position()) : QList<Mark>();
    if (!m_marksQueued) {
        m_marksQueued = true;
        QTimer::singleShot(0, this, [this] {
            m_marksQueued = false;
            Q_EMIT marksChanged();
        });
    }
}

void SpellChecker::recheck()
{
    if (QSyntaxHighlighter::document()) {
        rehighlight();
    }
    Q_EMIT marksChanged();
}

QList<SpellChecker::Mark> SpellChecker::marks() const
{
    QList<Mark> all;
    QTextDocument *doc = QSyntaxHighlighter::document();
    if (!doc || !m_active) {
        return all;
    }
    for (QTextBlock block = doc->begin(); block.isValid(); block = block.next()) {
        const auto *data = static_cast<SpellingData *>(block.userData());
        if (!data) {
            continue;
        }
        for (const Mark &mark : data->marks) {
            const int start = block.position() + mark.start;
            const int end = block.position() + mark.end;
            // The word being typed.
            if (m_editAt >= 0 && start <= m_cursorPosition && m_cursorPosition <= end && start <= m_editAt && m_editAt <= end) {
                continue;
            }
            all.append({start, end});
        }
    }
    return all;
}

QVariantMap SpellChecker::misspellingAt(int position) const
{
    QTextDocument *doc = QSyntaxHighlighter::document();
    if (!doc) {
        return {};
    }
    const QTextBlock block = doc->findBlock(position);
    if (!block.isValid()) {
        return {};
    }
    const QString text = block.text();
    for (const Mark &mark : misspellingsIn(text, block.position())) {
        if (block.position() + mark.start <= position && position <= block.position() + mark.end) {
            return {{QStringLiteral("start"), block.position() + mark.start},
                    {QStringLiteral("end"), block.position() + mark.end},
                    {QStringLiteral("word"), text.mid(mark.start, mark.end - mark.start)}};
        }
    }
    return {};
}

QVariantMap SpellChecker::nextMisspelling(int from) const
{
    QTextDocument *doc = QSyntaxHighlighter::document();
    if (!doc) {
        return {};
    }
    const QTextBlock first = doc->findBlock(from);
    if (!first.isValid()) {
        return {};
    }
    // From `from` to the end, then from the start back to it.
    QTextBlock block = first;
    bool wrapped = false;
    while (true) {
        const QString text = block.text();
        for (const Mark &mark : misspellingsIn(text, block.position())) {
            const int start = block.position() + mark.start;
            if ((!wrapped && start >= from) || (wrapped && (block != first || start < from))) {
                return {{QStringLiteral("start"), start},
                        {QStringLiteral("end"), block.position() + mark.end},
                        {QStringLiteral("word"), text.mid(mark.start, mark.end - mark.start)}};
            }
        }
        if (wrapped && block == first) {
            return {};
        }
        block = block.next();
        if (!block.isValid()) {
            block = doc->begin();
            wrapped = true;
        }
        if (!wrapped && block == first) {
            return {};
        }
    }
}

QStringList SpellChecker::suggestions(const QString &word) const
{
    QString checked = word;
    checked.replace(QChar(0x2019), QLatin1Char('\''));
    QStringList guesses = Speller::instance()->suggest(checked);
    // In the apostrophe the word was typed with.
    if (word.contains(QChar(0x2019))) {
        for (QString &guess : guesses) {
            guess.replace(QLatin1Char('\''), QChar(0x2019));
        }
    }
    return guesses;
}

bool SpellChecker::isMisspelt(const QString &word) const
{
    return !wordIsRight(word);
}

void SpellChecker::ignore(const QString &word)
{
    m_ignored.insert(word);
    recheck();
}

void SpellChecker::learn(const QString &word)
{
    QString plain = word;
    plain.replace(QChar(0x2019), QLatin1Char('\''));
    Speller::instance()->learn(plain);
}

void SpellChecker::unlearn(const QString &word)
{
    QString plain = word;
    plain.replace(QChar(0x2019), QLatin1Char('\''));
    m_ignored.remove(word);
    Speller::instance()->unlearn(plain);
}

bool SpellChecker::isLearned(const QString &word) const
{
    QString plain = word;
    plain.replace(QChar(0x2019), QLatin1Char('\''));
    return Speller::instance()->learned(plain);
}

// ---- SpellingMarks ------------------------------------------------------------------------

namespace
{
// The marks: round dots 2.5 across, one every 4, just under the baseline.
constexpr qreal dotSize = 2.5;
constexpr qreal dotPeriod = 4;
constexpr qreal dotDrop = 1.5;
}

SpellingMarks::SpellingMarks(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    setAntialiasing(true);
    setAcceptedMouseButtons(Qt::NoButton);
}

void SpellingMarks::setChecker(SpellChecker *checker)
{
    if (checker == m_checker) {
        return;
    }
    if (m_checker) {
        disconnect(m_checker, nullptr, this, nullptr);
    }
    m_checker = checker;
    if (checker) {
        connect(checker, &SpellChecker::marksChanged, this, [this] { update(); });
    }
    update();
    Q_EMIT checkerChanged();
}

void SpellingMarks::setOrigin(const QPointF &origin)
{
    if (origin == m_origin) {
        return;
    }
    m_origin = origin;
    update();
    Q_EMIT originChanged();
}

void SpellingMarks::setColor(const QColor &color)
{
    if (color == m_color) {
        return;
    }
    m_color = color;
    update();
    Q_EMIT colorChanged();
}

void SpellingMarks::paint(QPainter *painter)
{
    if (!m_checker || !m_checker->quickDocument()) {
        return;
    }
    QTextDocument *doc = m_checker->quickDocument()->textDocument();
    if (!doc) {
        return;
    }
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    painter->setBrush(m_color);
    const qreal top = -m_origin.y();
    const qreal bottom = top + height();
    for (const SpellChecker::Mark &mark : m_checker->marks()) {
        const QTextBlock block = doc->findBlock(mark.start);
        const QTextLayout *layout = block.layout();
        if (!layout || !block.isVisible()) {
            continue;
        }
        const QRectF blockRect = doc->documentLayout()->blockBoundingRect(block);
        if (blockRect.bottom() < top || blockRect.top() > bottom) {
            continue;
        }
        // A word broken over lines (longer than a line) is marked on each.
        int at = mark.start - block.position();
        const int end = mark.end - block.position();
        while (at < end) {
            const QTextLine line = layout->lineForTextPosition(at);
            if (!line.isValid()) {
                break;
            }
            const int lineEnd = qMin(end, line.textStart() + line.textLength());
            const qreal x1 = line.cursorToX(at);
            const qreal x2 = line.cursorToX(lineEnd);
            const qreal y = blockRect.top() + line.y() + line.ascent() + dotDrop + m_origin.y();
            const qreal width = qAbs(x2 - x1);
            const int dots = qMax(1, int((width - dotSize) / dotPeriod) + 1);
            const qreal used = (dots - 1) * dotPeriod + dotSize;
            const qreal left = qMin(x1, x2) + blockRect.left() + m_origin.x() + (width - used) / 2;
            for (int i = 0; i < dots; ++i) {
                painter->drawEllipse(QRectF(left + i * dotPeriod, y, dotSize, dotSize));
            }
            if (lineEnd <= at) {
                break;
            }
            at = lineEnd;
        }
    }
}
