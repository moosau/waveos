#pragma once

#include <QObject>
#include <QVariantList>

// The keyboard layouts KWin types with, and which one is in use, for the menu bar's
// input menu. Settings → Keyboard chooses them; this switches between them.
class InputSources : public QObject
{
    Q_OBJECT
    // [{label: "DE", name: "German"}], in the order they are switched through.
    Q_PROPERTY(QVariantList sources READ sources NOTIFY changed)
    Q_PROPERTY(int current READ current NOTIFY changed)

public:
    explicit InputSources(QObject *parent = nullptr);

    QVariantList sources() const;
    int current() const;

    Q_INVOKABLE void select(int index);

Q_SIGNALS:
    void changed();

private Q_SLOTS:
    void read();
    void layoutChanged(uint index);

private:
    quint64 m_listRequest = 0;
    quint64 m_indexRequest = 0;
    QVariantList m_sources;
    int m_current = 0;
};
