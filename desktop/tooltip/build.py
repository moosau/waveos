#!/usr/bin/env python3
"""Draws the background Plasma puts behind a tooltip: a capsule of glass, as the label
over an icon in WaveOS's Dock is, with no arrow.

Plasma stretches the background out of nine pieces (four corners, four edges, a centre),
with the same nine again as the mask of what is blurred behind it and as the shadow
around it, and reads the space to leave around the text from four more. This writes
tooltip.svgz, which ../install.sh puts in place of the one in the default Plasma style.

The shape is decided by the numbers below. Run this after changing them.
"""

import gzip
from pathlib import Path

# Corner radius. A tooltip of one line, which is what the dock's labels are, is 37 high
# (the text's line and the 8 Plasma leaves above and below it), so this rounds its two
# ends fully; a taller tooltip is a card with these corners.
RADIUS = 18
# How solid the glass is. What is behind it is blurred by KWin, to the shape of the mask
# drawn below; this is solid enough to read on where there is no blur.
FILL_OPACITY = 0.72
# Space added around what Plasma already leaves around the text of a tooltip (8 pixels on
# every side). A line of text has room above and below its letters that it does not have
# beside them, so the same space all round takes less here above and below than at the
# sides.
MARGIN_SIDE = 4
MARGIN_TOP = 0
MARGIN_BOTTOM = 0
# How far the shadow reaches, and how dark it starts.
SHADOW_REACH = 14
SHADOW_OPACITY = 0.22
# The line just inside the edge, in the colour of the text, that sets the card off.
RIM_OPACITY = 0.14

# Length of the stretched pieces. Any value works; they are scaled to fit.
EDGE = 24
GAP = 8

STYLE = (
    '<style id="current-color-scheme" type="text/css">'
    ".ColorScheme-Text{color:#232629;}.ColorScheme-Background{color:#eff0f1;}"
    "</style>"
)


def placed(element_id, x, y, body, flip_x=False, flip_y=False, width=0, height=0):
    """One piece at (x, y); mirrored pieces are the same drawing flipped in place."""
    transform = f"translate({x + (width if flip_x else 0)},{y + (height if flip_y else 0)})"
    if flip_x or flip_y:
        transform += f" scale({-1 if flip_x else 1},{-1 if flip_y else 1})"
    return f'<g id="{element_id}" transform="{transform}">{body}</g>'


def nine(prefix, x, y, corner, edge_h, edge_v, centre, corner_size, edge_depth):
    """Lays out corners, edges and centre the way Plasma looks them up by name."""
    c, d, e = corner_size, edge_depth, EDGE
    far = c + e
    return "".join([
        placed(f"{prefix}topleft", x, y, corner),
        placed(f"{prefix}topright", x + far, y, corner, flip_x=True, width=c),
        placed(f"{prefix}bottomleft", x, y + far, corner, flip_y=True, height=c),
        placed(f"{prefix}bottomright", x + far, y + far, corner, flip_x=True, flip_y=True, width=c, height=c),
        placed(f"{prefix}top", x + c, y, edge_h),
        placed(f"{prefix}bottom", x + c, y + far + c - d, edge_h, flip_y=True, height=d),
        placed(f"{prefix}left", x, y + c, edge_v),
        placed(f"{prefix}right", x + far + c - d, y + c, edge_v, flip_x=True, width=d),
        placed(f"{prefix}center", x + c, y + c, centre),
    ])


def card(prefix, x, y, paint, rim):
    """The card: filled pieces, with a one-pixel rim of filled shapes along the edge.

    Never strokes: a stroke reaches half its width outside the piece it belongs to, and a
    stretched edge then shows that half pixel as a gap.
    """
    r, e = RADIUS, EDGE
    rim_paint = f'class="ColorScheme-Text" fill="currentColor" fill-opacity="{rim}"'
    corner = f'<path d="M{r} 0A{r} {r} 0 0 0 0 {r}L{r} {r}Z" {paint}/>'
    edge_h = f'<rect width="{e}" height="{r}" {paint}/>'
    edge_v = f'<rect width="{r}" height="{e}" {paint}/>'
    if rim:
        corner += f'<path d="M{r} 0A{r} {r} 0 0 0 0 {r}H1A{r - 1} {r - 1} 0 0 1 {r} 1Z" {rim_paint}/>'
        edge_h += f'<rect width="{e}" height="1" {rim_paint}/>'
        edge_v += f'<rect width="1" height="{e}" {rim_paint}/>'
    centre = f'<rect width="{e}" height="{e}" {paint}/>'
    return nine(prefix, x, y, corner, edge_h, edge_v, centre, r, r)


