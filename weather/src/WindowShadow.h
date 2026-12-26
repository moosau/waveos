#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickWindow>
#include <QtQml/qqmlregistration.h>

class KWindowShadow;

// The soft shadow under a window that draws its own frame, and the dark hairline around
// it (the same as Settings' own, settings/src/WindowShadow). The window manager paints both, from a picture made here to the window's corner
// radius; the sizes are the design system's window shadow (Tokens.windowShadow). They are
// counted as the frame of every other window counts them (Look::Shadow and Scheme::outline
// in shared/window/look.h).
class WindowShadow : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickWindow *window MEMBER m_window NOTIFY changed)
    Q_PROPERTY(bool shown MEMBER m_shown NOTIFY changed)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    Q_PROPERTY(qreal blur MEMBER m_blur NOTIFY changed)
    Q_PROPERTY(qreal offset MEMBER m_offset NOTIFY changed)
    Q_PROPERTY(qreal strength MEMBER m_strength NOTIFY changed)
    // How dark the hairline is, from 0 to 1; 0 for none.
    Q_PROPERTY(qreal edge MEMBER m_edge NOTIFY changed)

public:
    explicit WindowShadow(QObject *parent = nullptr);

Q_SIGNALS:
    void changed();

private:
    void rebuild();

    QPointer<QQuickWindow> m_window;
    QPointer<QQuickWindow> m_watched;
    bool m_shown = true;
    qreal m_radius = 0;
    qreal m_blur = 0;
    qreal m_offset = 0;
    qreal m_strength = 0;
    // A light window's; a dark one's is 0.8.
    qreal m_edge = 0.2;
    KWindowShadow *m_shadow = nullptr;
};
