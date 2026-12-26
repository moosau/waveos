#pragma once

#include <QObject>
#include <QVariantList>

// Input sources: the keyboard layouts typed with, in order, as KWin reads them from
// kxkbrc, and every layout the system knows of to add from.
class Keyboard : public QObject
{
    Q_OBJECT
    // [{layout, variant, name}] in use, the first being the one a session starts with.
    Q_PROPERTY(QVariantList layouts READ layouts NOTIFY changed)
    // [{layout, variant, name}] that can be added, sorted by name.
    Q_PROPERTY(QVariantList available READ available CONSTANT)

public:
    explicit Keyboard(QObject *parent = nullptr);

    QVariantList layouts() const;
    QVariantList available() const;

    Q_INVOKABLE void add(const QString &layout, const QString &variant);
    Q_INVOKABLE void remove(int index);
    // Makes that layout the first, the one typed with when the session starts.
    Q_INVOKABLE void makeFirst(int index);

Q_SIGNALS:
    void changed();

private:
    void read();
    void save();
    QString nameOf(const QString &layout, const QString &variant) const;

    struct Layout {
        QString layout;
        QString variant;
    };
    QList<Layout> m_layouts;
    QVariantList m_available;
    QHash<QString, QString> m_names;
};
