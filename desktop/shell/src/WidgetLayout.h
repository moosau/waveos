#pragma once

#include <QObject>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

// Where the widgets on the desktop are, kept from one session to the next in
// ~/.config/waveos/widgets.json: a list of {kind, column, row, size, options} (options: what
// the widget is set to show, such as a clock's time zone), the column counted
// from the screen's right edge and the row down from the menu bar, in the widgets' grid
// (DesktopWidgets.qml), and the size small, medium or large (small where none is
// written). Before the account has ever changed them, `placed` is false and the desktop
// shows the ones WaveOS starts with.
//
// Notification Center keeps its own widgets the same way, in a file of its own: `file`
// names it, in ~/.config/waveos.
class WidgetLayout : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QVariantList widgets READ widgets NOTIFY changed)
    Q_PROPERTY(bool placed READ placed NOTIFY changed)
    Q_PROPERTY(QString file READ file WRITE setFile NOTIFY fileChanged)

public:
    explicit WidgetLayout(QObject *parent = nullptr);

    QVariantList widgets() const;
    bool placed() const;
    QString file() const;
    void setFile(const QString &file);
    // Keeps `widgets` as the layout, and writes it out.
    Q_INVOKABLE void save(const QVariantList &widgets);

Q_SIGNALS:
    void changed();
    void fileChanged();

private:
    QString path() const;
    // Reads the layout kept in `file`, if there is one.
    void load();

    QString m_file = QStringLiteral("widgets.json");
    QVariantList m_widgets;
    bool m_placed = false;
};
