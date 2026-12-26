#!/usr/bin/env python3
"""Draws the WaveOS kit's icons: every app's tile, the folder and the trash can.

WaveOS's own drawing, all of it here: a rounded tile in each app's colour, lighter at
the top, with a white line drawing in the middle for the app's glyph. Most glyphs are
Lucide icons (ISC licence, see LICENSE-lucide.txt beside this file), drawn here by the
small renderer below rather than by an outside program; the rest is drawing code. Files'
icon has a script of its own (files.py), and Downloads is this folder with a disc laid on
it (downloads.py). The folder and the trash can are 256 x 256 pictures on nothing; every
tile is 824 x 824, the tile filling it to its edges.

    python3 system/icons/apps.py            # every icon
    python3 system/icons/apps.py notes      # one app, or "folder", "trash"

Needs python3-pil.
"""
import math
import os
import re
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
# The side of the square the glyph's 24-unit grid is drawn in.
GLYPH_BOX = 560

# Each app's tile: its colour at the top and at the bottom, for the light and the dark set,
# and the Lucide drawing of its glyph.
APPS = {
    "activitymonitor": ("activity", "#566070", "#22262e", "#3c4452", "#14171d"),
    "apps": ("layout-grid", "#8e9ab2", "#55617c", "#535f78", "#232b3b"),
    "browser": ("compass", "#58c4ff", "#1a6fe6", "#2b8fe3", "#0c3a8a"),
    "calculator": ("calculator", "#ffb84d", "#e57a00", "#c2700f", "#5a3003"),
    "calendar": ("calendar-days", "#ff7b8a", "#d92048", "#b8374a", "#5e1824"),
    "clock": ("clock", "#5a5f6a", "#23262c", "#373b43", "#101114"),
    "console": ("square-terminal", "#474f63", "#1c202b", "#2a303e", "#0b0d13"),
    "contacts": ("contact-round", "#f3b27c", "#c47238", "#a86c40", "#54351c"),
    "dictionary": ("book-open", "#6a96f2", "#2e53c4", "#3a66c0", "#16295e"),
    "diskutility": ("hard-drive", "#a5afbf", "#5c6779", "#626d80", "#2a303c"),
    "fontbook": ("type", "#5fd0c2", "#158f84", "#228e84", "#0b403c"),
    "help": ("circle-help", "#6fb4ff", "#2563d8", "#2f6fc4", "#12306a"),
    "imagecapture": ("scan", "#8f7cff", "#5236cf", "#5743b8", "#241a5e"),
    "music": ("music", "#ff7aa8", "#e0306f", "#b42f64", "#57122f"),
    "notes": ("notebook-pen", "#ffd75e", "#e8a100", "#b98a0a", "#5a4100"),
    "passwords": ("key-round", "#8b93a8", "#434c63", "#4e576d", "#1d2230"),
    "photos": ("flower", "#b081ff", "#6a3fd8", "#6a4bb8", "#2c1e5e"),
    "preview": ("file-image", "#63c5f5", "#1f74c9", "#2a7fb8", "#0d3559"),
    "reminders": ("list-checks", "#ff9a6b", "#d8432a", "#b0462b", "#571c0e"),
    "screenshot": ("camera", "#6e7684", "#333a45", "#414855", "#191c22"),
    "settings": ("settings", "#9aa3b2", "#4d5666", "#5b6475", "#242933"),
    "stickies": ("sticky-note", "#ffb254", "#e06a12", "#b35c12", "#57300a"),
    "store": ("store", "#4ea8ff", "#1662d8", "#2575c9", "#0d3266"),
    "systeminformation": ("cpu", "#7d8ba0", "#3d495c", "#49566b", "#1b212c"),
    "terminal": ("terminal", "#3f4552", "#15181e", "#2b2f38", "#0a0c10"),
    "textedit": ("file-pen-line", "#7fa6c9", "#3d6b96", "#436c94", "#1a3149"),
    "videoplayer": ("circle-play", "#6d7cff", "#3644d4", "#3d49b0", "#181e5e"),
    "voicememos": ("mic", "#ff7a59", "#d43d2b", "#b0412e", "#571c12"),
    "weather": ("cloud-sun", "#4fb3ff", "#2584e6", "#2a7fcc", "#0e3a70"),
}

