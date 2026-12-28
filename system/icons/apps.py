#!/usr/bin/env python3
"""Builds WaveOS's app icon set, kit/light and kit/dark.

Most of the app icons are the macOS-style artwork taken from pearOS's pearOS-blue icon
theme and its dock's Launchpad pictures, kept in artwork/ and rendered to 512 x 512 PNGs
(see artwork/README.md and SOURCE.md for where each comes from). The folder, downloads and
trash pictures are WaveOS's own drawings made here with Pillow. Each app has one picture in
each set; only the Launchpad differs between light and dark.

    python3 system/icons/apps.py            # every icon
    python3 system/icons/apps.py notes      # one app, or "folder", "downloads", "trash"

Needs python3-pil and numpy.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
S = 512          # logical size of an icon, in points
K = 2            # oversampling
W = S * K


def color(c, a=255):
    if isinstance(c, str):
        c = c.lstrip("#")
        if len(c) == 6:
            return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)
        return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), int(c[6:8], 16))
    if len(c) == 3:
        return (c[0], c[1], c[2], a)
    return c


def mix(c1, c2, t):
    c1, c2 = color(c1), color(c2)
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(4))


def _font_path(kind):
    names = {
        "sans": ["segoeuib.ttf", "DejaVuSans-Bold.ttf", "LiberationSans-Bold.ttf", "Arial Bold.ttf"],
        "sans_regular": ["segoeui.ttf", "DejaVuSans.ttf", "LiberationSans-Regular.ttf", "Arial.ttf"],
        "serif": ["georgiab.ttf", "DejaVuSerif-Bold.ttf", "LiberationSerif-Bold.ttf", "Times New Roman Bold.ttf"],
        "mono": ["consolab.ttf", "DejaVuSansMono-Bold.ttf", "LiberationMono-Bold.ttf"],
    }[kind]
    roots = [
        os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts"),
        "/usr/share/fonts/truetype/dejavu",
        "/usr/share/fonts/truetype/liberation",
        "/usr/share/fonts/truetype/liberation2",
    ]
    for root in roots:
        for name in names:
            p = os.path.join(root, name)
            if os.path.exists(p):
                return p
    return None


_FONTS = {}


def font(kind, size):
    key = (kind, round(size * K))
    if key not in _FONTS:
        path = _font_path(kind)
        if path:
            _FONTS[key] = ImageFont.truetype(path, key[1])
        else:
            _FONTS[key] = ImageFont.load_default()
    return _FONTS[key]


def _gradient_image(spec):
    if isinstance(spec, str) or (isinstance(spec, tuple) and len(spec) <= 4 and not isinstance(spec[0], str)):
        return Image.new("RGBA", (W, W), color(spec))
    kind = spec[0]
    cols = [color(c) for c in spec[1:]]
    if kind == "radial":
        cx, cy, rad = 256 * K, 256 * K, 256 * K
        yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
        t = np.clip(np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / rad, 0, 1)
    else:
        yy, xx = np.mgrid[0:W, 0:W].astype(np.float32)
        if kind == "h":
            t = xx / (W - 1)
        elif kind == "d":
            t = (xx + yy) / (2 * (W - 1))
        elif kind == "d2":
            t = 1.0 - (xx - yy + (W - 1)) / (2 * (W - 1))
        else:
            t = yy / (W - 1)
    out = np.zeros((W, W, 4), dtype=np.float32)
    n = len(cols) - 1
    for ch in range(4):
        vals = np.array([c[ch] for c in cols], dtype=np.float32)
        pos = np.linspace(0, 1, n + 1)
        out[:, :, ch] = np.interp(t, pos, vals)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


class Canvas:
    def __init__(self, background=None):
        self.im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        if background is not None:
            self.tile(background[0], background[1])

    def _empty_mask(self):
        m = Image.new("L", (W, W), 0)
        return m, ImageDraw.Draw(m)

    def _fill_layer(self, mask, fill, opacity=1.0):
        if fill is None:
            return None
        if isinstance(fill, str) or (isinstance(fill, tuple) and fill and isinstance(fill[0], int)):
            col = color(fill)
            layer = Image.new("RGBA", (W, W), col[:3] + (0,))
            a = mask.point(lambda v: int(v * col[3] / 255 * opacity))
            layer.putalpha(a)
            return layer
        grad = _gradient_image(fill)
        a = mask.point(lambda v: int(v * opacity))
        ga = np.array(grad.getchannel("A"), dtype=np.float32) * (np.array(a, dtype=np.float32) / 255.0)
        grad.putalpha(Image.fromarray(np.clip(ga, 0, 255).astype(np.uint8), "L"))
        return grad

    def _shadow(self, mask, blur, dx, dy, col, alpha):
        pad = int((blur * 3 + max(abs(dx), abs(dy))) * K) + 2
        sh = Image.new("L", (W, W), 0)
        off = Image.new("L", (W, W), 0)
        off.paste(mask, (int(dx * K), int(dy * K)))
        sh = off.filter(ImageFilter.GaussianBlur(blur * K))
        col = color(col)
        layer = Image.new("RGBA", (W, W), col[:3] + (0,))
        a = sh.point(lambda v: int(v * col[3] / 255 * alpha))
        layer.putalpha(a)
        self.im.alpha_composite(layer)

    def _composite(self, mask, fill, shadow=None, outline=None, outline_w=0, opacity=1.0):
        if shadow:
            blur, dx, dy, col, alpha = shadow
            self._shadow(mask, blur, dx, dy, col, alpha)
        layer = self._fill_layer(mask, fill, opacity)
        if layer is not None:
            self.im.alpha_composite(layer)
        if outline is not None and outline_w > 0:
            om = mask.filter(ImageFilter.MaxFilter(3))
            # draw a outline ring by subtracting an eroded mask
            inner = mask.filter(ImageFilter.MinFilter(2 * int(outline_w * K) + 1))
            ring = Image.fromarray(
                np.clip(np.array(mask, dtype=np.int16) - np.array(inner, dtype=np.int16), 0, 255).astype(np.uint8), "L")
            self.im.alpha_composite(self._fill_layer(ring, outline, 1.0))

    def tile(self, c1, c2=None, radius=112, gloss=0.20, rim=0.55):
        if c2 is None:
            c2 = mix(c1, "#000000", 0.22)
        m, d = self._empty_mask()
        d.rounded_rectangle([0, 0, W - 1, W - 1], radius=radius * K, fill=255)
        self.im.alpha_composite(self._fill_layer(m, ("v", c1, c2)))
        # glossy light from the top
        yy = np.linspace(0, 1, W, dtype=np.float32)[:, None]
        ga = np.clip(1.0 - yy / 0.52, 0, 1) ** 1.5 * gloss
        gloss_layer = Image.new("RGBA", (W, W), (255, 255, 255, 0))
        alpha = np.clip(np.array(m, dtype=np.float32) / 255.0 * ga * 255.0, 0, 255).astype(np.uint8)
        gloss_layer.putalpha(Image.fromarray(alpha, "L"))
        self.im.alpha_composite(gloss_layer)
        # soft rim
        rim_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        rd = ImageDraw.Draw(rim_layer)
        rd.rounded_rectangle([1.5 * K, 1.5 * K, W - 1.5 * K, W - 1.5 * K], radius=(radius - 1.5) * K,
                             outline=(255, 255, 255, int(255 * rim * 0.55)), width=max(1, int(1.6 * K)))
        rd.rounded_rectangle([1.5 * K, 1.5 * K, W - 1.5 * K, W - 1.5 * K], radius=(radius - 1.5) * K,
                             outline=(0, 0, 0, int(255 * 0.10)), width=max(1, int(1.0 * K)))
        self.im.alpha_composite(rim_layer)

    def rrect(self, x0, y0, x1, y1, r, fill, shadow=None, outline=None, outline_w=0, opacity=1.0):
        m, d = self._empty_mask()
        d.rounded_rectangle([x0 * K, y0 * K, x1 * K, y1 * K], radius=r * K, fill=255)
        self._composite(m, fill, shadow, outline, outline_w, opacity)

    def ellipse(self, cx, cy, rx, ry, fill, shadow=None, outline=None, outline_w=0, opacity=1.0):
        m, d = self._empty_mask()
        d.ellipse([(cx - rx) * K, (cy - ry) * K, (cx + rx) * K, (cy + ry) * K], fill=255)
        self._composite(m, fill, shadow, outline, outline_w, opacity)

    def circle(self, cx, cy, r, fill, **kw):
        self.ellipse(cx, cy, r, r, fill, **kw)

    def poly(self, pts, fill, shadow=None, outline=None, outline_w=0, opacity=1.0):
        m, d = self._empty_mask()
        d.polygon([(x * K, y * K) for x, y in pts], fill=255)
        self._composite(m, fill, shadow, outline, outline_w, opacity)

    def line(self, pts, fill, width, shadow=None, cap=True):
        m, d = self._empty_mask()
        scaled = [(x * K, y * K) for x, y in pts]
        d.line(scaled, fill=255, width=int(width * K), joint="curve")
        if cap:
            for x, y in scaled:
                r = width * K / 2
                d.ellipse([x - r, y - r, x + r, y + r], fill=255)
        self._composite(m, fill, shadow)

    def arc(self, cx, cy, r, start, end, fill, width, shadow=None):
        m, d = self._empty_mask()
        d.arc([(cx - r) * K, (cy - r) * K, (cx + r) * K, (cy + r) * K], start, end,
              fill=255, width=int(width * K))
        self._composite(m, fill, shadow)

    def pie(self, cx, cy, r, start, end, fill, shadow=None):
        m, d = self._empty_mask()
        d.pieslice([(cx - r) * K, (cy - r) * K, (cx + r) * K, (cy + r) * K], start, end, fill=255)
        self._composite(m, fill, shadow)

    def text(self, xy, text, size, fill, kind="sans", anchor="mm", shadow=None, spacing=0, stroke=0):
        m, d = self._empty_mask()
        f = font(kind, size)
        x, y = xy[0] * K, xy[1] * K
        if spacing:
            # draw letter by letter for tracking
            total = sum(d.textlength(ch, font=f) for ch in text) + spacing * K * (len(text) - 1)
            x -= total / 2
            for ch in text:
                d.text((x, y), ch, font=f, fill=255, anchor="lm", stroke_width=int(stroke * K) if stroke else 0)
                x += d.textlength(ch, font=f) + spacing * K
        else:
            d.text((x, y), text, font=f, fill=255, anchor=anchor, stroke_width=int(stroke * K) if stroke else 0)
        self._composite(m, fill, shadow)

    def add_layer(self, layer, shadow=None):
        if shadow:
            a = layer.getchannel("A")
            self._shadow(a, *shadow)
        self.im.alpha_composite(layer)

    def rotated_layer(self, draw_fn, angle, cx=256, cy=256, shadow=None):
        sub = Canvas()
        draw_fn(sub)
        layer = sub.im.rotate(angle, resample=Image.BICUBIC, center=(cx * K, cy * K))
        self.add_layer(layer, shadow)

    def finish(self):
        return self.im.resize((S, S), Image.LANCZOS)


# ---------------------------------------------------------------- icon drawings

def bg(tile, tileshade=None, **kw):
    def deco(fn):
        def run():
            c = Canvas()
            c.tile(tile, tileshade, **kw)
            fn(c)
            return c.finish()
        run.__name__ = fn.__name__
        return run
    return deco


def folder_shape(c, x=64, y=128, w=384, h=280, front=("#5ab5ff", "#1672e6")):
    """WaveOS's own blue folder, with a rounded tab and a wave-shaped front."""
    back = ("#3b9df5", "#1262cf")
    c.rrect(x, y, x + w, y + h, 34, back, shadow=(16, 0, 12, "#001a4a", 0.30))
    c.rrect(x + 26, y - 38, x + 186, y + 44, 26, ("#4aa9ff", "#1b72dc"))
    # paper sheets
    c.rrect(x + 48, y + 46, x + w - 44, y + h - 32, 18, ("#ffffff", "#e6eef8"),
            shadow=(8, 0, 5, "#001a4a", 0.22))
    c.rrect(x + 66, y + 58, x + w - 60, y + 148, 8, "#d7e4f4")
    c.rrect(x + 66, y + 88, x + w - 124, y + 106, 8, "#b9cde5")
    # front with a soft wave top
    pts = []
    for i in range(0, 101):
        t = i / 100
        px = x + 18 + (w - 36) * t
        py = y + 126 + math.sin((t * 2.0 - 0.15) * math.pi) * 26 - t * 18
        pts.append((px, py))
    pts += [(x + w - 18, y + h), (x + 18, y + h)]
    c.poly(pts, ("v", front[0], front[1]), shadow=(14, 0, 10, "#001944", 0.35))
    # glossy lip
    c.line([pts[0], pts[28], pts[60], pts[100]], (255, 255, 255, 95), 4)


