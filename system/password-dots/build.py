#!/usr/bin/env python3
"""Builds WaveOSPasswordDots.ttf: a font holding one glyph, the dot password fields mask with.

No interface font on the system has U+25CF, so every toolkit borrows it from DejaVu Sans,
where it is large. The fontconfig file beside this script hides the dot from every other
font, so it can only come from this one, which sets its size everywhere at once: DIAMETER below.

Needs python3-fonttools. The built font is committed, so this only runs to change the dot.
"""

import math
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

FAMILY = "WaveOS Password Dots"
UNITS_PER_EM = 1000
# DejaVu's dot is about 600 across on a 602 advance.
DIAMETER = 480
ADVANCE = 640
# Halfway up a lowercase letter, so a row of dots sits on the text's optical centre.
CENTRE_Y = 270
ASCENT, DESCENT = 800, -200
MASK = 0x25CF


def dot():
    pen = TTGlyphPen(None)
    radius = DIAMETER / 2
    centre_x = ADVANCE / 2
    arcs = 8
    step = 2 * math.pi / arcs
    control = radius / math.cos(step / 2)

    def on_circle(distance, angle):
        return (round(centre_x + distance * math.cos(angle)), round(CENTRE_Y + distance * math.sin(angle)))

    # Clockwise, as TrueType wants an outer contour.
    pen.moveTo(on_circle(radius, 0))
    for arc in range(arcs):
        pen.qCurveTo(on_circle(control, -(arc + 0.5) * step), on_circle(radius, -(arc + 1) * step))
    pen.closePath()
    return pen.glyph()


def build(destination):
    glyphs = {".notdef": TTGlyphPen(None).glyph(), "passworddot": dot()}
    side_bearing = round((ADVANCE - DIAMETER) / 2)

    font = FontBuilder(UNITS_PER_EM, isTTF=True)
    font.setupGlyphOrder(list(glyphs))
    font.setupCharacterMap({MASK: "passworddot"})
    font.setupGlyf(glyphs)
    font.setupHorizontalMetrics({".notdef": (ADVANCE, 0), "passworddot": (ADVANCE, side_bearing)})
    font.setupHorizontalHeader(ascent=ASCENT, descent=DESCENT)
    font.setupNameTable({"familyName": FAMILY, "styleName": "Regular"})
    font.setupOS2(sTypoAscender=ASCENT, sTypoDescender=DESCENT, usWinAscent=ASCENT, usWinDescent=-DESCENT)
    font.setupPost()
    font.save(destination)


if __name__ == "__main__":
    build(Path(__file__).with_name("WaveOSPasswordDots.ttf"))