# The edge line round a tile: its colour and how strong, by set.
EDGES = {"light": ("#000000", 0.07), "dark": ("#ffffff", 0.16)}


def colour(code):
    return tuple(int(code[at:at + 2], 16) for at in (1, 3, 5))


def gradient(first, last, top=0, bottom=1024):
    """The first colour at `top` to the second at `bottom`, over the whole picture."""
    a, b = colour(first), colour(last)
    column = Image.new("RGB", (1, BIG))
    for y in range(BIG):
        share = max(0, min(1, (y / UNIT - top) / (bottom - top)))
        column.putpixel((0, y), tuple(round(p + (q - p) * share) for p, q in zip(a, b)))
    return column.resize((BIG, BIG))


def rectangle(left, top, right, bottom, radius):
    mask = Image.new("L", (BIG, BIG), 0)
    box = [left * UNIT, top * UNIT, right * UNIT - 1, bottom * UNIT - 1]
    ImageDraw.Draw(mask).rounded_rectangle(box, radius * UNIT, fill=255)
    return mask


def polygon(points):
    mask = Image.new("L", (BIG, BIG), 0)
    ImageDraw.Draw(mask).polygon([(x * UNIT, y * UNIT) for x, y in points], fill=255)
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


# ----- The glyphs: Lucide's drawings, rendered here -----

NUMBER = re.compile(r"[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")


def _tokens(text):
    return re.findall(NUMBER.pattern + r"|[A-Za-z]", text)


def _arc(x1, y1, rx, ry, rotation, large, sweep, x2, y2):
    """Points along an elliptical arc from (x1, y1) to (x2, y2), as SVG draws it."""
    if rx == 0 or ry == 0:
        return [(x1, y1), (x2, y2)]
    rx, ry = abs(rx), abs(ry)
    phi = math.radians(rotation)
    cosphi, sinphi = math.cos(phi), math.sin(phi)
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    xp, yp = cosphi * dx + sinphi * dy, -sinphi * dx + cosphi * dy
    lam = xp * xp / (rx * rx) + yp * yp / (ry * ry)
    if lam > 1:
        scale = math.sqrt(lam)
        rx, ry = rx * scale, ry * scale
    num = rx * rx * ry * ry - rx * rx * yp * yp - ry * ry * xp * xp
    den = rx * rx * yp * yp + ry * ry * xp * xp
    k = math.sqrt(max(0.0, num / den)) if den else 0.0
    if large == sweep:
        k = -k
    cxp, cyp = k * rx * yp / ry, -k * ry * xp / rx
    cx = cosphi * cxp - sinphi * cyp + (x1 + x2) / 2
    cy = sinphi * cxp + cosphi * cyp + (y1 + y2) / 2

    def angle(ux, uy, vx, vy):
        value = math.acos(max(-1.0, min(1.0, (ux * vx + uy * vy) / (math.hypot(ux, uy) * math.hypot(vx, vy)))))
        return -value if ux * vy - uy * vx < 0 else value

    start = angle(1, 0, (xp - cxp) / rx, (yp - cyp) / ry)
    sweep_angle = angle((xp - cxp) / rx, (yp - cyp) / ry, (-xp - cxp) / rx, (-yp - cyp) / ry)
    if not sweep and sweep_angle > 0:
        sweep_angle -= 2 * math.pi
    elif sweep and sweep_angle < 0:
        sweep_angle += 2 * math.pi
    steps = max(2, int(abs(sweep_angle) / (math.pi / 24)) + 1)
    points = []
    for step in range(steps + 1):
        theta = start + sweep_angle * step / steps
        ex, ey = rx * math.cos(theta), ry * math.sin(theta)
        points.append((cosphi * ex - sinphi * ey + cx, sinphi * ex + cosphi * ey + cy))
    return points


