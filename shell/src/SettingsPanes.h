#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Settings' panes, for Search to find by name and open, as the design reference's finds System
// Settings' panes: Settings writes their list as it is installed
// (/usr/share/waveos/settings-panes.json, from its own list of them), and a pane is found
// by the words of its title or by what people call what it sets ("dark mode" finds
// Appearance, "volume" Sound).
class SettingsPanes : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit SettingsPanes(QObject *parent = nullptr);

    // The panes `text` could mean, the likeliest first: [{title, icon, color, under}].
    Q_INVOKABLE QVariantList matching(const QString &text);
    // Opens Settings at the pane of that title.
    Q_INVOKABLE void open(const QString &title) const;

private:
    void read();

    QVariantList m_panes;
    bool m_read = false;
};
