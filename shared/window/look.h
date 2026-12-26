// How a WaveOS window looks. The numbers and colours were first read off the "Windows" page of
// the community design kit in Figma, then checked against measured reference windows to the
// pixel: where the two differed the measurements won. This is the one place to change them.
#pragma once

#include <QColor>

namespace Look
{
// Lengths, in logical pixels.
// A window with only a title bar. (One with a toolbar or a sidebar under its buttons has
// 26; none of those is drawn from here.)
inline constexpr qreal cornerRadius = 16;
// An alert has no title bar, and rounder corners than a window.
inline constexpr qreal alertCornerRadius = 20;
inline constexpr qreal buttonSize = 14;
inline constexpr qreal buttonSpacing = 9;
// The ring around a button, a deeper shade of its own colour.
inline constexpr qreal buttonBorderWidth = 0.5;
// Space around the buttons, which also sets the height of the title bar: 32, the last
// pixel of it being the line under the bar.
inline constexpr qreal titleBarPadding = 9;
inline constexpr qreal titleBarHeight = buttonSize + 2 * titleBarPadding;
// From the last button to the title.
inline constexpr qreal titleGap = 15;
inline constexpr int titlePixelSize = 13;
inline constexpr qreal separatorWidth = 1;
// The dark hairline around a window, just outside it. It is one pixel of the screen
// whatever the screen's scale, so this is a number of screen pixels.
inline constexpr qreal outlineWidth = 1;
// How far outside the window its edges can be grabbed to resize it.
inline constexpr qreal resizeMargin = 8;

// A button with its ring, which is drawn over the edge of the fill.
struct Button {
    QColor fill;
    QColor ring;
};
// The buttons of the window in use: the colours WaveOS's own windows draw them in
// (windowControlClose and the rest in shared/design/Palette.qml), so a KDE app's buttons are
// the same as theirs.
inline const Button closeButton{QColor(0xfe, 0x50, 0x54), QColor(0xe4, 0x25, 0x2c)};
inline const Button minimizeButton{QColor(0xf9, 0xbf, 0x00), QColor(0xf0, 0xb3, 0x00)};
inline const Button zoomButton{QColor(0x2e, 0xbe, 0x4e), QColor(0x09, 0xaa, 0x33)};
// The signs drawn in the buttons while the pointer is over any of the three: each comes
// out as its button's colour at half its brightness.
inline const QColor buttonGlyph(0, 0, 0, 128);
// How much darker a button is while it is held down, as QColor::darker() counts.
inline constexpr int pressedButtonDarkness = 125;
// The signs, measured from the middle of a button. The cross and the dash are lines with
// round ends; the third sign is a square cut in two along one diagonal.
inline constexpr qreal glyphLineWidth = 2;
inline constexpr qreal crossReach = 2.6;
inline constexpr qreal dashReach = 3;
inline constexpr qreal zoomSquareReach = 3.2;
inline constexpr qreal zoomCutWidth = 1.6;

// A soft shadow: how far it spreads (as a design tool counts blur: twice the deviation of
// the Gaussian), how far below the window it falls, how dark it is.
struct Shadow {
    qreal blur;
    qreal offset;
    qreal opacity;
};
// What differs between a dark window and a light one.
struct Scheme {
    // The line under the title bar.
    QColor separator;
    // The title of the window in use, and of any other window.
    QColor title;
    QColor idleTitle;
    // The buttons of a window that is not in use: an opaque grey ringed a shade off it
    // (windowControlInactive and windowControlInactiveRim).
    Button idleButton;
    // The hairline around the window.
    QColor outline;
    // The light caught by the top edge of a dark window; none on a light one.
    QColor topRim;
    Shadow activeShadow;
    Shadow inactiveShadow;
};

// WaveOS casts the same shadow under a dark window as under a light one.
inline constexpr Shadow keyShadow{40, 18, 0.40};
inline constexpr Shadow restingShadow{28, 16, 0.24};

inline const Scheme dark{
    QColor(255, 255, 255, 26),
    QColor(255, 255, 255, 166),
    QColor(255, 255, 255, 65),
    {QColor(0x4f, 0x51, 0x53), QColor(0x5a, 0x5c, 0x5d)},
    QColor(0, 0, 0, 204),
    QColor(255, 255, 255, 76),
    keyShadow,
    restingShadow,
};

// The titles were read off a screen recording (Terminal's, in use: #444 on white;
// Files's, not in use: #aaa on white), and are darker than the screenshots gave.
inline const Scheme light{
    QColor(0, 0, 0, 25),
    QColor(0, 0, 0, 186),
    QColor(0, 0, 0, 84),
    {QColor(0xdc, 0xdc, 0xdc), QColor(0xd2, 0xd2, 0xd2)},
    QColor(0, 0, 0, 51),
    QColor(0, 0, 0, 0),
    keyShadow,
    restingShadow,
};
}