def _path(d):
    """A path's sub-paths as lists of points, curves and arcs flattened."""
    tokens = _tokens(d)
    at = 0
    command = None
    x = y = startx = starty = 0.0
    out, current = [], []

    def number():
        nonlocal at
        value = float(tokens[at])
        at += 1
        return value

    def finish():
        nonlocal current
        if current:
            out.append(current)
            current = []

    while at < len(tokens):
        if not NUMBER.fullmatch(tokens[at]):
            command = tokens[at]
            at += 1
        relative = command.islower()
        kind = command.upper()
        if kind == "Z":
            if current:
                current.append((startx, starty))
                finish()
            x, y = startx, starty
            command = None
            continue
        if kind == "M":
            nx, ny = number(), number()
            if relative:
                nx, ny = nx + x, ny + y
            finish()
            x, y = nx, ny
            startx, starty = x, y
            current.append((x, y))
            command = "l" if relative else "L"
        elif kind == "L":
            nx, ny = number(), number()
            if relative:
                nx, ny = nx + x, ny + y
            x, y = nx, ny
            current.append((x, y))
        elif kind == "H":
            nx = number()
            x = x + nx if relative else nx
            current.append((x, y))
        elif kind == "V":
            ny = number()
            y = y + ny if relative else ny
            current.append((x, y))
        elif kind == "C":
            x1, y1, x2, y2, nx, ny = (number() for _ in range(6))
            if relative:
                x1, y1, x2, y2, nx, ny = x1 + x, y1 + y, x2 + x, y2 + y, nx + x, ny + y
            for step in range(1, 13):
                t = step / 12
                m = 1 - t
                current.append((m ** 3 * x + 3 * m * m * t * x1 + 3 * m * t * t * x2 + t ** 3 * nx,
                                m ** 3 * y + 3 * m * m * t * y1 + 3 * m * t * t * y2 + t ** 3 * ny))
            x, y = nx, ny
        elif kind == "A":
            rx, ry, rotation = number(), number(), number()
            large, sweep = int(number()), int(number())
            nx, ny = number(), number()
            if relative:
                nx, ny = nx + x, ny + y
            current.extend(_arc(x, y, rx, ry, rotation, large, sweep, nx, ny)[1:])
            x, y = nx, ny
        else:
            raise ValueError("unknown path command " + kind)
    finish()
    return out


def _ellipse(cx, cy, rx, ry, steps=72):
    return [(cx + rx * math.cos(2 * math.pi * i / steps), cy + ry * math.sin(2 * math.pi * i / steps)) for i in range(steps + 1)]


def _roundrect(x, y, w, h, r):
    if r <= 0:
        return [(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y)]
    r = min(r, w / 2, h / 2)
    points = []
    for cx, cy, start in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        for step in range(7):
            angle = math.radians(start + 90 * step / 6)
            points.append((cx + r * math.cos(angle), cy + r * math.sin(angle)))
    points.append(points[0])
    return points


def _shapes(markup):
    """(polylines, filled) for each element of a glyph."""
    shapes = []
    for tag in re.findall(r"<[a-z]+[^>]*>", markup):
        kind = tag[1:].split()[0]
        attrs = dict(re.findall(r'([a-z-]+)="([^"]*)"', tag))
        if kind == "path":
            shapes.append((_path(attrs["d"]), attrs.get("fill") == "#fff"))
        elif kind == "circle":
            shapes.append(([_ellipse(float(attrs["cx"]), float(attrs["cy"]), float(attrs["r"]), float(attrs["r"]))], attrs.get("fill") == "#fff"))
        elif kind == "rect":
            x, y = float(attrs["x"]), float(attrs["y"])
            w, h = float(attrs["width"]), float(attrs["height"])
            r = float(attrs.get("rx", attrs.get("ry", 0)))
            shapes.append(([_roundrect(x, y, w, h, r)], attrs.get("fill") == "#fff"))
    return shapes


