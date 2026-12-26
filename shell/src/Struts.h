#pragma once

#include <QDBusServiceWatcher>
#include <QHash>
#include <QObject>
#include <QRect>
#include <QString>

// Tells Plasma's desktop which part of a screen is free of the shell. Plasma keeps the
// desktop's icons in the part of the screen its own panels leave; it knows nothing of
// the menu bar, which is the shell's, and put icons under it. Its StrutManager takes the
// free part from another program over D-Bus, for as long as that program is running; it
// is told again whenever Plasma starts.
class Struts : public QObject
{
    Q_OBJECT

public:
    explicit Struts(QObject *parent = nullptr);

    // The part of the screen named (its connector, "Virtual-1") that the desktop may use,
    // in the desktop's coordinates.
    Q_INVOKABLE void keepFree(const QString &screenName, const QRect &area);

private:
    void tell(const QString &screenName, const QRect &area) const;

    QDBusServiceWatcher m_plasma;
    QHash<QString, QRect> m_free;
};
