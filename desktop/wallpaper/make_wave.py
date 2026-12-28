#!/usr/bin/env python3
"""Draws WaveOS's wave wallpapers: the light and the dark picture, and the login background.

The picture is a field of flowing silk ribbons: translucent bands of colour whose edges are
smooth weaving curves, each layer a little deeper than the one above it, with fine threads of
light along some of the crests and a few soft lights drifting over them. The light one is
daylight over the sea in WaveOS's blue, with a warm haze in the top-left corner; the dark one
is night, navy into violet with a magenta and a teal glow. The login background is the light
one again, at the size the login and lock screens ask for.

Everything is worked out in floating point on a grid, so the gradients are smooth at any
size; the picture is drawn smaller than its final size and scaled up to it.

    python3 desktop/wallpaper/make_wave.py

Writes:
    desktop/wallpaper/images/6016x6016.jpg            the light wallpaper, 6016 by 6016
    desktop/wallpaper/images_dark/6016x6016.jpg       the dark one
    login/interface/backgrounds/default.jpg           the light one, 2560 by 2560

Needs numpy and pillow.
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))

# The size each picture is drawn at, measured across, before it is scaled to its final size.
WORK = 2000
SEED = 11


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gradient(field, stops):
    """A colour for each place in a field, from (position, (r, g, b)) stops, blended smoothly."""
    out = np.empty(field.shape + (3,), np.float32)
    positions = np.array([stop[0] for stop in stops], np.float32)
    for channel in range(3):
        values = np.array([stop[1][channel] for stop in stops], np.float32)
        out[..., channel] = np.interp(field, positions, values)
    return out


def mix(colour, toward, amount):
    toward = np.asarray(toward, np.float32)
    return colour * (1.0 - amount[..., None]) + toward[None, None, :] * amount[..., None]


def render(size, dark):
    """The picture as floats, rows of red, green and blue, each from 0 to 1."""
    rows, columns = np.mgrid[0:size, 0:size].astype(np.float32)
    x = (columns + 0.5) / size * 2.0 - 1.0
    y = (rows + 0.5) / size * 2.0 - 1.0

    # The ground: a sky that runs from the top of the picture to the bottom, slanting a little
    # from the top-left to the bottom-right.
    across = y * 0.92 + x * 0.10
    if not dark:
        picture = gradient(across, [
            (-1.0, (0.84, 0.95, 1.00)),
            (-0.55, (0.60, 0.84, 0.99)),
            (-0.10, (0.30, 0.62, 0.95)),
            (0.35, (0.10, 0.38, 0.88)),
            (0.75, (0.03, 0.19, 0.68)),
            (1.0, (0.012, 0.085, 0.38)),
        ])
        # A warm haze in the top-left corner, and a cool one in the top-right.
        haze = np.exp(-(((x + 0.72) ** 2 + (y + 0.85) ** 2) / 0.95))
        picture = mix(picture, (1.0, 0.93, 0.80), haze * 0.62)
        cool = np.exp(-(((x - 0.8) ** 2 + (y + 0.8) ** 2) / 0.8))
        picture = mix(picture, (0.78, 0.96, 1.0), cool * 0.24)
    else:
        picture = gradient(across, [
            (-1.0, (0.012, 0.014, 0.075)),
            (-0.5, (0.03, 0.045, 0.22)),
            (0.0, (0.06, 0.06, 0.38)),
            (0.5, (0.10, 0.05, 0.36)),
            (1.0, (0.025, 0.015, 0.12)),
        ])
        # A violet glow from the bottom-left, and a teal one from the top-right.
        violet = np.exp(-(((x + 0.75) ** 2 + (y - 0.65) ** 2) / 1.1))
        picture = mix(picture, (0.32, 0.12, 0.78), violet * 0.5)
        teal = np.exp(-(((x - 0.85) ** 2 + (y + 0.75) ** 2) / 0.9))
        picture = mix(picture, (0.05, 0.45, 0.62), teal * 0.38)

    def add_ribbon(base, tilt, amp, freq, phase, amp2, freq2, phase2, top, bottom,
                   alpha_top, alpha_bottom, rim_colour, rim_strength, rim_width, depth, shadow):
        """A translucent band hanging below a weaving curve, with a bright rim and a soft shade."""
        nonlocal picture
        curve = (base + tilt * x + amp * np.sin(freq * x + phase)
                 + amp2 * np.sin(freq2 * x + phase2))
        below = y - curve
        inside = smoothstep(-0.0035, 0.0035, below)
        down = smoothstep(0.0, depth, below)
        colour = (np.asarray(top, np.float32)[None, None, :] * (1.0 - down)[..., None]
                  + np.asarray(bottom, np.float32)[None, None, :] * down[..., None])
        alpha = alpha_top * (1.0 - down) + alpha_bottom * down
        cover = inside * alpha
        picture = picture * (1.0 - cover[..., None]) + colour * cover[..., None]
        # The bright rim along the crest, slightly inside it.
        rim = np.exp(-((below - rim_width * 0.25) / rim_width) ** 2)
        picture = picture + (rim * rim_strength)[..., None] * np.asarray(rim_colour, np.float32)[None, None, :]
        # A soft darker line just under the rim, which gives the band its fold.
        shade = np.exp(-((below - 0.04) / 0.032) ** 2)
        picture = picture * (1.0 - (shade * shadow)[..., None])

    def add_thread(base, tilt, amp, freq, phase, amp2, freq2, phase2, offset, width, strength, colour):
        nonlocal picture
        curve = (base + tilt * x + amp * np.sin(freq * x + phase)
                 + amp2 * np.sin(freq2 * x + phase2) + offset)
        light = np.exp(-((y - curve) / width) ** 2)
        picture = picture + (light * strength)[..., None] * np.asarray(colour, np.float32)[None, None, :]

    if not dark:
        # Far, pale ribbons first; the nearer ones, lower down, are deeper and more solid.
        add_ribbon(-0.30, 0.18, 0.16, 1.25, 0.4, 0.05, 3.1, 1.0,
                   (0.96, 0.99, 1.0), (0.62, 0.86, 1.0), 0.62, 0.10,
                   (1.0, 1.0, 1.0), 0.34, 0.012, 0.42, 0.10)
        add_ribbon(-0.12, -0.22, 0.20, 1.05, 2.3, 0.06, 2.4, 0.3,
                   (0.52, 0.86, 1.0), (0.13, 0.48, 0.95), 0.72, 0.14,
                   (0.92, 1.0, 1.0), 0.40, 0.011, 0.46, 0.14)
        add_ribbon(0.10, 0.26, 0.21, 1.15, 4.2, 0.06, 2.7, 2.0,
                   (0.18, 0.62, 0.99), (0.07, 0.25, 0.80), 0.80, 0.20,
                   (0.80, 0.97, 1.0), 0.46, 0.010, 0.50, 0.18)
        add_ribbon(0.34, -0.20, 0.19, 0.95, 0.9, 0.05, 2.2, 1.5,
                   (0.10, 0.36, 0.94), (0.03, 0.13, 0.62), 0.86, 0.26,
                   (0.70, 0.92, 1.0), 0.52, 0.009, 0.55, 0.22)
        add_ribbon(0.60, 0.16, 0.17, 1.10, 3.3, 0.04, 2.9, 0.6,
                   (0.06, 0.20, 0.80), (0.015, 0.07, 0.46), 0.90, 0.35,
                   (0.55, 0.84, 1.0), 0.40, 0.008, 0.50, 0.22)
        add_thread(-0.12, -0.22, 0.20, 1.05, 2.3, 0.06, 2.4, 0.3, -0.030, 0.0035, 0.55, (1.0, 1.0, 1.0))
        add_thread(0.34, -0.20, 0.19, 0.95, 0.9, 0.05, 2.2, 1.5, -0.035, 0.0030, 0.50, (0.88, 0.98, 1.0))
        add_thread(0.10, 0.26, 0.21, 1.15, 4.2, 0.06, 2.7, 2.0, -0.028, 0.0030, 0.35, (0.90, 1.0, 1.0))
    else:
        add_ribbon(-0.34, 0.20, 0.16, 1.25, 0.7, 0.05, 3.0, 0.4,
                   (0.16, 0.30, 0.78), (0.05, 0.06, 0.34), 0.55, 0.08,
                   (0.40, 0.72, 1.0), 0.34, 0.011, 0.40, 0.10)
        add_ribbon(-0.14, -0.22, 0.20, 1.05, 2.5, 0.06, 2.5, 0.9,
                   (0.26, 0.20, 0.86), (0.06, 0.05, 0.36), 0.68, 0.12,
                   (0.62, 0.50, 1.0), 0.46, 0.010, 0.46, 0.14)
        add_ribbon(0.08, 0.26, 0.21, 1.12, 4.0, 0.06, 2.8, 2.1,
                   (0.14, 0.12, 0.62), (0.04, 0.03, 0.24), 0.78, 0.18,
                   (0.30, 0.78, 1.0), 0.58, 0.009, 0.50, 0.20)
        add_ribbon(0.33, -0.20, 0.19, 0.96, 1.1, 0.05, 2.3, 1.6,
                   (0.36, 0.14, 0.62), (0.05, 0.03, 0.22), 0.86, 0.24,
                   (0.80, 0.42, 1.0), 0.52, 0.009, 0.55, 0.22)
        add_ribbon(0.60, 0.16, 0.17, 1.08, 3.2, 0.04, 2.9, 0.5,
                   (0.09, 0.07, 0.42), (0.015, 0.012, 0.10), 0.92, 0.40,
                   (0.30, 0.55, 1.0), 0.36, 0.008, 0.50, 0.22)
        add_thread(-0.14, -0.22, 0.20, 1.05, 2.5, 0.06, 2.5, 0.9, -0.030, 0.0035, 0.65, (0.78, 0.62, 1.0))
        add_thread(0.33, -0.20, 0.19, 0.96, 1.1, 0.05, 2.3, 1.6, -0.035, 0.0030, 0.55, (0.45, 0.85, 1.0))
        add_thread(0.08, 0.26, 0.21, 1.12, 4.0, 0.06, 2.8, 2.1, -0.028, 0.0030, 0.45, (0.55, 0.75, 1.0))

    # Soft lights drifting over the picture; fewer and fainter by day.
    random = np.random.default_rng(SEED)
    count = 46 if dark else 20
    for _ in range(count):
        centre_x = random.uniform(-1.0, 1.0)
        centre_y = random.uniform(-1.0, 1.0)
        radius = random.uniform(0.010, 0.045)
        glow = np.exp(-(((x - centre_x) ** 2 + (y - centre_y) ** 2) / (radius * radius)))
        if dark:
            colour = [(0.55, 0.85, 1.0), (0.75, 0.60, 1.0), (1.0, 0.75, 0.95)][random.integers(0, 3)]
            strength = random.uniform(0.10, 0.45)
        else:
            colour = (1.0, 1.0, 1.0)
            strength = random.uniform(0.05, 0.17)
        picture = picture + (glow * strength)[..., None] * np.asarray(colour, np.float32)[None, None, :]

    return np.clip(picture, 0.0, 1.0)


def picture(size, dark):
    """The picture at its final size, as an RGB image."""
    drawn = render(WORK, dark)
    small = Image.fromarray((drawn * 255.0 + 0.5).astype(np.uint8), "RGB")
    if size == WORK:
        return small
    return small.resize((size, size), Image.Resampling.LANCZOS)


def save(image, path, quality=86):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, "JPEG", quality=quality, optimize=True, progressive=True, subsampling=1)
    print(path, image.size, os.path.getsize(path) // 1024, "KiB")


def main():
    light = picture(6016, False)
    save(light, os.path.join(HERE, "images", "6016x6016.jpg"))
    save(picture(6016, True), os.path.join(HERE, "images_dark", "6016x6016.jpg"))
    save(light.resize((2560, 2560), Image.Resampling.LANCZOS),
         os.path.join(ROOT, "system", "login", "interface", "backgrounds", "default.jpg"), quality=88)


if __name__ == "__main__":
    main()
