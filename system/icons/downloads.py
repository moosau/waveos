#!/usr/bin/env python3
"""Draws the kit's Downloads folder, kit/<set>/downloads.png, from its plain folder.

WaveOS's Downloads folder is its blue folder (folder.png, from apps.py) with a disc on
the front, a shade darker than the folder, and an arrow pointing down cut out of the
disc, so the folder shows through it. The disc is as wide as a third of the folder, a
little under the middle of its front. Drawn four times over and scaled down, for smooth
edges.

    python3 system/icons/downloads.py
"""
import os

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
SCALE = 4

# On the 256-point picture: the folder's front runs from y 67 to 222.
CENTRE = (128, 148)
RADIUS = 44
DISC = (44, 128, 200, 140)


def glyph(size):
    """The disc with the arrow cut out of it, at four times the size."""
    big = size * SCALE
    disc = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(disc)
    cx, cy, r = (CENTRE[0] * SCALE, CENTRE[1] * SCALE, RADIUS * SCALE)
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)

    # The arrow: a stem with round ends and a head of two strokes meeting at its point,
    # as the symbol arrow.down is drawn.
    arrow = Image.new("L", (big, big), 0)
    pen = ImageDraw.Draw(arrow)
    width = round(0.21 * r)
    top, tip = cy - 0.50 * r, cy + 0.48 * r
    wing = 0.40 * r

    def stroke(a, b):
        pen.line((a, b), fill=255, width=width)
        for x, y in (a, b):
            pen.ellipse((x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=255)

    stroke((cx, top), (cx, tip))
    stroke((cx - wing, tip - wing), (cx, tip))
    stroke((cx + wing, tip - wing), (cx, tip))

    cut = Image.new("L", (big, big), 0)
    cut.paste(disc, mask=Image.eval(arrow, lambda v: 255 - v))
    return cut.resize((size, size), Image.LANCZOS)


def main():
    for appearance in ("light", "dark"):
        folder = Image.open(os.path.join(HERE, "kit", appearance, "folder.png")).convert("RGBA")
        mask = glyph(folder.width)
        disc = Image.new("RGBA", folder.size, DISC[:3] + (0,))
        disc.putalpha(mask.point(lambda v: v * DISC[3] // 255))
        out = Image.alpha_composite(folder, disc)
        out.save(os.path.join(HERE, "kit", appearance, "downloads.png"), optimize=True)


if __name__ == "__main__":
    main()
