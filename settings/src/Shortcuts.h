#pragma once

#include <QObject>
#include <QVariantList>

// The keyboard shortcuts that work everywhere, as the desktop's shortcut service keeps
// them for each program that has some: KWin, the shell, Spectacle, ...
class Shortcuts : public QObject
{
    Q_OBJECT
    // [{component, componentName, action, actionName, keys: [text], codes: [int],
    //   defaults: [int], custom: bool}], grouped by program.
    Q_PROPERTY(QVariantList actions READ actions NOTIFY changed)

public:
    explicit Shortcuts(QObject *parent = nullptr);

    QVariantList actions() const;

    // Gives the action this one key combination (0 for none).
    Q_INVOKABLE void assign(const QString &component, const QString &action, int code);
    // Gives the action its shortcuts as they came.
    Q_INVOKABLE void restore(const QString &component, const QString &action);
    // A key combination as WaveOS writes it: ⌃⌥⇧⌘ order, the key's name.
    Q_INVOKABLE QString text(int code) const;
    // From a key press in QML: the key and its modifiers as one code, or 0 for a
    // modifier pressed on its own.
    Q_INVOKABLE int code(int key, int modifiers) const;
    // The action that already has this combination, as "Program: Action", or "".
    Q_INVOKABLE QString holder(int code) const;
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();

private:
    void setKeys(const QString &component, const QString &action, const QList<int> &codes);

    QVariantList m_actions;
};