@bg("#dff1ff", "#a9d2ff", radius=112)
def files(c):
    folder_shape(c, 60, 114, 392, 292, ("#63c0ff", "#1169e0"))
    # WaveOS wave mark on the folder front
    c.line([(138, 338), (188, 312), (238, 344), (288, 310), (338, 338), (382, 316)],
           (255, 255, 255, 235), 13)
    c.line([(138, 338), (188, 312), (238, 344), (288, 310), (338, 338), (382, 316)],
           (190, 232, 255, 160), 4)


def folder():
    c = Canvas()
    folder_shape(c, 54, 104, 404, 302, ("#63c0ff", "#1269df"))
    return c.finish()


def downloads():
    c = Canvas()
    folder_shape(c, 54, 104, 404, 302, ("#63c0ff", "#1269df"))
    c.circle(256, 286, 74, ("#2a8fff", "#0b5cc7"), shadow=(12, 0, 8, "#002255", 0.35),
             outline=(255, 255, 255, 130), outline_w=3)
    c.line([(256, 246), (256, 318)], "#ffffff", 13)
    c.line([(224, 290), (256, 322), (288, 290)], "#ffffff", 13)
    return c.finish()


def trash():
    """WaveOS's plain trash can from the pre-macOS kit: a light can with lid,
    handle and ribs, 512 x 512, on nothing."""
    big = W * 2
    unit = big / 1024

    def gradient(first, last, top, bottom):
        a, b = color(first), color(last)
        rows = np.arange(big, dtype=np.float32) / unit
        share = np.clip((rows - top) / (bottom - top), 0, 1)[:, None]
        column = np.array(a[:3], dtype=np.float32) + (np.array(b[:3], dtype=np.float32) - np.array(a[:3], dtype=np.float32)) * share
        strip = Image.fromarray(np.clip(column, 0, 255).astype(np.uint8)[:, None, :], "RGB")
        return strip.resize((big, big))

    def rectangle(left, top, right, bottom, radius):
        mask = Image.new("L", (big, big), 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            [left * unit, top * unit, right * unit - 1, bottom * unit - 1], radius * unit, fill=255)
        return mask

    def polygon_mask(points):
        mask = Image.new("L", (big, big), 0)
        ImageDraw.Draw(mask).polygon([(x * unit, y * unit) for x, y in points], fill=255)
        return mask

    def blurred(mask, radius):
        return mask.filter(ImageFilter.GaussianBlur(radius * unit))

    def rounded(mask, radius):
        return blurred(mask, radius).point(lambda value: max(0, min(255, (value - 128) * 12 + 128)))

    def lowered(mask, distance):
        moved = Image.new("L", (big, big), 0)
        moved.paste(mask, (0, round(distance * unit)))
        return moved

    def paint(picture, code, mask, share):
        picture.paste(color(code)[:3], (0, 0, big, big), mask.point(lambda value: round(value * share)))

    def lit(picture, mask, width, code, share):
        paint(picture, code, ImageChops.subtract(mask, lowered(mask, width)), share)

    look = {"body": ("#f6f8fb", "#bcc4cf"), "lid": ("#ffffff", "#cfd6e0"),
            "handle": ("#dfe4eb", "#b8c0cc"), "line": "#6b7686"}
    handle = Image.new("L", (big, big), 0)
    ImageDraw.Draw(handle).rounded_rectangle(
        [392 * unit, 118 * unit, 632 * unit, 330 * unit], 112 * unit, outline=255, width=round(48 * unit))
    body_outline = [(228, 286), (796, 286), (752, 842), (742, 892), (282, 892), (272, 842)]
    body = rounded(polygon_mask(body_outline), 40)
    lid = rectangle(168, 190, 856, 288, 44)

    picture = gradient(*look["handle"], 110, 300)
    picture.paste(gradient(*look["body"], 290, 900), (0, 0), body)
    # The can's ribs, a shade darker on its front.
    ribs = Image.new("L", (big, big), 0)
    pen = ImageDraw.Draw(ribs)
    for x in (404, 512, 620):
        pen.rounded_rectangle([(x - 11) * unit, 420 * unit, (x + 11) * unit, 800 * unit], 11 * unit, fill=255)
    paint(picture, look["line"], ImageChops.multiply(ribs, body), 0.16)
    paint(picture, look["line"], ImageChops.subtract(body, lowered(body, 14)), 0.18)
    picture.paste(gradient(*look["lid"], 190, 290), (0, 0), lid)
    lit(picture, lid, 8, "#ffffff", 0.6)
    alpha = ImageChops.lighter(ImageChops.lighter(handle, body), lid)
    picture.putalpha(alpha)
    return picture.resize((S, S), Image.LANCZOS)


