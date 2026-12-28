#pragma once

#include "look.h"

#include <QRectF>

class QPainter;

// The three round buttons of a window, drawn here once for everything that shows them:
// the frame the window manager puts around ordinary windows, and the windows of WaveOS's own
// programs that draw their frame themselves.
namespace WaveOS
{
enum class WindowButton {
    Close,
    Minimize,
    Zoom,
};

struct WindowButtonState {
    // Coloured: its window is in use, or the pointer is over the three buttons.
    bool lit = false;
    // The pointer is over the three buttons, on this one or on another: each then shows
    // its sign.
    bool hovered = false;
    bool pressed = false;
};

void paintWindowButton(QPainter *painter, const QRectF &area, WindowButton button, const WindowButtonState &state, const Look::Scheme &scheme);
}