def glyph_mask(glyph, box=GLYPH_BOX):
    """The glyph, white on black, filling a square of `box` in the 1024 tile."""
    mask = Image.new("L", (BIG, BIG), 0)
    draw = ImageDraw.Draw(mask)
    scale = box * UNIT / 24
    offset = (1024 - box) / 2 * UNIT
    width = max(1, round(2 * scale))
    radius = width / 2
    for polylines, filled in _shapes(GLYPHS[glyph]):
        for line in polylines:
            points = [(offset + px * scale, offset + py * scale) for px, py in line]
            if len(points) < 2:
                continue
            if filled:
                draw.polygon(points, fill=255)
                continue
            draw.line(points, fill=255, width=width, joint="curve")
            for px, py in (points[0], points[-1]):
                draw.ellipse((px - radius, py - radius, px + radius, py + radius), fill=255)
    return mask


# ----- The tiles -----

def draw_app(glyph, top, bottom, edge):
    picture = gradient(top, bottom)
    glyphs = glyph_mask(glyph)
    paint(picture, "#000000", blurred(lowered(glyphs, 12), 14), 0.22)
    picture.paste((255, 255, 255), (0, 0, BIG, BIG), glyphs)
    tile = rectangle(0, 0, 1024, 1024, CORNER)
    inside = rectangle(3, 3, 1021, 1021, CORNER - 3)
    paint(picture, edge[0], ImageChops.subtract(tile, inside), edge[1])
    picture.putalpha(tile)
    return picture.resize((SIDE, SIDE), Image.LANCZOS)


# ----- The folder and the trash can: 256 x 256, on nothing -----

SMALL = 256
# The folder, on a tile 1024 across: its sides, the top of its tab, the drop under the tab,
# the tab's width, its bottom, and the roundness of its corners and of the wave's crest.
LEFT, RIGHT, TAB_TOP, DROP, TAB, BOTTOM, ROUND = 36, 988, 150, 96, 300, 972, 88
LEVEL = 400
FOLDER = {"back": ("#3f9af5", "#1668d8"), "front": ("#74ccff", "#1f7ff0"), "light": "#bfe6ff", "shade": "#0b3c8f"}


def draw_folder():
    body = rectangle(LEFT, 0, RIGHT, BOTTOM, ROUND)
    slope = DROP * 1.1
    back = ImageChops.multiply(body, rounded(polygon([
        (LEFT, TAB_TOP), (LEFT + TAB, TAB_TOP), (LEFT + TAB + slope, TAB_TOP + DROP),
        (RIGHT, TAB_TOP + DROP), (RIGHT, 1100), (LEFT, 1100)]), 26))
    width = RIGHT - LEFT
    half = math.sqrt(1 - waveosmark.WATER_LEVEL ** 2)
    height = waveosmark.WAVE_HEIGHT / (2 * half) * width
    steps = 4 * waveosmark.STEPS
    wave = [(LEFT + width * step / steps, LEVEL - height * math.sin(2 * math.pi * step / steps)) for step in range(steps + 1)]
    front_shape = ImageChops.multiply(body, rounded(polygon(wave + [(RIGHT, BOTTOM), (LEFT, BOTTOM)]), 16))
    lower = rectangle(LEFT, LEVEL + height + 40, RIGHT, BOTTOM, 0)
    crest = ImageChops.subtract(front_shape, lower)
    front = ImageChops.lighter(front_shape, ImageChops.multiply(body, lower))

    picture = gradient(FOLDER["back"][0], FOLDER["back"][1], TAB_TOP, BOTTOM)
    paint(picture, FOLDER["shade"], blurred(lowered(front, 22), 20), 0.35)
    picture.paste(gradient(FOLDER["front"][0], FOLDER["front"][1], LEVEL - height, BOTTOM), (0, 0), front)
    lit(picture, ImageChops.multiply(crest, rectangle(LEFT, 0, RIGHT, LEVEL + 10, 0)), 8, FOLDER["light"], 0.8)
    alpha = ImageChops.lighter(back, front)
    picture.putalpha(alpha)
    return picture.resize((SMALL, SMALL), Image.LANCZOS)


