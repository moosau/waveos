#!/usr/bin/env python3
"""Draws the icon of Files, kit/<set>/files.png: WaveOS's own drawing, all of it here.

A folder in WaveOS's blue on the set's tile, white or dark, with a sheet of paper in it.
The top of the folder's front is the wave of WaveOS's mark: one crest on the left and one
trough on the right, as high for its width as the mark's (shared/brand/waveosmark.py,
whose figures it takes). Through the trough the paper shows. Drawn three times over and
scaled down, for smooth edges.

    python3 system/icons/files.py

Needs python3-pil.
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "shared", "brand"))
import waveosmark  # noqa: E402

SIDE = 824
SCALE = 3
BIG = SIDE * SCALE
# Everything below is measured on a tile 1024 across.
UNIT = BIG / 1024

# The tile's corners, as waveos-app-icons rounds the tiles it makes.
CORNER = 0.225 * 1024
# The folder: its sides, the top of its tab, how far the rest of its back is under that,
# how wide the tab is, its bottom, and the roundness of its bottom corners.
LEFT, RIGHT, TOP, DROP, TAB, BOTTOM, ROUND = 126, 898, 204, 82, 272, 830, 64
# The middle of the wave, which is the top of the front.
LEVEL = 490
PAPER = (184, 340, 840, 720)

# Each set's tile (top, bottom), the line round its edge, and the folder's shadow on it.
SETS = {
    "light": {"tile": ("#ffffff", "#e4e8ef"), "edge": ("#000000", 0.07), "shadow": ("#1c4f8f", 0.30)},
    "dark": {"tile": ("#3a3a3e", "#19191b"), "edge": ("#ffffff", 0.16), "shadow": ("#000000", 0.50)},
}
BACK = ("#1f78e2", "#0f51ba")
SHEET = ("#ffffff", "#d6e5f7")
FRONT = ("#5cc3ff", "#1c7df0")
BACK_LIGHT, FRONT_LIGHT, SHADE = "#8cc4ff", "#d4f0ff", "#062a66"


def colour(code):
    return tuple(int(code[at:at + 2], 16) for at in (1, 3, 5))


def gradient(colours, top, bottom):
    """The first colour at `top` to the second at `bottom`, over the whole picture."""
    first, last = map(colour, colours)
    column = Image.new("RGB", (1, BIG))
    for y in range(BIG):
        share = max(0, min(1, (y / UNIT - top) / (bottom - top)))
        column.putpixel((0, y), tuple(round(a + (b - a) * share) for a, b in zip(first, last)))
    return column.resize((BIG, BIG))


# Shapes are masks: white where the shape is.

def polygon(points):
    mask = Image.new("L", (BIG, BIG), 0)
    ImageDraw.Draw(mask).polygon([(x * UNIT, y * UNIT) for x, y in points], fill=255)
    return mask


def rectangle(left, top, right, bottom, radius):
    mask = Image.new("L", (BIG, BIG), 0)
    box = [left * UNIT, top * UNIT, right * UNIT - 1, bottom * UNIT - 1]
    ImageDraw.Draw(mask).rounded_rectangle(box, radius * UNIT, fill=255)
    return mask


def blurred(mask, radius):
    return mask.filter(ImageFilter.GaussianBlur(radius * UNIT))


def rounded(mask, radius):
    """The shape with every corner of it made round."""
    return blurred(mask, radius).point(lambda value: max(0, min(255, (value - 128) * 12 + 128)))


def lowered(mask, distance):
    moved = Image.new("L", (BIG, BIG), 0)
    moved.paste(mask, (0, round(distance * UNIT)))
    return moved


def paint(picture, code, mask, share):
    picture.paste(colour(code), (0, 0, BIG, BIG), mask.point(lambda value: round(value * share)))


def lit(picture, mask, width, code, share):
    """A line of light along the edges of the shape that face up."""
    paint(picture, code, ImageChops.subtract(mask, lowered(mask, width)), share)


def below_wave():
    """What is under the mark's wave, drawn from side to side of the folder."""
    width = RIGHT - LEFT
    half = math.sqrt(1 - waveosmark.WATER_LEVEL ** 2)
    height = waveosmark.WAVE_HEIGHT / (2 * half) * width
    steps = 4 * waveosmark.STEPS
    wave = [(LEFT + width * step / steps, LEVEL - height * math.sin(2 * math.pi * step / steps))
            for step in range(steps + 1)]
    return polygon(wave + [(RIGHT, BOTTOM), (LEFT, BOTTOM)])


def draw(look):
    body = rectangle(LEFT, 0, RIGHT, BOTTOM, ROUND)
    slope = DROP * 1.1
    back = ImageChops.multiply(body, rounded(polygon([
        (LEFT, TOP), (LEFT + TAB, TOP), (LEFT + TAB + slope, TOP + DROP), (RIGHT, TOP + DROP),
        (RIGHT, 1000), (LEFT, 1000)]), 24))
    paper = rectangle(*PAPER, 32)
    front = ImageChops.multiply(body, rounded(below_wave(), 14))
    # The rounding above also rounds the front's bottom; there it is the folder's own.
    lower = rectangle(LEFT, 640, RIGHT, BOTTOM, 0)
    crest = ImageChops.subtract(front, lower)
    front = ImageChops.lighter(front, ImageChops.multiply(body, lower))

    picture = gradient(look["tile"], 0, 1024)
    paint(picture, look["shadow"][0], blurred(lowered(back, 18), 22), look["shadow"][1])
    picture.paste(gradient(BACK, TOP, 620), (0, 0), back)
    lit(picture, back, 6, BACK_LIGHT, 0.7)
    paint(picture, SHADE, ImageChops.multiply(blurred(lowered(paper, -4), 10), back), 0.35)
    picture.paste(gradient(SHEET, PAPER[1], 580), (0, 0), paper)
    paint(picture, SHADE, ImageChops.multiply(blurred(lowered(front, -8), 13), back), 0.36)
    picture.paste(gradient(FRONT, 410, BOTTOM), (0, 0), front)
    # Only the wave is lit, not the join lower down.
    lit(picture, ImageChops.multiply(crest, rectangle(LEFT, 0, RIGHT, 600, 0)), 7, FRONT_LIGHT, 0.85)

    tile = rectangle(0, 0, 1024, 1024, CORNER)
    inside = rectangle(3, 3, 1021, 1021, CORNER - 3)
    paint(picture, look["edge"][0], ImageChops.subtract(tile, inside), look["edge"][1])
    picture.putalpha(tile)
    return picture.resize((SIDE, SIDE), Image.LANCZOS)


def main():
    for name, look in SETS.items():
        draw(look).save(os.path.join(HERE, "kit", name, "files.png"), optimize=True)


if __name__ == "__main__":
    main()
