"""WaveOS's mark, "Wave": a ring, and inside it the water rising to a wave.

The shape is worked out here once and drawn by everything that makes a picture of the
mark (the start-up screen, the session splash, the installer). The menu bar and the
shell's dialogs draw the same shape in QML (shared/brand/WaveOSMark.qml), from the same
figures; mark.svg beside this file is the same again, for anything else, and is written
by this file (python3 waveosmark.py mark.svg).

In a square of side 1, centred:
  - the ring's outside is the whole square; its line is LINE thick;
  - the water fills the inside of the ring below a line at WATER_LEVEL (as a share of
    the inside's radius, down from the middle), which rises into one crest on the left
    and falls into one trough on the right, WAVE_HEIGHT high (same share).

The ring and the water are one shape: the disc of the ring's outside, with the air, the
part of the inside above the wave, cut out of it. Drawn as two shapes, a ring and the
water inside it, the two edges that meet along the bottom of the inside were each only
partly covered where they cross a pixel, and what was left between them showed as a faint
grey arc on black.

    import waveosmark; waveosmark.draw(256).save("mark.png")

Needs python3-pil.
"""

import math
import sys

STEPS = 96  # points along the wave and the top of the inside, for a smooth edge at any size
LINE = 0.12
WATER_LEVEL = 0.15
WAVE_HEIGHT = 0.2


def outside(side, steps=4 * STEPS):
    """The ring's outside, a circle filling the square, as points."""
    centre = radius = side / 2
    return [(centre + radius * math.cos(2 * math.pi * step / steps),
             centre + radius * math.sin(2 * math.pi * step / steps)) for step in range(steps)]


def air(side, line=LINE):
    """The outline of the inside of the ring above the water, as points in a square of
    the given side: along the wave left to right, then back over the top of the inside."""
    centre = side / 2
    inside = side / 2 - side * line
    level = centre + WATER_LEVEL * inside
    height = WAVE_HEIGHT * inside
    half = math.sqrt(inside * inside - (level - centre) ** 2)
    left, right = centre - half, centre + half
    points = []
    for step in range(STEPS + 1):
        x = left + (right - left) * step / STEPS
        points.append((x, level - height * math.sin(2 * math.pi * step / STEPS)))
    # From where the wave meets the ring on the right, up over the top to where it meets
    # it on the left (angles measured downwards, as the picture's y runs).
    start = math.atan2(level - centre, right - centre)
    end = math.atan2(level - centre, left - centre) - 2 * math.pi
    for step in range(1, 2 * STEPS):
        angle = start + (end - start) * step / (2 * STEPS)
        points.append((centre + inside * math.cos(angle), centre + inside * math.sin(angle)))
    return points


def draw(side, ink=(255, 255, 255, 255), line=LINE, oversample=8):
    """The mark in one colour on nothing, side pixels square."""
    from PIL import Image, ImageDraw

    big = side * oversample
    shape = Image.new("L", (big, big), 0)
    pen = ImageDraw.Draw(shape)
    pen.polygon(outside(big), fill=255)
    pen.polygon(air(big, line), fill=0)
    coverage = shape.resize((side, side), Image.LANCZOS)
    picture = Image.new("RGBA", (side, side), ink[:3] + (0,))
    picture.putalpha(coverage.point(lambda value: value * ink[3] // 255))
    return picture


def svg():
    """The mark as one path, in a square of 100, in the text's colour."""
    def path(points):
        return "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in points) + " Z"
    # The outside as two arcs, exact at any size; the air as its points.
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">\n'
            '  <!-- WaveOS\'s mark, "Wave": written by waveosmark.py; one colour (currentColor),\n'
            '       one path, the disc with the air above the water cut out of it. -->\n'
            '  <path fill="currentColor" fill-rule="evenodd" d="M0 50 A50 50 0 1 0 100 50 '
            'A50 50 0 1 0 0 50 Z ' + path(air(100)) + '"/>\n'
            '</svg>\n')


if __name__ == "__main__":
    with open(sys.argv[1], "w", encoding="utf-8", newline="\n") as out:
        out.write(svg())