# The trash can, on a square 1024 across.
TRASH = {
    "light": {"body": ("#f6f8fb", "#bcc4cf"), "lid": ("#ffffff", "#cfd6e0"), "handle": ("#dfe4eb", "#b8c0cc"), "line": "#6b7686"},
    "dark": {"body": ("#e6eaf0", "#98a1ae"), "lid": ("#f4f6f9", "#b3bbc7"), "handle": ("#cdd4de", "#9aa3b0"), "line": "#4f5866"},
}


def draw_trash(look):
    handle = Image.new("L", (BIG, BIG), 0)
    ImageDraw.Draw(handle).rounded_rectangle([392 * UNIT, 118 * UNIT, 632 * UNIT, 330 * UNIT], 112 * UNIT, outline=255, width=round(48 * UNIT))
    body_outline = polygon([(228, 286), (796, 286), (752, 842), (742, 892), (282, 892), (272, 842)])
    body = rounded(body_outline, 40)
    lid = rectangle(168, 190, 856, 288, 44)

    picture = gradient(look["handle"][0], look["handle"][1], 110, 300)
    picture.paste(gradient(look["body"][0], look["body"][1], 290, 900), (0, 0), body)
    # The can's ribs, a shade darker on its front.
    ribs = Image.new("L", (BIG, BIG), 0)
    pen = ImageDraw.Draw(ribs)
    for x in (404, 512, 620):
        pen.rounded_rectangle([(x - 11) * UNIT, 420 * UNIT, (x + 11) * UNIT, 800 * UNIT], 11 * UNIT, fill=255)
    paint(picture, look["line"], ImageChops.multiply(ribs, body), 0.16)
    paint(picture, look["line"], ImageChops.subtract(body, lowered(body, 14)), 0.18)
    picture.paste(gradient(look["lid"][0], look["lid"][1], 190, 290), (0, 0), lid)
    lit(picture, lid, 8, "#ffffff", 0.6)
    alpha = ImageChops.lighter(ImageChops.lighter(handle, body), lid)
    picture.putalpha(alpha)
    return picture.resize((SMALL, SMALL), Image.LANCZOS)


def main(names):
    wanted = names or (list(APPS) + ["folder", "trash"])
    for name in wanted:
        if name == "folder":
            draw_folder().save(os.path.join(HERE, "kit", "light", "folder.png"), optimize=True)
            draw_folder().save(os.path.join(HERE, "kit", "dark", "folder.png"), optimize=True)
        elif name == "trash":
            for look in ("light", "dark"):
                draw_trash(TRASH[look]).save(os.path.join(HERE, "kit", look, "trash.png"), optimize=True)
        else:
            glyph, light_top, light_bottom, dark_top, dark_bottom = APPS[name]
            draw_app(glyph, light_top, light_bottom, EDGES["light"]).save(os.path.join(HERE, "kit", "light", name + ".png"), optimize=True)
            draw_app(glyph, dark_top, dark_bottom, EDGES["dark"]).save(os.path.join(HERE, "kit", "dark", name + ".png"), optimize=True)


