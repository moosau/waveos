#!/usr/bin/env python3
"""Draws the two picture wallpapers that come with WaveOS: Dawn Tide and Mist Ridge.

Both are worked out in code, with numpy and pillow, so nothing in them belongs to anyone
else. Shown in Settings under Photos, and playable as a still desktop picture.

    Dawn Tide    the sun half set over the sea, a path of light across the water, a few
                 gulls in a violet-to-orange sky with the first stars still out.
    Mist Ridge   mountain ridges one behind the other in morning mist, the sun low behind
                 them, pines in the near corners.

Each is 1920 by 1280. Run from anywhere:

    python3 desktop/wallpaper/make_photos.py

Writes desktop/wallpaper/photos/Dawn Tide.jpg and Mist Ridge.jpg.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
WIDTH, HEIGHT = 1920, 1280


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gradient(field, stops):
    """A colour for each place in a field, from (position, (r, g, b)) stops, blended smoothly."""
    out = np.empty(field.shape + (3,), np.float32)
    positions = np.array([stop[0] for stop in stops], np.float32)
    for channel in range(3):
        out[..., channel] = np.interp(field, positions, np.array([stop[1][channel] for stop in stops], np.float32))
    return out


def grain(picture, random, amount):
    """A little fine grain, so the gradients do not band."""
    noise = random.normal(0.0, amount, picture.shape[:2]).astype(np.float32)
    return np.clip(picture + noise[..., None], 0.0, 1.0)


def to_image(picture):
    return Image.fromarray((picture * 255.0 + 0.5).astype(np.uint8), "RGB")


def dawn(width, height, seed=3):
    random = np.random.default_rng(seed)
    rows, columns = np.mgrid[0:height, 0:width].astype(np.float32)
    u = columns / (width - 1)
    v = rows / (height - 1)
    horizon = 0.60
    aspect = width / height

    # The sky, from the last of the night to the bright band at the horizon.
    sky_t = v / horizon
    picture = gradient(sky_t, [
        (0.0, (0.07, 0.10, 0.32)), (0.30, (0.20, 0.20, 0.52)), (0.55, (0.52, 0.28, 0.58)),
        (0.78, (0.93, 0.46, 0.46)), (0.92, (1.0, 0.66, 0.42)), (1.0, (1.0, 0.82, 0.55)),
    ])
    sun_x, sun_y = 0.60, horizon - 0.015
    distance = np.sqrt(((u - sun_x) * aspect) ** 2 + (v - sun_y) ** 2)
    glow = np.exp(-(distance / 0.42) ** 2) * 0.65 * np.exp(-(distance / 0.16) ** 2 * 0.6)
    halo = np.exp(-(distance / 0.20) ** 2)
    disc = smoothstep(0.046, 0.040, distance)
    picture = picture + (glow * 0.55)[..., None] * np.array([1.0, 0.62, 0.36], np.float32)
    picture = picture + (halo * 0.45)[..., None] * np.array([1.0, 0.80, 0.55], np.float32)
    picture = picture * (1.0 - disc[..., None]) + disc[..., None] * np.array([1.0, 0.95, 0.82], np.float32)

    # Thin streaks of cloud, warm near the horizon and cool higher up.
    for _ in range(11):
        cloud_y = random.uniform(0.10, horizon - 0.07)
        cloud_x = random.uniform(-0.15, 1.15)
        cloud_w = random.uniform(0.18, 0.5)
        cloud_h = random.uniform(0.012, 0.035)
        cloud = np.exp(-(((u - cloud_x) / cloud_w) ** 2 + ((v - cloud_y) / cloud_h) ** 2))
        warm = float(np.clip(1.0 - (horizon - cloud_y) / 0.5, 0.0, 1.0))
        colour = np.array([0.45, 0.30, 0.55]) * (1.0 - warm) + np.array([1.0, 0.62, 0.52]) * warm
        picture = picture * (1.0 - (cloud * 0.42)[..., None]) + colour[None, None, :] * (cloud * 0.42)[..., None]

    # The last stars, only in the top of the sky.
    star_zone = smoothstep(0.35, 0.05, sky_t)
    noise = random.normal(0.0, 1.0, (height, width)).astype(np.float32)
    picture = picture + (np.clip(noise - 2.0, 0.0, None) * 0.9 * star_zone)[..., None] * np.array([0.9, 0.9, 1.0], np.float32)

    # The sea: warm at the horizon, dark below, gentle long ripples catching the light.
    sea_v = np.clip((v - horizon) / (1.0 - horizon), 0.0, 1.0)
    sea = gradient(sea_v, [(0.0, (0.86, 0.55, 0.47)), (0.10, (0.55, 0.36, 0.50)),
                           (0.35, (0.16, 0.22, 0.46)), (1.0, (0.03, 0.07, 0.24))])
    ripple = np.sin(v * 260 + np.sin(u * 20 + v * 40) * 1.4) * 0.5 + 0.5
    sea = sea * (1.0 + (sea_v * 0.12 * (ripple - 0.5))[..., None])
    # The sun's path on the water: a widening column of gold, broken into glints.
    column_width = 0.06 + sea_v * 0.20
    column = np.exp(-(((u - sun_x) / column_width) ** 2)) * smoothstep(0.0, 0.04, sea_v)
    sparkle_wave = np.sin(v * (260 + sea_v * 420) + 1.8 * np.sin(u * 38 + sea_v * 9) + 0.8 * np.sin(u * 83 + 4))
    glints = np.clip(sparkle_wave, 0.0, 1.0) ** 4
    sparkle = np.clip(sea_v * 2.6, 0.0, 1.0) * (1.0 - sea_v * 0.55)
    gold = np.array([1.0, 0.72, 0.45], np.float32)
    sea = sea * (1.0 - (column * 0.42)[..., None]) + gold[None, None, :] * (column * 0.42)[..., None]
    sea = sea + (column * glints * sparkle * 0.42)[..., None] * np.array([1.0, 0.9, 0.72], np.float32)
    # Long, thin crests nearer the eye.
    for _ in range(26):
        cv = random.uniform(0.04, 1.0)
        cv = cv * cv * 0.9 + 0.02
        line_v = horizon + cv * (1.0 - horizon)
        amp = 0.0015 + cv * 0.004
        wave = (line_v + amp * np.sin(u * (5 + cv * 10) + random.uniform(0, 6.28))
                + amp * 0.5 * np.sin(u * (13 + cv * 20) + random.uniform(0, 6.28)))
        crest = np.exp(-((v - wave) / (0.0012 + cv * 0.002)) ** 2)
        fade = np.clip(np.sin(np.clip(u, 0.0, 1.0) * np.pi), 0.0, 1.0) ** 0.5 * random.uniform(0.05, 0.22)
        sea = sea + (crest * fade)[..., None] * np.array([0.85, 0.9, 1.0], np.float32)

    mask = smoothstep(horizon - 0.004, horizon + 0.004, v)
    picture = picture * (1.0 - mask[..., None]) + sea * mask[..., None]
    horizon_glow = np.exp(-((v - horizon) / 0.009) ** 2) * 0.32
    picture = picture + horizon_glow[..., None] * np.array([1.0, 0.72, 0.5], np.float32)

    # Gulls: two arched wings each, small and dark against the sky.
    birds = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(birds)
    scale = height / 1280.0

    def gull(cx, cy, s):
        for side in (-1, 1):
            points = []
            for t in np.linspace(0.0, 1.0, 31):
                px = cx + side * s * t
                py = cy - s * 0.62 * np.sin(t * np.pi) * t ** 0.25 + s * 0.10 * t
                points.append((px, py))
            draw.line(points, fill=255, width=max(2, int(round(s * 0.10))), joint="curve")

    for cx, cy, s in [(0.30, 0.25, 34), (0.37, 0.30, 22), (0.24, 0.34, 15), (0.76, 0.20, 26),
                      (0.83, 0.26, 15), (0.71, 0.32, 11)]:
        gull(width * cx, height * cy, s * scale)
    birds = np.asarray(birds.filter(ImageFilter.GaussianBlur(0.9))).astype(np.float32) / 255.0
    picture = picture * (1.0 - (birds * 0.82)[..., None]) + np.array([0.06, 0.05, 0.12], np.float32)[None, None, :] * (birds * 0.82)[..., None]

    return grain(picture, random, 0.012)


def mist(width, height, seed=8):
    random = np.random.default_rng(seed)
    rows, columns = np.mgrid[0:height, 0:width].astype(np.float32)
    u = columns / (width - 1)
    v = rows / (height - 1)
    aspect = width / height
    picture = gradient(v, [
        (0.0, (0.16, 0.26, 0.42)), (0.28, (0.36, 0.46, 0.60)), (0.50, (0.78, 0.70, 0.70)),
        (0.62, (1.0, 0.84, 0.70)), (0.72, (1.0, 0.88, 0.76)), (1.0, (0.70, 0.62, 0.68)),
    ])
    # The sun, low behind the far ridges.
    sun_x, sun_y = 0.66, 0.52
    distance = np.sqrt(((u - sun_x) * aspect) ** 2 + (v - sun_y) ** 2)
    picture = picture + (np.exp(-(distance / 0.30) ** 2) * 0.55)[..., None] * np.array([1.0, 0.86, 0.72], np.float32)
    picture = picture + (np.exp(-(distance / 0.055) ** 2) * 0.75)[..., None] * np.array([1.0, 0.96, 0.86], np.float32)
    x = (np.arange(width, dtype=np.float32) / (width - 1)) * 2.0 - 1.0

    # Ridges from far to near: where they start, how tall, their colours at top and foot.
    layers = [
        (0.52, 0.16, (0.66, 0.62, 0.74), (0.52, 0.50, 0.68)),
        (0.58, 0.20, (0.54, 0.52, 0.70), (0.40, 0.40, 0.62)),
        (0.635, 0.22, (0.40, 0.42, 0.64), (0.28, 0.31, 0.55)),
        (0.70, 0.24, (0.26, 0.32, 0.52), (0.16, 0.21, 0.42)),
        (0.775, 0.22, (0.14, 0.20, 0.36), (0.08, 0.12, 0.26)),
        (0.86, 0.20, (0.06, 0.10, 0.20), (0.03, 0.06, 0.14)),
    ]
    mist_colour = np.array([0.95, 0.88, 0.86], np.float32)
    for base, amp, top_colour, foot_colour in layers:
        line = np.full_like(x, base)
        for k, weight in zip([1.1, 2.3, 4.6, 9.3, 18.7, 37.0], [1.0, 0.55, 0.30, 0.16, 0.09, 0.05]):
            line = line - amp * weight * 0.55 * (np.abs(np.sin(k * x * random.uniform(0.8, 1.25) + random.uniform(0, 6.28))) ** 1.5 - 0.45)
        below = v - line[None, :]
        inside = smoothstep(-0.003, 0.003, below)
        depth = smoothstep(0.0, 0.30, below)
        colour = (np.asarray(top_colour, np.float32)[None, None, :] * (1.0 - depth)[..., None]
                  + np.asarray(foot_colour, np.float32)[None, None, :] * depth[..., None])
        # Sunlight catching the slopes that face it.
        slope = np.gradient(line) / np.maximum(np.gradient(x), 1e-4)
        lit = np.clip(-slope * 1.2, 0.0, 1.0) * np.exp(-((v - line[None, :]) / 0.06) ** 2)
        sun_side = np.exp(-(((u - sun_x) * aspect) ** 2 / 0.35))
        colour = colour + (lit * sun_side * 0.28)[..., None] * np.array([1.0, 0.8, 0.65], np.float32)
        # Mist rises towards the foot of each layer.
        haze = (smoothstep(0.02, 0.22, below) * 0.65)[..., None]
        colour = colour * (1.0 - haze) + mist_colour[None, None, :] * haze
        picture = picture * (1.0 - inside[..., None]) + colour * inside[..., None]
        veil = np.exp(-((v - (base + 0.06)) / 0.06) ** 2) * 0.22
        picture = picture * (1.0 - veil[..., None]) + mist_colour[None, None, :] * veil[..., None]

    # Pines in the near corners.
    trees = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(trees)
    scale = height / 1280.0

    def pine(bx, by, ht):
        tiers = 7
        for t in range(tiers):
            tip_y = by - ht * (t / tiers) ** 0.9
            half = ht * 0.26 * (1.0 - t / tiers) ** 0.9 + ht * 0.015
            base_y = by - ht * (t / tiers)
            draw.polygon([(bx, tip_y - ht * 0.10), (bx - half, base_y + ht * 0.02), (bx + half, base_y + ht * 0.02)], fill=205)
        draw.rectangle([bx - ht * 0.022, by - ht * 0.02, bx + ht * 0.022, by + 4], fill=205)

    for bx, by, ht in [(0.08, 1.02, 0.42), (0.14, 1.01, 0.33), (0.20, 1.00, 0.26), (0.035, 1.00, 0.30),
                       (0.92, 1.02, 0.38), (0.86, 1.01, 0.27), (0.97, 1.00, 0.24)]:
        pine(width * bx, height * by, height * ht)
    tree_mask = np.asarray(trees.filter(ImageFilter.GaussianBlur(0.8))).astype(np.float32) / 255.0
    picture = picture * (1.0 - (tree_mask * 0.96)[..., None]) + np.array([0.02, 0.035, 0.07], np.float32)[None, None, :] * (tree_mask * 0.96)[..., None]

    return grain(picture, random, 0.012)


def main():
    out = os.path.join(HERE, "photos")
    os.makedirs(out, exist_ok=True)
    for name, picture in (("Dawn Tide.jpg", dawn(WIDTH, HEIGHT)), ("Mist Ridge.jpg", mist(WIDTH, HEIGHT))):
        path = os.path.join(out, name)
        to_image(picture).save(path, "JPEG", quality=90, optimize=True, progressive=True)
        print(path, WIDTH, HEIGHT, os.path.getsize(path) // 1024, "KiB")


if __name__ == "__main__":
    main()
