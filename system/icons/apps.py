#!/usr/bin/env python3
"""Draws WaveOS's own app icon set, kit/light and kit/dark.

Every picture is original WaveOS artwork drawn here with Pillow: a rounded tile with a
soft gradient, gloss and a layered, shaded object, in the spirit of WaveOS's older
macOS-style icons without copying another vendor's icons. Each app has one picture in
each set (both appearances share the coloured drawings, as older WaveOS did).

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


@bg("#6d7280", "#353a45", radius=112)
def settings(c):
    cx = cy = 256
    # gear teeth
    teeth = []
    n = 12
    for i in range(n * 2):
        a = math.pi * i / n - math.pi / 2
        ro = 182 if i % 2 == 0 else 150
        da = math.pi / (n * 2.7)
        for s in (-da, da):
            teeth.append((cx + math.cos(a + s) * ro, cy + math.sin(a + s) * ro))
    c.poly(teeth, ("d", "#f4f6f9", "#9aa4b2"), shadow=(18, 0, 10, "#0a0e14", 0.45))
    c.circle(cx, cy, 118, ("d", "#e6eaf0", "#8e99a8"), shadow=(8, 0, 4, "#10151c", 0.30))
    c.circle(cx, cy, 74, ("d", "#3b424e", "#1b2028"))
    c.circle(cx, cy, 30, ("d", "#e9edf2", "#aab3c0"))
    # spokes highlights
    for i in range(8):
        a = math.pi * 2 * i / 8
        c.line([(cx + math.cos(a) * 84, cy + math.sin(a) * 84),
                (cx + math.cos(a) * 128, cy + math.sin(a) * 128)], (20, 24, 31, 210), 13)


@bg("#ffffff", "#eef1f5", radius=112)
def calendar(c):
    # red header
    c.rrect(42, 50, 470, 462, 58, ("#ffffff", "#e9edf2"), shadow=(20, 0, 14, "#2b3440", 0.28))
    m = Canvas()
    m.rrect(42, 50, 470, 172, 0, ("v", "#ff656b", "#e2262f"))
    # clip top corners by drawing a rounded header shape
    c.rrect(42, 50, 470, 174, 58, ("#ff646a", "#e1262f"))
    c.rrect(42, 118, 470, 190, 0, ("#ff646a", "#e1262f"))
    c.text((256, 122), "DECEMBER", 34, "#ffffff", "sans", spacing=2.5)
    c.text((256, 304), "26", 172, ("v", "#30353d", "#15181c"), "sans",
           shadow=(5, 0, 3, "#0a0d12", 0.18))


@bg("#1f2228", "#0b0d11", radius=112)
def clock(c):
    c.circle(256, 256, 192, ("#fbfcfd", "#dfe5ec"), shadow=(16, 0, 9, "#000000", 0.50))
    c.circle(256, 256, 176, ("d", "#ffffff", "#e8edf3"))
    for i in range(60):
        a = math.pi * 2 * i / 60
        long = i % 5 == 0
        r1 = 136 if long else 150
        c.line([(256 + math.cos(a) * r1, 256 + math.sin(a) * r1),
                (256 + math.cos(a) * 162, 256 + math.sin(a) * 162)],
               "#20242b" if long else "#9aa4b1", 7 if long else 3)
    c.line([(256, 256), (256, 180)], "#1d2128", 16)
    c.line([(256, 256), (318, 286)], "#1d2128", 12)
    c.line([(256, 272), (196, 338)], "#ff6a3d", 6)
    c.circle(256, 256, 14, "#ff6a3d")
    c.circle(256, 256, 5, "#ffffff")


@bg("#1d2129", "#0a0c10", radius=112)
def console(c):
    c.rrect(64, 88, 448, 430, 38, ("v", "#262c3a", "#141824"), shadow=(20, 0, 14, "#000000", 0.45),
            outline=(255, 255, 255, 35), outline_w=2)
    c.rrect(64, 88, 448, 140, 38, ("#2e3546", "#222838"))
    c.circle(102, 114, 9, "#ff5f57")
    c.circle(130, 114, 9, "#febc2e")
    c.circle(158, 114, 9, "#28c840")
    rows = [(186, "#4ade80", 300), (228, "#facc15", 230), (270, "#fb7185", 270),
            (312, "#60a5fa", 190), (354, "#4ade80", 248)]
    for y, col, width in rows:
        c.circle(116, y, 11, col)
        c.rrect(144, y - 8, 144 + width, y + 8, 8, (255, 255, 255, 70))
        c.rrect(144, y - 8, 144 + width * 0.55, y + 8, 8, col, opacity=0.85)


@bg("#eadfcd", "#c6b198", radius=112)
def contacts(c):
    c.rrect(78, 74, 434, 438, 44, ("#ffffff", "#ece8e1"), shadow=(18, 0, 12, "#3a2c1a", 0.30))
    for i, col in enumerate(["#3b82f6", "#fb923c", "#34d399", "#a78bfa"]):
        c.rrect(414, 112 + i * 58, 448, 158 + i * 58, 12, col)
    c.circle(228, 232, 86, ("d", "#6bb8ff", "#1c66dd"), shadow=(8, 0, 5, "#12325e", 0.28))
    c.circle(228, 212, 31, "#f4f7fb")
    c.rrect(172, 250, 284, 310, 42, "#f4f7fb")
    # cut the card-bottom so silhouette is a bust
    c.rrect(78, 360, 434, 438, 44, ("#ffffff", "#ece8e1"))
    c.rrect(176, 362, 250, 386, 10, "#c9c2b6")
    c.rrect(268, 362, 342, 386, 10, "#d9d3c8")


@bg("#f4efe3", "#e2d9c7", radius=112)
def dictionary(c):
    # pages on the right
    c.rrect(152, 92, 380, 430, 26, ("#fffdf8", "#e7dfcf"), shadow=(16, 0, 10, "#3a2c18", 0.28))
    for y in range(112, 410, 12):
        c.rrect(358, y, 382, y + 5, 2, (120, 108, 88, 100))
    c.rrect(118, 72, 366, 440, 26, ("d", "#c83a3f", "#7d1118"), shadow=(12, 0, 8, "#3a0a0a", 0.35),
            outline=(255, 255, 255, 45), outline_w=2)
    c.rrect(138, 92, 346, 420, 18, None, outline=(255, 230, 180, 150), outline_w=3)
    c.text((242, 256), "Aa", 116, ("v", "#fff8ea", "#ecd9b0"), "serif", shadow=(4, 0, 3, "#3a0808", 0.25))


@bg("#cdd8e4", "#96a7b9", radius=112)
def diskutility(c):
    # silver drive
    c.rrect(64, 156, 448, 384, 44, ("v", "#fbfdff", "#b3c1d0"), shadow=(20, 0, 12, "#1a2838", 0.35),
            outline=(255, 255, 255, 170), outline_w=3)
    c.rrect(64, 308, 448, 384, 44, ("#c2cedb", "#93a4b6"))
    c.rrect(110, 196, 320, 238, 12, ("#1f2a37", "#121a24"))
    c.circle(390, 352, 17, ("d", "#8ef2b0", "#22c55e"))
    # health ring badge
    c.circle(392, 156, 82, ("d", "#e9f3ff", "#f9fcff"), shadow=(10, 0, 6, "#142334", 0.28))
    c.arc(392, 156, 62, -90, 210, (226, 234, 243, 255), 16)
    c.arc(392, 156, 62, -90, 150, ("#2b8cff", "#0f67e0"), 16)
    c.line([(364, 158), (386, 180), (422, 136)], "#16a34a", 15)


@bg("#e7ebf1", "#c9d0da", radius=112)
def fontbook(c):
    c.rrect(96, 72, 416, 440, 40, ("v", "#49515e", "#1f242c"), shadow=(18, 0, 12, "#141920", 0.38),
            outline=(255, 255, 255, 60), outline_w=3)
    c.text((256, 232), "Aa", 162, ("v", "#ffffff", "#cdd5df"), "serif", shadow=(5, 0, 4, "#000000", 0.25))
    for i, col in enumerate(["#ff6b6b", "#ffd166", "#4ade80", "#60a5fa"]):
        c.rrect(132 + i * 64, 356, 180 + i * 64, 382, 8, col)


@bg("#ffb23e", "#f07800", radius=112)
def help(c):
    for i in range(12):
        a = math.pi * 2 * i / 12
        c.line([(256 + math.cos(a) * 158, 208 + math.sin(a) * 158),
                (256 + math.cos(a) * 204, 208 + math.sin(a) * 204)], (255, 255, 255, 220), 13)
    c.circle(256, 200, 118, ("v", "#ffffff", "#ffe9a8"), shadow=(10, 0, 8, "#7a3a00", 0.30))
    c.poly([(196, 304), (316, 304), (300, 352), (212, 352)], ("#fff5d6", "#e8c97a"),
           shadow=(8, 0, 5, "#7a3a00", 0.25))
    for y in (372, 394, 416):
        c.rrect(210, y, 302, y + 12, 6, ("#fff9e8", "#d9b96b"))
    # filament
    c.line([(218, 240), (236, 190), (256, 224), (276, 178), (296, 232)], "#ffb000", 11)


@bg("#232d3b", "#0e141d", radius=112)
def imagecapture(c):
    c.rrect(118, 112, 394, 168, 26, ("#728297", "#3f4d60"), shadow=(8, 0, 5, "#000000", 0.30))
    c.rrect(66, 158, 446, 390, 50, ("v", "#8091a7", "#334254"), shadow=(20, 0, 14, "#000000", 0.48),
            outline=(255, 255, 255, 80), outline_w=3)
    c.circle(256, 274, 112, ("d", "#c8d4e2", "#4f6076"))
    c.circle(256, 274, 84, ("d", "#223247", "#0d1726"))
    c.circle(256, 274, 56, ("d", "#4a7fd6", "#162b4d"))
    c.circle(236, 252, 20, (255, 255, 255, 170))
    c.circle(392, 200, 16, "#ff5b52")
    c.rrect(92, 192, 132, 214, 8, (255, 255, 255, 90))


@bg("#ff5e8a", "#d31245", radius=112)
def music(c):
    c.circle(256, 256, 172, (255, 255, 255, 28))
    # beamed notes
    shadow = (9, 0, 7, "#6b0a25", 0.35)
    c.rrect(190, 150, 214, 338, 10, "#ffffff", shadow=shadow)
    c.rrect(330, 124, 354, 312, 10, "#ffffff", shadow=shadow)
    c.poly([(190, 150), (354, 106), (354, 152), (190, 196)], "#ffffff", shadow=shadow)
    c.ellipse(164, 344, 46, 34, "#ffffff", shadow=shadow)
    c.ellipse(304, 318, 46, 34, "#ffffff", shadow=shadow)
    c.ellipse(164, 344, 22, 17, "#ff8fa8")
    c.ellipse(304, 318, 22, 17, "#ff8fa8")


@bg("#ffffff", "#efe7d8", radius=112)
def notes(c):
    # yellow header
    c.rrect(72, 48, 440, 462, 48, ("v", "#fffdf8", "#f0e9dc"), shadow=(20, 0, 14, "#4a3b20", 0.25))
    c.rrect(72, 48, 440, 188, 48, ("v", "#ffd953", "#f3a400"))
    c.rrect(72, 140, 440, 200, 0, ("#ffd147", "#f3a400"))
    c.rrect(72, 188, 440, 204, 0, (0, 0, 0, 28))
    # checklist lines
    c.circle(140, 268, 22, ("#ffb21a", "#f08a00"))
    c.line([(129, 268), (138, 278), (152, 258)], "#ffffff", 7)
    c.rrect(178, 258, 392, 278, 10, "#c4c0b6")
    for y in (322, 366, 410):
        c.circle(140, y, 17, None)
        c.circle(140, y, 17, "#d9d3c6", outline="#b9b2a4", outline_w=3)
        c.rrect(178, y - 9, 392 if y != 366 else 330, y + 9, 9, "#cfc9bd")
    # gloss top strip
    c.rrect(86, 62, 426, 104, 26, (255, 255, 255, 55))


@bg("#f8fafc", "#e5ecf4", radius=112)
def passwords(c):
    # keyring
    c.circle(256, 128, 68, ("d", "#eef2f7", "#9ba8b8"))

    def key(c2, col1, col2, ang, ox, oy):
        sub = Canvas()
        sub.circle(ox, oy, 50, ("d", col1, col2), shadow=(8, 0, 5, "#1a2b3d", 0.30))
        sub.circle(ox, oy, 20, "#f8fafc")
        sub.rrect(ox - 16, oy + 36, ox + 16, oy + 206, 12, ("v", col1, col2), shadow=(8, 0, 5, "#1a2b3d", 0.28))
        sub.rrect(ox, oy + 146, ox + 48, oy + 174, 8, ("v", col1, col2))
        sub.rrect(ox, oy + 184, ox + 34, oy + 210, 8, ("v", col1, col2))
        layer = sub.im.rotate(ang, resample=Image.BICUBIC, center=(ox * K, oy * K))
        c.add_layer(layer, (10, 0, 6, "#13293d", 0.22))

    # erase ring inside with outer tile look by drawing a white circle over it then keys on top
    c.circle(256, 128, 38, (255, 255, 255, 235))
    key(c, "#ffd15c", "#e09300", 28, 166, 196)
    key(c, "#69e08f", "#12934c", -14, 278, 184)
    key(c, "#ff7a6b", "#d62839", 8, 400, 204)


@bg("#f8fafc", "#e4eaf2", radius=112)
def photos(c):
    # two fanned photo prints: a daylight landscape behind and a sunset in front
    def card(sub, x0, y0, x1, y1, top, bottom, sun, hills):
        sub.rrect(x0, y0, x1, y1, 26, ("#ffffff", "#eef2f7"))
        sub.rrect(x0 + 16, y0 + 16, x1 - 16, y1 - 16, 14, ("v", top, bottom))
        sub.circle(sun[0], sun[1], sun[2], "#fff6c2")
        sub.poly(hills, ("#2f9a5f", "#165f3c"))
        # bottom crop line to keep hills inside the print
        sub.rrect(x0 + 16, y1 - 42, x1 - 16, y1 - 16, 10, ("#2f9a5f", "#165f3c"))

    def back(sub):
        card(sub, 118, 106, 382, 348, "#7fd0ff", "#e7f7ff", (312, 166, 28),
             [(134, 316), (190, 228), (246, 280), (300, 222), (366, 314)])

    def front(sub):
        card(sub, 130, 164, 394, 414, "#ffac6b", "#ff6b8a", (206, 224, 32),
             [(146, 382), (206, 300), (262, 350), (316, 288), (378, 382)])

    c.rotated_layer(back, -10, 256, 256, shadow=(14, 0, 10, "#1b2a3a", 0.30))
    c.rotated_layer(front, 8, 256, 256, shadow=(16, 0, 12, "#1b2a3a", 0.34))
    # a small colour chip for the library
    for i, col in enumerate(["#ff5a5f", "#ff9f0a", "#34c759", "#0a84ff"]):
        c.circle(100 + i * 0 - 0, 420, 0, col) if False else None


@bg("#e9f4ff", "#c2ddf8", radius=112)
def preview(c):
    c.rrect(70, 82, 386, 344, 28, ("#ffffff", "#e9eef5"), shadow=(18, 0, 12, "#16324f", 0.30))
    # photo inside
    c.rrect(90, 102, 366, 324, 16, ("v", "#7fc8ff", "#e9f7ff"))
    c.circle(300, 154, 34, "#ffe45c")
    c.poly([(90, 284), (176, 190), (246, 250), (306, 206), (366, 270), (366, 324), (90, 324)],
           ("#45b06d", "#217a4a"))
    # magnifier
    c.circle(342, 314, 92, ("#d8f0ff", "#8ec5f2"), shadow=(14, 0, 10, "#102a47", 0.35), opacity=0.82)
    c.circle(342, 314, 92, None, outline=("#2d7bd6", "#12488e"), outline_w=18)
    c.circle(342, 314, 92, "#ffffff", outline=(255, 255, 255, 180), outline_w=4)
    c.line([(408, 380), (470, 438)], ("#2d7bd6", "#12488e"), 26)
    c.line([(316, 290), (302, 304)], (255, 255, 255, 170), 10)


@bg("#ffffff", "#eef0f3", radius=112)
def reminders(c):
    rows = [(170, "#2f8cff", True, 330), (256, "#ff453a", False, 270), (342, "#ff9f0a", False, 300)]
    for y, col, checked, width in rows:
        c.circle(132, y, 27, ("d", col, mix(col, "#000000", 0.20)), shadow=(5, 0, 3, "#1b2530", 0.20))
        if checked:
            c.line([(120, y + 1), (130, y + 11), (146, y - 8)], "#ffffff", 7)
        c.rrect(186, y - 13, 186 + width, y + 13, 13, "#d9dde4")
        c.rrect(186, y - 13, 186 + width * 0.24, y + 13, 13, "#c4cad4")


@bg("#eff4fa", "#cbd9e8", radius=112)
def screenshot(c):
    # viewfinder corner brackets
    L = 86
    for sx, sy, x, y, dx, dy in [(1, 1, 118, 118, 1, 1), (-1, 1, 394, 118, -1, 1),
                                  (1, -1, 118, 394, 1, -1), (-1, -1, 394, 394, -1, -1)]:
        c.line([(x + dx * L, y), (x, y), (x, y + dy * L)], ("#26303d", "#141a22"), 24)
    c.circle(256, 256, 62, (255, 255, 255, 150), outline=("#2b8cff", "#0d5dc4"), outline_w=14)
    c.circle(256, 256, 16, "#0d5dc4")
    for dx, dy in [(0, -78), (78, 0), (0, 78), (-78, 0)]:
        c.line([(256 + dx * 0.78, 256 + dy * 0.78), (256 + dx, 256 + dy)], "#0d5dc4", 8)
    c.circle(420, 420, 12, "#ff5b52")


@bg("#2b303c", "#11151d", radius=112)
def systeminformation(c):
    # chip pins
    for i in range(7):
        p = 140 + i * 38
        c.rrect(p, 84, p + 18, 138, 6, ("#ffe08a", "#b8860b"))
        c.rrect(p, 374, p + 18, 428, 6, ("#ffe08a", "#b8860b"))
        c.rrect(84, p, 138, p + 18, 6, ("#ffe08a", "#b8860b"))
        c.rrect(374, p, 428, p + 18, 6, ("#ffe08a", "#b8860b"))
    c.rrect(116, 116, 396, 396, 40, ("v", "#3a4354", "#1b212c"), shadow=(16, 0, 10, "#000000", 0.45),
            outline=(255, 255, 255, 55), outline_w=3)
    c.rrect(150, 150, 362, 362, 28, ("d", "#2b3444", "#151b25"), outline=("#2b8cff", "#0d5dc4"), outline_w=8)
    c.text((256, 246), "i", 172, ("v", "#ffffff", "#b9d6ff"), "sans")
    c.circle(256, 330, 10, "#57b0ff")


@bg("#1d2025", "#0a0c10", radius=112)
def terminal(c):
    c.text((206, 252), ">", 190, ("v", "#ffffff", "#cdd5df"), "mono", shadow=(6, 0, 4, "#000000", 0.35))
    c.rrect(296, 322, 388, 344, 11, ("#7dd3fc", "#38bdf8"), shadow=(5, 0, 4, "#000000", 0.35))


@bg("#fffdf8", "#eee9df", radius=112)
def textedit(c):
    c.rrect(94, 64, 418, 450, 30, ("#ffffff", "#faf7ef"), shadow=(18, 0, 12, "#3a3323", 0.28),
            outline=(160, 150, 130, 70), outline_w=2)
    for y in range(142, 410, 48):
        c.rrect(128, y, 390, y + 7, 3, "#c3d0df")
    c.rrect(166, 116, 172, 412, 3, "#f27a7a")
    # text strokes
    for y, x1 in [(125, 340), (197, 300), (245, 366), (293, 330), (341, 370), (389, 260)]:
        c.rrect(190, y, x1, y + 14, 7, "#788696")
    # yellow highlight on one line
    c.rrect(184, 240, 370, 268, 8, (255, 225, 80, 150))


@bg("#6b5cf6", "#2b1bd1", radius=112)
def videoplayer(c):
    c.rrect(72, 118, 440, 394, 40, ("#ffffff", "#dfe5ef"), shadow=(18, 0, 12, "#12074a", 0.38),
            outline=(255, 255, 255, 120), outline_w=3)
    c.rrect(92, 138, 420, 374, 26, ("d", "#1c2a55", "#0e1430"))
    c.poly([(212, 204), (212, 308), (318, 256)], ("v", "#ffffff", "#d9e3f2"),
           shadow=(8, 0, 6, "#000000", 0.35))
    for x in (132, 380):
        for y in (184, 240, 296, 348):
            c.rrect(x - 12, y - 10, x + 12, y + 10, 4, (255, 255, 255, 110))


@bg("#24262e", "#0d0f14", radius=112)
def voicememos(c):
    heights = [46, 96, 150, 86, 188, 132, 232, 170, 260, 196, 218, 302, 168, 244, 132, 196, 88, 156, 72, 108, 44]
    for i, h in enumerate(heights):
        x = 82 + i * 17.2
        col = ("v", "#ffb86b", "#ff5d5d") if h > 140 else ("v", "#ff8a80", "#ff4d6d")
        c.rrect(x, 256 - h / 2, x + 10, 256 + h / 2, 5, col, shadow=(4, 0, 3, "#3a0d12", 0.25))
    c.circle(256, 424, 22, ("d", "#ff7676", "#e2262f"), shadow=(5, 0, 4, "#000000", 0.35))
    c.circle(256, 424, 9, "#ffffff")


@bg("#4ba9ff", "#1463c6", radius=112)
def weather(c):
    # sun
    c.circle(188, 190, 92, ("d", "#fff3a1", "#ffb300"), shadow=(10, 0, 8, "#0b3b78", 0.30))
    for i in range(10):
        a = math.pi * 2 * i / 10
        c.line([(188 + math.cos(a) * 112, 190 + math.sin(a) * 112),
                (188 + math.cos(a) * 140, 190 + math.sin(a) * 140)], (255, 226, 120, 210), 13)
    # cloud
    sh = (14, 0, 10, "#0a2f63", 0.30)
    c.circle(216, 300, 86, ("v", "#ffffff", "#dce9f8"), shadow=sh)
    c.circle(304, 270, 108, ("v", "#ffffff", "#dce9f8"), shadow=sh)
    c.circle(376, 316, 74, ("v", "#ffffff", "#dce9f8"), shadow=sh)
    c.rrect(138, 300, 430, 386, 42, ("v", "#ffffff", "#dce9f8"), shadow=sh)
    c.circle(304, 250, 84, (255, 255, 255, 80))


@bg("#f0f8ff", "#cfe6ff", radius=112)
def browser(c):
    c.circle(256, 256, 188, ("d", "#59b6ff", "#0b63dc"), shadow=(18, 0, 12, "#0b356b", 0.32),
             outline=(255, 255, 255, 160), outline_w=5)
    c.circle(256, 256, 162, ("d", "#ffffff", "#e8f2fd"))
    for i in range(48):
        a = math.pi * 2 * i / 48
        if i % 4 == 0:
            c.line([(256 + math.cos(a) * 138, 256 + math.sin(a) * 138),
                    (256 + math.cos(a) * 156, 256 + math.sin(a) * 156)], "#26303c", 5)
        else:
            c.line([(256 + math.cos(a) * 146, 256 + math.sin(a) * 146),
                    (256 + math.cos(a) * 156, 256 + math.sin(a) * 156)], "#9aa6b5", 2)
    # compass rose
    for ang, r, col in [(0, 110, "#8fbcf0"), (90, 110, "#8fbcf0"), (180, 110, "#8fbcf0"), (270, 110, "#8fbcf0")]:
        a = math.radians(ang)
        c.poly([(256 + math.cos(a) * r, 256 + math.sin(a) * r),
                (256 + math.cos(a + 0.38) * 26, 256 + math.sin(a + 0.38) * 26),
                (256 + math.cos(a - 0.38) * 26, 256 + math.sin(a - 0.38) * 26)], col)
    # red/white needle pointing north-east
    a = math.radians(-45)
    tip = (256 + math.cos(a) * 142, 256 + math.sin(a) * 142)
    tail = (256 - math.cos(a) * 142, 256 - math.sin(a) * 142)
    left = (256 + math.cos(a + 1.57) * 32, 256 + math.sin(a + 1.57) * 32)
    right = (256 + math.cos(a - 1.57) * 32, 256 + math.sin(a - 1.57) * 32)
    c.poly([tip, left, right], ("#ff6b5e", "#d62828"), shadow=(6, 0, 4, "#10253d", 0.25))
    c.poly([tail, left, right], ("#ffffff", "#d9e2ee"), shadow=(6, 0, 4, "#10253d", 0.25))
    c.circle(256, 256, 15, ("#f4f7fb", "#b9c6d6"))


@bg("#3f444e", "#1d2128", radius=112)
def calculator(c):
    c.rrect(74, 44, 438, 468, 56, ("v", "#3a3f48", "#1b1f25"), shadow=(20, 0, 14, "#000000", 0.42),
            outline=(255, 255, 255, 55), outline_w=3)
    c.rrect(104, 78, 408, 166, 26, ("#151a20", "#20262e"), outline=(255, 255, 255, 25), outline_w=2)
    c.text((380, 122), "1280", 66, ("#d8ffe8", "#8ff0b8"), "sans", anchor="rm")
    labels = [["C", "±", "%", "÷"], ["7", "8", "9", "×"], ["4", "5", "6", "−"],
              ["1", "2", "3", "+"], ["0", ".", "=", ""]]
    x0, y0 = 118, 196
    bw, bh, gap = 68, 48, 12
    for r, row in enumerate(labels):
        for col, lab in enumerate(row):
            if not lab and r == 4:
                continue
            x = x0 + col * (bw + gap)
            y = y0 + r * (bh + gap)
            op = col == 3
            if lab == "=" and r == 4:
                fill = ("#ff9f0a", "#e27700")
            elif r == 0:
                fill = ("#aeb6c2", "#7f8895")
            elif op:
                fill = ("#ffb23e", "#f08a00")
            else:
                fill = ("#59616d", "#3a414b")
            c.rrect(x, y, x + bw, y + bh, 18, fill, outline=(255, 255, 255, 35), outline_w=2)
            if lab:
                txtcol = "#ffffff" if r != 0 else "#1b1f25"
                c.text((x + bw / 2, y + bh / 2 - 1), lab, 28, txtcol, "sans")


@bg("#e5e8ee", "#c4cad4", radius=112)
def apps(c):
    cols = [
        ("#ff6b6b", "#d62839"), ("#ffb347", "#f08a00"), ("#ffe066", "#f2b900"),
        ("#4dd47a", "#149a4a"), ("#56c8ff", "#0d7cdf"), ("#7c7cff", "#4338ca"),
        ("#ff8fc7", "#db2777"), ("#b58cff", "#7c3aed"), ("#4fd1c5", "#0f8f85"),
    ]
    n = 0
    for r in range(3):
        for col in range(3):
            x = 104 + col * 106
            y = 104 + r * 106
            col1, col2 = cols[n]
            c.rrect(x, y, x + 84, y + 84, 23, ("v", col1, col2), shadow=(9, 0, 5, "#1a2430", 0.28),
                    outline=(255, 255, 255, 100), outline_w=2)
            c.rrect(x + 12, y + 10, x + 72, y + 28, 10, (255, 255, 255, 65))
            n += 1


@bg("#ff8a3d", "#ef5e00", radius=112)
def store(c):
    # bag body
    c.poly([(128, 166), (384, 166), (414, 436), (98, 436)], ("v", "#ffffff", "#dbe8f8"),
           shadow=(18, 0, 12, "#7a2f00", 0.35), outline=(255, 255, 255, 170), outline_w=3)
    # handle
    c.arc(256, 166, 76, 180, 360, ("#ffffff", "#cfe0f4"), 24, shadow=(8, 0, 6, "#7a2f00", 0.25))
    # wave mark on bag
    c.line([(164, 322), (206, 292), (248, 330), (290, 288), (332, 318), (366, 296)], "#2b8cff", 16)
    c.line([(164, 322), (206, 292), (248, 330), (290, 288), (332, 318), (366, 296)], "#2b8cff", 16)
    c.circle(256, 250, 20, ("#2b8cff", "#0d5dc4"))


@bg("#1c222c", "#0b0e14", radius=112)
def activitymonitor(c):
    for y in range(100, 430, 44):
        c.rrect(74, y, 438, y + 2, 1, (80, 220, 180, 35))
    for x in range(104, 440, 56):
        c.rrect(x, 84, x + 2, 430, 1, (80, 220, 180, 30))
    pts = [(72, 286), (124, 286), (154, 236), (188, 356), (222, 176), (262, 334), (296, 256),
           (338, 256), (384, 296), (440, 296)]
    c.line(pts, ("#6ef2b4", "#22c58b"), 13, shadow=(12, 0, 0, "#10b981", 0.55))
    c.line(pts, (210, 255, 232, 220), 4)
    c.circle(440, 296, 11, "#ffe066")


def folder_image():
    return folder()


ICONS = {
    "activitymonitor": activitymonitor,
    "apps": apps,
    "browser": browser,
    "calculator": calculator,
    "calendar": calendar,
    "clock": clock,
    "console": console,
    "contacts": contacts,
    "dictionary": dictionary,
    "diskutility": diskutility,
    "downloads": downloads,
    "files": files,
    "folder": folder,
    "fontbook": fontbook,
    "help": help,
    "imagecapture": imagecapture,
    "music": music,
    "notes": notes,
    "passwords": passwords,
    "photos": photos,
    "preview": preview,
    "reminders": reminders,
    "screenshot": screenshot,
    "settings": settings,
    "stickies": None,
    "store": store,
    "systeminformation": systeminformation,
    "terminal": terminal,
    "textedit": textedit,
    "trash": trash,
    "videoplayer": videoplayer,
    "voicememos": voicememos,
    "weather": weather,
}


@bg("#fffaf0", "#eadfca", radius=112)
def stickies(c):
    def note(col, lines=3):
        sub = Canvas()
        sub.rrect(136, 128, 376, 368, 14, ("v", mix(col, "#ffffff", 0.22), col),
                  shadow=(10, 0, 7, "#4a3a1a", 0.28))
        for i in range(lines):
            sub.rrect(166, 220 + i * 38, 336 - (i % 2) * 40, 232 + i * 38, 6, (255, 255, 255, 110))
        sub.poly([(376, 128), (376, 186), (318, 128)], mix(col, "#000000", 0.16))
        return sub.im

    # back pink, middle blue, front yellow
    for col, ang in [("#ff8fb3", 12), ("#77c6ff", -10), ("#ffe066", 3)]:
        layer = note(col)
        # rotate around bottom center so they fan from the pin
        layer = layer.rotate(ang, resample=Image.BICUBIC, center=(256 * K, 420 * K))
        c.add_layer(layer, (12, 0, 9, "#3a2a10", 0.28))
    c.circle(256, 132, 17, ("#ff6945", "#d6351d"), shadow=(5, 0, 3, "#3a1a0a", 0.30))
    c.circle(250, 126, 5, (255, 255, 255, 180))


ICONS["stickies"] = stickies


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
            dst = os.path.join(out_dir, subset, name + ".png")
            im.save(dst, optimize=True)
            print("wrote", dst)


if __name__ == "__main__":
    wanted = sys.argv[1:] or list(ICONS)
    generate(wanted, os.path.join(HERE, "kit"))
