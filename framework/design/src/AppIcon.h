#pragma once

#include <QIcon>
#include <QQuickPaintedItem>
#include <QtQml/qqmlregistration.h>

// An icon from the icon theme, drawn at the item's size: by default the program's own
// (its window icon, or else the icon its desktop file names), as WaveOS shows on every
// alert. Alert draws it when it is given no picture of its own.
class AppIcon : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    // An icon of the theme by its name, or a file; empty for the program's own.
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY nameChanged)
    // Whether there is anything to draw.
    Q_PROPERTY(bool valid READ valid NOTIFY validChanged)

public:
    explicit AppIcon(QQuickItem *parent = nullptr);

    QString name() const;
    void setName(const QString &name);
    bool valid() const;

    void paint(QPainter *painter) override;

    // The program's own icon: its window icon, or the one its desktop file names.
    static QIcon programIcon();

Q_SIGNALS:
    void nameChanged();
    void validChanged();

private:
    void resolve();

    QString m_name;
    QIcon m_icon;
};