def artwork(name):
    """A picture kept in artwork/ beside this generator, already 512 x 512."""
    with Image.open(os.path.join(HERE, "artwork", name)) as art:
        return art.convert("RGBA").resize((S, S), Image.LANCZOS)


# The app icons taken from pearOS's pearOS-blue icon theme (GPL-3.0). Their vector
# sources are in artwork/svg/; where each came from is listed in artwork/README.md.
PEAROS_ICONS = (
    "activitymonitor", "browser", "calculator", "calendar", "clock", "console",
    "contacts", "dictionary", "diskutility", "files", "fontbook", "help",
    "imagecapture", "music", "notes", "passwords", "photos", "preview", "reminders",
    "screenshot", "settings", "stickies", "store", "systeminformation", "terminal",
    "textedit", "videoplayer", "voicememos", "weather",
)


def artwork_icon(name):
    def draw():
        return artwork(name + ".png")
    return draw


def apps():
    """The Launchpad tile from pearOS's PearDock, in light (dark has apps-dark.png)."""
    return artwork("apps-light.png")


ICONS = {
    "apps": apps,
    "downloads": downloads,
    "folder": folder,
    "trash": trash,
}
for _app in PEAROS_ICONS:
    ICONS[_app] = artwork_icon(_app)


def generate(names, out_dir):
    os.makedirs(os.path.join(out_dir, "light"), exist_ok=True)
    os.makedirs(os.path.join(out_dir, "dark"), exist_ok=True)
    for name in names:
        fn = ICONS.get(name)
        if fn is None:
            print("unknown icon:", name, file=sys.stderr)
            continue
        im = fn()
        # folder, downloads and trash are transparent objects; everything else is a tile
        for subset in ("light", "dark"):
            picture = im
            if name == "apps" and subset == "dark":
                picture = artwork("apps-dark.png")
            dst = os.path.join(out_dir, subset, name + ".png")
            picture.save(dst, optimize=True)
            print("wrote", dst)


if __name__ == "__main__":
    wanted = sys.argv[1:] or list(ICONS)
    generate(wanted, os.path.join(HERE, "kit"))
