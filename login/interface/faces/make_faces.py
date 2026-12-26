#!/usr/bin/env python3
"""Draws WaveOS's stand-in faces: face-1.png to face-15.png, each 512 by 512.

An account with no picture of its own is given one of these, chosen by its name
(login/interface/components/Avatar.qml, shared/accounts). Each is WaveOS's own drawing: a
soft two-colour sky with a light behind it and layered wave bands rolling across it, one
palette per face so that any two accounts beside each other look different.

    python3 make_faces.py

Needs numpy and Pillow.
"""

import os

import numpy as np
from PIL import Image

SIZE = 512
DRAWN = 1024  # drawn twice as large and scaled down, for smooth edges
COUNT = 15

# One palette a face: the sky's two ends, the light, and the waves from back to front.
PALETTES = [
    # (sky top, sky bottom, light, wave tints back to front)
    ((14, 58, 120), (6, 132, 196), (255, 214, 140), [(40, 150, 230), (24, 108, 190), (10, 68, 140), (6, 42, 96)]),
    ((58, 28, 110), (128, 62, 190), (255, 190, 220), [(160, 96, 220), (108, 58, 180), (66, 34, 130), (36, 18, 84)]),
    ((6, 76, 84), (20, 156, 148), (240, 250, 170), [(70, 190, 170), (30, 150, 140), (12, 102, 104), (6, 62, 70)]),
    ((140, 44, 60), (232, 104, 84), (255, 224, 170), [(250, 140, 110), (216, 86, 84), (150, 48, 70), (86, 22, 50)]),
    ((118, 68, 10), (226, 150, 30), (255, 246, 200), [(250, 186, 70), (214, 136, 36), (150, 84, 18), (88, 44, 10)]),
    ((110, 26, 74), (214, 74, 128), (255, 210, 200), [(240, 120, 160), (200, 70, 120), (136, 34, 86), (78, 16, 50)]),
    ((8, 78, 58), (36, 160, 110), (226, 252, 196), [(86, 200, 140), (40, 152, 104), (16, 100, 72), (8, 58, 42)]),
    ((26, 32, 92), (72, 84, 176), (206, 220, 255), [(104, 118, 210), (66, 72, 160), (38, 40, 110), (20, 20, 62)]),
    ((40, 62, 112), (150, 120, 170), (255, 206, 180), [(170, 150, 210), (120, 110, 180), (72, 72, 132), (36, 40, 80)]),
    ((4, 62, 44), (10, 132, 92), (250, 240, 180), [(50, 170, 120), (16, 122, 88), (6, 80, 60), (4, 46, 36)]),
    ((38, 46, 66), (92, 112, 146), (236, 230, 200), [(116, 140, 180), (82, 102, 140), (54, 68, 100), (30, 38, 60)]),
    ((150, 52, 18), (242, 126, 44), (255, 234, 168), [(250, 156, 76), (222, 110, 44), (160, 64, 24), (96, 34, 14)]),
    ((84, 16, 80), (190, 48, 140), (255, 200, 226), [(222, 94, 170), (170, 50, 136), (114, 24, 94), (66, 10, 60)]),
    ((4, 66, 96), (28, 158, 190), (224, 252, 250), [(70, 190, 206), (28, 144, 174), (10, 98, 128), (6, 58, 80)]),
    ((66, 48, 122), (150, 110, 202), (255, 220, 192), [(190, 150, 226), (136, 98, 190), (88, 60, 140), (50, 32, 92)]),
]

# Prevents the same wave pattern twice: a fixed start for the pseudo-random draws.
SEED = 20261006


def draw(index):
    rng = np.random.default_rng(SEED + index)
    sky_top, sky_bottom, light, waves = PALETTES[index]
    n = DRAWN
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / (n - 1)

    # The sky: a diagonal gradient between its two colours.
    slant = float(rng.uniform(-0.25, 0.25))
    t = np.clip(0.72 * y + (0.28 + slant) * x + 0.0, 0.0, 1.0)
    top = np.array(sky_top, np.float32)
    bottom = np.array(sky_bottom, np.float32)
    picture = top[None, None, :] * (1.0 - t[..., None]) + bottom[None, None, :] * t[..., None]

    # A soft light behind the waves.
    cx, cy = float(rng.uniform(0.22, 0.78)), float(rng.uniform(0.16, 0.38))
    radius = float(rng.uniform(0.22, 0.34))
    glow = np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / (2.0 * radius * radius)))
    picture += (np.array(light, np.float32)[None, None, :] - picture) * (0.62 * glow[..., None])

    # The waves: broad bands from behind, each with a crest that moves sideways differently.
    bands = len(waves)
    for k in range(bands):
        base = 0.40 + 0.135 * k + float(rng.uniform(-0.025, 0.025))
        amp1 = float(rng.uniform(0.035, 0.075)) * (1.0 + 0.18 * k)
        freq1 = float(rng.uniform(0.9, 1.7)) * (2 * np.pi)
        phase1 = float(rng.uniform(0, 2 * np.pi))
        amp2 = amp1 * float(rng.uniform(0.25, 0.5))
        freq2 = freq1 * float(rng.uniform(1.7, 2.6))
        phase2 = float(rng.uniform(0, 2 * np.pi))
        crest = base + amp1 * np.sin(freq1 * x + phase1) + amp2 * np.sin(freq2 * x + phase2)
        below = np.clip((y - crest) / 0.004 + 0.5, 0.0, 1.0)  # a soft edge, about 2 pixels at 512
        colour = np.array(waves[k], np.float32)
        # The band is solid at its crest and lets the layers behind show a little lower down.
        depth = np.clip((y - crest) / 0.30, 0.0, 1.0)
        alpha = below * (0.92 - 0.16 * depth) * (0.90 if k < bands - 1 else 1.0)
        picture = picture * (1.0 - alpha[..., None]) + colour[None, None, :] * alpha[..., None]
        # A thin bright line along the top of each band.
        line = np.exp(-(((y - crest) / 0.0038) ** 2))
        picture += (np.array(light, np.float32)[None, None, :] - picture) * (0.42 * line[..., None])
        # A little lift just under the crest, where the light catches the water.
        sheen = np.exp(-(((y - crest - 0.028) / 0.03) ** 2)) * below
        picture += (np.array(light, np.float32)[None, None, :] - picture) * (0.10 * sheen[..., None])

    picture = np.clip(picture, 0, 255).astype(np.uint8)
    image = Image.fromarray(picture, "RGB").resize((SIZE, SIZE), Image.LANCZOS)
    return image


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    for i in range(COUNT):
        image = draw(i)
        path = os.path.join(here, "face-%d.png" % (i + 1))
        image.save(path, "PNG", optimize=True)
        print(path)


if __name__ == "__main__":
    main()
