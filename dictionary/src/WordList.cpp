#include "WordList.h"

#include <QFile>
#include <QSet>

#include <algorithm>
#include <numeric>
#include <vector>

namespace
{
// The word lists, the one the system chose first (/usr/share/dict/words is a link to it).
const char *const lists[] = {"/usr/share/dict/words", "/usr/share/dict/american-english", "/usr/share/dict/british-english"};

QString fold(const QString &word)
{
    return word.toCaseFolded();
}

// How many letters have to change to make one word the other (Levenshtein), giving up
// beyond `most`.
int distance(const QString &a, const QString &b, int most)
{
    if (std::abs(int(a.size()) - int(b.size())) > most) {
        return most + 1;
    }
    std::vector<int> row(b.size() + 1);
    std::iota(row.begin(), row.end(), 0);
    for (int i = 1; i <= a.size(); ++i) {
        int previous = row[0];
        row[0] = i;
        int best = row[0];
        for (int j = 1; j <= b.size(); ++j) {
            const int kept = row[j];
            row[j] = std::min({row[j] + 1, row[j - 1] + 1, previous + (a[i - 1] == b[j - 1] ? 0 : 1)});
            previous = kept;
            best = std::min(best, row[j]);
        }
        if (best > most) {
            return most + 1;
        }
    }
    return row[b.size()];
}
}

WordList::WordList(QObject *parent)
    : QObject(parent)
{
    for (const char *path : lists) {
        QFile file(QString::fromLatin1(path));
        if (!file.open(QIODevice::ReadOnly)) {
            continue;
        }
        QSet<QString> seen;
        QList<QPair<QString, QString>> words;
        while (!file.atEnd()) {
            const QString word = QString::fromUtf8(file.readLine()).trimmed();
            // Possessives ("computer's") are the same entry.
            if (word.isEmpty() || word.endsWith(QLatin1String("'s"))) {
                continue;
            }
            if (!seen.contains(word)) {
                seen.insert(word);
                words.append({fold(word), word});
            }
        }
        std::sort(words.begin(), words.end(), [](const auto &x, const auto &y) {
            return x.first != y.first ? x.first < y.first : x.second > y.second;
        });
        for (const auto &w : std::as_const(words)) {
            m_folded.append(w.first);
            m_words.append(w.second);
        }
        break;
    }
}

bool WordList::available() const
{
    return !m_words.isEmpty();
}

int WordList::count() const
{
    return int(m_words.size());
}

QStringList WordList::matching(const QString &prefix, int limit) const
{
    QStringList found;
    const QString wanted = fold(prefix.trimmed());
    if (wanted.isEmpty()) {
        return found;
    }
    auto it = std::lower_bound(m_folded.cbegin(), m_folded.cend(), wanted);
    for (; it != m_folded.cend() && it->startsWith(wanted) && found.size() < limit; ++it) {
        const QString word = m_words.at(int(it - m_folded.cbegin()));
        // "Computer" and "computer" are one entry: the lower-case one.
        if (!found.isEmpty() && fold(found.constLast()) == *it) {
            continue;
        }
        found.append(word);
    }
    return found;
}

int WordList::countMatching(const QString &prefix) const
{
    const QString wanted = fold(prefix.trimmed());
    if (wanted.isEmpty()) {
        return 0;
    }
    auto from = std::lower_bound(m_folded.cbegin(), m_folded.cend(), wanted);
    int n = 0;
    QString last;
    for (auto it = from; it != m_folded.cend() && it->startsWith(wanted); ++it) {
        if (*it != last) {
            ++n;
            last = *it;
        }
    }
    return n;
}

bool WordList::contains(const QString &word) const
{
    const QString wanted = fold(word.trimmed());
    return std::binary_search(m_folded.cbegin(), m_folded.cend(), wanted);
}

QStringList WordList::nearest(const QString &word, int limit) const
{
    const QString wanted = fold(word.trimmed());
    if (wanted.size() < 2) {
        return {};
    }
    const int most = wanted.size() <= 4 ? 1 : 2;
    QList<QPair<int, QString>> close;
    QString last;
    for (int i = 0; i < m_folded.size(); ++i) {
        const QString &candidate = m_folded.at(i);
        if (candidate == last) {
            continue;
        }
        last = candidate;
        const int d = distance(wanted, candidate, most);
        if (d <= most) {
            close.append({d, m_words.at(i)});
        }
    }
    std::stable_sort(close.begin(), close.end(), [](const auto &a, const auto &b) {
        return a.first < b.first;
    });
    QStringList result;
    for (const auto &c : std::as_const(close)) {
        if (result.size() >= limit) {
            break;
        }
        result.append(c.second);
    }
    return result;
}