def shadow(x, y):
    """A soft shadow hugging the outline of the card, and nothing under the card itself."""
    reach, e = SHADOW_REACH, EDGE
    size = RADIUS + reach
    start = RADIUS / size
    defs = (
        f'<radialGradient id="shadow-corner-fade" gradientUnits="userSpaceOnUse" cx="{size}" cy="{size}" r="{size}">'
        f'<stop offset="{start - 0.001:.4f}" stop-opacity="0"/>'
        f'<stop offset="{start:.4f}" stop-opacity="{SHADOW_OPACITY}"/>'
        '<stop offset="1" stop-opacity="0"/></radialGradient>'
        f'<linearGradient id="shadow-edge-fade-h" gradientUnits="userSpaceOnUse" x1="0" y1="{reach}" x2="0" y2="0">'
        f'<stop offset="0" stop-opacity="{SHADOW_OPACITY}"/><stop offset="1" stop-opacity="0"/></linearGradient>'
        f'<linearGradient id="shadow-edge-fade-v" gradientUnits="userSpaceOnUse" x1="{reach}" y1="0" x2="0" y2="0">'
        f'<stop offset="0" stop-opacity="{SHADOW_OPACITY}"/><stop offset="1" stop-opacity="0"/></linearGradient>'
    )
    corner = f'<rect width="{size}" height="{size}" fill="url(#shadow-corner-fade)"/>'
    edge_h = f'<rect width="{e}" height="{reach}" fill="url(#shadow-edge-fade-h)"/>'
    edge_v = f'<rect width="{reach}" height="{e}" fill="url(#shadow-edge-fade-v)"/>'
    centre = f'<rect width="{e}" height="{e}" fill="none"/>'
    return defs, nine("shadow-", x, y, corner, edge_h, edge_v, centre, size, reach)


def hints(prefix, x, y, top, bottom, side):
    """Rectangles Plasma only measures: their thickness is a margin."""
    marker = 'fill="#ff00ff"'
    return (
        f'<rect id="{prefix}hint-top-margin" x="{x}" y="{y}" width="4" height="{max(top, 0.01)}" {marker}/>'
        f'<rect id="{prefix}hint-bottom-margin" x="{x + 6}" y="{y}" width="4" height="{max(bottom, 0.01)}" {marker}/>'
        f'<rect id="{prefix}hint-left-margin" x="{x + 12}" y="{y}" width="{max(side, 0.01)}" height="4" {marker}/>'
        f'<rect id="{prefix}hint-right-margin" x="{x + 12}" y="{y + 6}" width="{max(side, 0.01)}" height="4" {marker}/>'
    )


def document():
    card_size = 2 * RADIUS + EDGE
    shadow_size = 2 * (RADIUS + SHADOW_REACH) + EDGE
    mask_x = card_size + GAP
    shadow_x = mask_x + card_size + GAP
    hints_y = shadow_size + GAP
    width = shadow_x + shadow_size
    height = hints_y + 2 * (SHADOW_REACH + GAP)

    paint = f'class="ColorScheme-Background" fill="currentColor" fill-opacity="{FILL_OPACITY}"'
    shadow_defs, shadow_pieces = shadow(shadow_x, 0)
    return "".join([
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        f"<defs>{STYLE}{shadow_defs}</defs>",
        card("", 0, 0, paint, RIM_OPACITY),
        card("mask-", mask_x, 0, 'fill="#000000"', 0),
        shadow_pieces,
        hints("", 0, hints_y, MARGIN_TOP, MARGIN_BOTTOM, MARGIN_SIDE),
        hints("shadow-", 60, hints_y, SHADOW_REACH, SHADOW_REACH, SHADOW_REACH),
        # Stretch the edges instead of repeating them: repeats of a piece show seams.
        f'<rect id="hint-stretch-borders" x="120" y="{hints_y}" width="5" height="5" fill="#ff6600"/>',
        "</svg>",
    ])


def main():
    target = Path(__file__).with_name("tooltip.svgz")
    # A fixed timestamp, so rebuilding without changes gives an identical file.
    with gzip.GzipFile(target, "wb", mtime=0) as out:
        out.write(document().encode())


if __name__ == "__main__":
    main()
