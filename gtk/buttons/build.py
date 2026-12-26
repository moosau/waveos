#!/usr/bin/env python3
"""Writes the signs shown in the window buttons under the pointer, as pictures for GTK.

GTK apps that draw their own title bar take the signs in their buttons from the icon set,
where they are not the ones WaveOS draws. These are WaveOS's: the same cross, dash and square
cut in two, to the same measures, as paintGlyph() in shared/window/buttons.cpp draws on
every other window. Change them there and here together.

The pictures are committed, so this only runs to change them.
"""

from math import sqrt
from pathlib import Path

# From shared/window/look.h: buttonSize, glyphLineWidth, crossReach, dashReach,
# zoomSquareReach, zoomCutWidth, and the darkness of buttonGlyph.
SIZE = 14
LINE = 2
CROSS_REACH = 2.6
DASH_REACH = 3
SQUARE_REACH = 3.2
CUT = 1.6
INK = "rgb(0,0,0)"
INK_OPACITY = 128 / 255

CENTRE = SIZE / 2


def point(dx, dy):
    return f"{CENTRE + dx:.3f} {CENTRE + dy:.3f}"


def lines(*ends):
    """Lines with round ends, as one shape: where two cross the ink is no darker."""
    path = " ".join(f"M{point(x1, y1)} L{point(x2, y2)}" for x1, y1, x2, y2 in ends)
    return (
        f'<path d="{path}" stroke="{INK}" stroke-opacity="{INK_OPACITY:.3f}" stroke-width="{LINE}"'
        ' stroke-linecap="round" fill="none"/>'
    )


def triangles():
    """A square cut in two from its bottom left corner to its top right one."""
    reach = SQUARE_REACH
    side = 2 * reach - CUT / sqrt(2)
    first = f"M{point(-reach, -reach)} L{point(-reach + side, -reach)} L{point(-reach, -reach + side)} Z"
    second = f"M{point(reach, reach)} L{point(reach - side, reach)} L{point(reach, reach - side)} Z"
    return f'<path d="{first} {second}" fill="{INK}" fill-opacity="{INK_OPACITY:.3f}"/>'


SIGNS = {
    "close": lines((-CROSS_REACH, -CROSS_REACH, CROSS_REACH, CROSS_REACH), (-CROSS_REACH, CROSS_REACH, CROSS_REACH, -CROSS_REACH)),
    "minimize": lines((-DASH_REACH, 0, DASH_REACH, 0)),
    "zoom": triangles(),
}


def main():
    here = Path(__file__).resolve().parent
    for name, sign in SIGNS.items():
        picture = (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 {SIZE} {SIZE}">'
            + sign
            + "</svg>\n"
        )
        # As bytes, so that the line ends as it does here on any system.
        (here / f"{name}.svg").write_bytes(picture.encode("utf-8"))


if __name__ == "__main__":
    main()
