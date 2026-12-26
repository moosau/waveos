#pragma once

#include <QObject>
#include <QStringList>
#include <QtQml/qqmlregistration.h>

// The words Dictionary knows without the network: the system's word list (/usr/share/dict,
// the spelling dictionaries' words, about a hundred thousand of them). It gives the sidebar
// the words that start with what is typed, and the
// words nearest one that is not there ("Did you mean"). It has no definitions: those come
// from Wiktionary, online.
class WordList : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Whether a word list was found.
    Q_PROPERTY(bool available READ available CONSTANT)
    Q_PROPERTY(int count READ count CONSTANT)

public:
    explicit WordList(QObject *parent = nullptr);

    bool available() const;
    int count() const;

    // The words starting with `prefix` (case aside), the word itself first, at most `limit`.
    Q_INVOKABLE QStringList matching(const QString &prefix, int limit) const;
    // How many words start with `prefix`.
    Q_INVOKABLE int countMatching(const QString &prefix) const;
    // Whether the word is in the list.
    Q_INVOKABLE bool contains(const QString &word) const;
    // The words nearest one (by how many letters differ), for a word the list does not have.
    Q_INVOKABLE QStringList nearest(const QString &word, int limit) const;

private:
    // Sorted by their folded form, so that a prefix's words are together.
    QStringList m_words;
    QStringList m_folded;
};