# The Lucide drawings, as lucide-static v1.96.0 has them (ISC licence; LICENSE-lucide.txt).
GLYPHS = {
    "activity": "<path d=\"M22 12h-2.48a2 2 0 0 0-1.93 1.46l-2.35 8.36a.25.25 0 0 1-.48 0L9.24 2.18a.25.25 0 0 0-.48 0l-2.35 8.36A2 2 0 0 1 4.49 12H2\"/>",
    "book-open": "<path d=\"M12 5v16\"/> <path d=\"M20.001 19A2 2 0 0 0 22 17V5a2 2 0 0 0-1.999-2L16 3.002A5 5 0 0 0 12 5a5 5 0 0 0-4-2H4a2 2 0 0 0-2 2v12a2 2 0 0 0 1.999 2H8a5 5 0 0 1 4 2 5 5 0 0 1 4-2z\"/>",
    "calculator": "<rect width=\"16\" height=\"20\" x=\"4\" y=\"2\" rx=\"2\"/> <line x1=\"8\" x2=\"16\" y1=\"6\" y2=\"6\"/> <line x1=\"16\" x2=\"16\" y1=\"14\" y2=\"18\"/> <path d=\"M16 10h.01\"/> <path d=\"M12 10h.01\"/> <path d=\"M8 10h.01\"/> <path d=\"M12 14h.01\"/> <path d=\"M8 14h.01\"/> <path d=\"M12 18h.01\"/> <path d=\"M8 18h.01\"/>",
    "calendar-days": "<path d=\"M8 2v3\"/> <path d=\"M16 2v3\"/> <rect x=\"3\" y=\"3\" width=\"18\" height=\"18\" rx=\"2\"/> <path d=\"M3 9h18\"/> <path d=\"M8 13h.01\"/> <path d=\"M12 13h.01\"/> <path d=\"M16 13h.01\"/> <path d=\"M8 17h.01\"/> <path d=\"M12 17h.01\"/> <path d=\"M16 17h.01\"/>",
    "camera": "<path d=\"M13.997 4a2 2 0 0 1 1.76 1.05l.486.9A2 2 0 0 0 18.003 7H20a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2h1.997a2 2 0 0 0 1.759-1.048l.489-.904A2 2 0 0 1 10.004 4z\"/> <circle cx=\"12\" cy=\"13\" r=\"3\"/>",
    "circle-help": "<circle cx=\"12\" cy=\"12\" r=\"10\"/> <path d=\"M9 9.5a3 2.5 0 0 1 6 0c0 2-2 2-3 3.5\"/> <path d=\"M12 17h.01\"/>",
    "circle-play": "<path d=\"M9 9.003a1 1 0 0 1 1.517-.859l4.997 2.997a1 1 0 0 1 0 1.718l-4.997 2.997A1 1 0 0 1 9 14.996z\"/> <circle cx=\"12\" cy=\"12\" r=\"10\"/>",
    "clock": "<circle cx=\"12\" cy=\"12\" r=\"10\"/> <path d=\"M12 6v6l4 2\"/>",
    "cloud-sun": "<path d=\"M12 2v2\"/> <path d=\"m4.93 4.93 1.41 1.41\"/> <path d=\"M20 12h2\"/> <path d=\"m19.07 4.93-1.41 1.41\"/> <path d=\"M15.947 12.65a4 4 0 0 0-5.925-4.128\"/> <path d=\"M13 22H7a5 5 0 1 1 4.9-6H13a3 3 0 0 1 0 6\"/>",
    "compass": "<circle cx=\"12\" cy=\"12\" r=\"10\"/> <path d=\"m16.24 7.76-1.804 5.411a2 2 0 0 1-1.265 1.265L7.76 16.24l1.804-5.411a2 2 0 0 1 1.265-1.265z\"/>",
    "contact-round": "<path d=\"M16 2v2\"/> <path d=\"M17.915 21a6 6 0 1 0-12 0\"/> <path d=\"M8 2v2\"/> <circle cx=\"12\" cy=\"11\" r=\"4\"/> <rect x=\"3\" y=\"3\" width=\"18\" height=\"18\" rx=\"2\"/>",
    "cpu": "<path d=\"M12 20v2\"/> <path d=\"M12 2v2\"/> <path d=\"M17 20v2\"/> <path d=\"M17 2v2\"/> <path d=\"M2 12h2\"/> <path d=\"M2 17h2\"/> <path d=\"M2 7h2\"/> <path d=\"M20 12h2\"/> <path d=\"M20 17h2\"/> <path d=\"M20 7h2\"/> <path d=\"M7 20v2\"/> <path d=\"M7 2v2\"/> <rect x=\"4\" y=\"4\" width=\"16\" height=\"16\" rx=\"2\"/> <rect x=\"8\" y=\"8\" width=\"8\" height=\"8\" rx=\"1\"/>",
    "file-image": "<path d=\"M6 22a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h8a2.4 2.4 0 0 1 1.704.706l3.588 3.588A2.4 2.4 0 0 1 20 8v12a2 2 0 0 1-2 2z\"/> <path d=\"M14 2v5a1 1 0 0 0 1 1h5\"/> <circle cx=\"10\" cy=\"12\" r=\"2\"/> <path d=\"m20 17-1.296-1.296a2.41 2.41 0 0 0-3.408 0L9 22\"/>",
    "file-pen-line": "<path d=\"M14.364 13.634a2 2 0 0 0-.506.854l-.837 2.87a.5.5 0 0 0 .62.62l2.87-.837a2 2 0 0 0 .854-.506l4.013-4.009a1 1 0 0 0-3.004-3.004z\"/> <path d=\"M14.487 7.858A1 1 0 0 1 14 7V2\"/> <path d=\"M20 19.645V20a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h8a2.4 2.4 0 0 1 1.704.706l2.516 2.516\"/> <path d=\"M8 18h1\"/>",
    "flower": "<circle cx=\"12\" cy=\"12\" r=\"3\"/> <path d=\"M12 16.5A4.5 4.5 0 1 1 7.5 12 4.5 4.5 0 1 1 12 7.5a4.5 4.5 0 1 1 4.5 4.5 4.5 4.5 0 1 1-4.5 4.5\"/> <path d=\"M12 7.5V9\"/> <path d=\"M7.5 12H9\"/> <path d=\"M16.5 12H15\"/> <path d=\"M12 16.5V15\"/> <path d=\"m8 8 1.88 1.88\"/> <path d=\"M14.12 9.88 16 8\"/> <path d=\"m8 16 1.88-1.88\"/> <path d=\"M14.12 14.12 16 16\"/>",
    "folder": "<path d=\"M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z\"/>",
    "hard-drive": "<path d=\"M10 16h.01\"/> <path d=\"M2.212 11.577a2 2 0 0 0-.212.896V18a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-5.527a2 2 0 0 0-.212-.896L18.55 5.11A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z\"/> <path d=\"M21.946 12.013H2.054\"/> <path d=\"M6 16h.01\"/>",
    "key-round": "<path d=\"M2.586 17.414A2 2 0 0 0 2 18.828V21a1 1 0 0 0 1 1h3a1 1 0 0 0 1-1v-1a1 1 0 0 1 1-1h1a1 1 0 0 0 1-1v-1a1 1 0 0 1 1-1h.172a2 2 0 0 0 1.414-.586l.814-.814a6.5 6.5 0 1 0-4-4z\"/> <circle cx=\"16.5\" cy=\"7.5\" r=\".5\" fill=\"#fff\"/>",
    "layout-grid": "<rect width=\"7\" height=\"7\" x=\"3\" y=\"3\" rx=\"1\"/> <rect width=\"7\" height=\"7\" x=\"14\" y=\"3\" rx=\"1\"/> <rect width=\"7\" height=\"7\" x=\"14\" y=\"14\" rx=\"1\"/> <rect width=\"7\" height=\"7\" x=\"3\" y=\"14\" rx=\"1\"/>",
    "list-checks": "<path d=\"M13 5h8\"/> <path d=\"M13 12h8\"/> <path d=\"M13 19h8\"/> <path d=\"m3 17 2 2 4-4\"/> <path d=\"m3 7 2 2 4-4\"/>",
    "mic": "<path d=\"M12 19v3\"/> <path d=\"M19 10v2a7 7 0 0 1-14 0v-2\"/> <rect x=\"9\" y=\"2\" width=\"6\" height=\"13\" rx=\"3\"/>",
    "music": "<path d=\"M21 16V3a1 1 0 0 0-1.28-.96l-10 2.917a1 1 0 0 0-.72.96V19\"/> <circle cx=\"18\" cy=\"16\" r=\"3\"/> <circle cx=\"6\" cy=\"19\" r=\"3\"/>",
    "notebook-pen": "<path d=\"M13.4 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-7.4\"/> <path d=\"M2 6h4\"/> <path d=\"M2 10h4\"/> <path d=\"M2 14h4\"/> <path d=\"M2 18h4\"/> <path d=\"M21.378 5.626a1 1 0 1 0-3.004-3.004l-5.01 5.012a2 2 0 0 0-.506.854l-.837 2.87a.5.5 0 0 0 .62.62l2.87-.837a2 2 0 0 0 .854-.506z\"/>",
    "scan": "<path d=\"M3 7V5a2 2 0 0 1 2-2h2\"/> <path d=\"M17 3h2a2 2 0 0 1 2 2v2\"/> <path d=\"M21 17v2a2 2 0 0 1-2 2h-2\"/> <path d=\"M7 21H5a2 2 0 0 1-2-2v-2\"/>",
    "settings": "<path d=\"M9.671 4.136a2.34 2.34 0 0 1 4.659 0 2.34 2.34 0 0 0 3.319 1.915 2.34 2.34 0 0 1 2.33 4.033 2.34 2.34 0 0 0 0 3.831 2.34 2.34 0 0 1-2.33 4.033 2.34 2.34 0 0 0-3.319 1.915 2.34 2.34 0 0 1-4.659 0 2.34 2.34 0 0 0-3.32-1.915 2.34 2.34 0 0 1-2.33-4.033 2.34 2.34 0 0 0 0-3.831A2.34 2.34 0 0 1 6.35 6.051a2.34 2.34 0 0 0 3.319-1.915\"/> <circle cx=\"12\" cy=\"12\" r=\"3\"/>",
    "square-terminal": "<path d=\"m7 11 2-2-2-2\"/> <path d=\"M11 13h4\"/> <rect width=\"18\" height=\"18\" x=\"3\" y=\"3\" rx=\"2\" ry=\"2\"/>",
    "sticky-note": "<path d=\"M21 9a2.4 2.4 0 0 0-.706-1.706l-3.588-3.588A2.4 2.4 0 0 0 15 3H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2z\"/> <path d=\"M15 3v5a1 1 0 0 0 1 1h5\"/>",
    "store": "<path d=\"M15 21v-5a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v5\"/> <path d=\"M17.774 10.31a1.12 1.12 0 0 0-1.549 0 2.5 2.5 0 0 1-3.451 0 1.12 1.12 0 0 0-1.548 0 2.5 2.5 0 0 1-3.452 0 1.12 1.12 0 0 0-1.549 0 2.5 2.5 0 0 1-3.77-3.248l2.889-4.184A2 2 0 0 1 7 2h10a2 2 0 0 1 1.653.873l2.895 4.192a2.5 2.5 0 0 1-3.774 3.244\"/> <path d=\"M4 10.95V19a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-8.05\"/>",
    "terminal": "<path d=\"M12 19h8\"/> <path d=\"m4 17 6-6-6-6\"/>",
    "type": "<path d=\"M12 4v16\"/> <path d=\"M4 7V5a1 1 0 0 1 1-1h14a1 1 0 0 1 1 1v2\"/> <path d=\"M9 20h6\"/>",
}


if __name__ == "__main__":
    main(sys.argv[1:])
