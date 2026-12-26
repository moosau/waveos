#!/usr/bin/env python3
"""Draws the video wallpaper that comes with WaveOS, Tidal Drift, and its still picture.

Tidal Drift is ten seconds of luminous silk ribbons of light drifting over a twilight sea of
navy, violet and teal, with soft motes rising through them. It loops without a seam: every
ribbon and every mote is back where it began after the ten seconds. It is drawn here in code,
frame by frame, and handed to ffmpeg to become an H.264 film (no sound), 1920 by 1080 at 24
frames a second. The still is one frame of the film, for the desktop while the film plays
behind the lock screen and in the screen saver.

    python3 desktop/wallpaper/make_film.py

Needs numpy, pillow and ffmpeg on the PATH (or WAVEOS_FFMPEG naming it).

Writes:
    desktop/wallpaper/videos/Tidal Drift.mp4
    desktop/wallpaper/stills/Tidal Drift.mp4.jpg
"""
import os
import shutil
import subprocess

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
NAME = "Tidal Drift"
WIDTH, HEIGHT = 1920, 1080         # the film
DRAWN_WIDTH, DRAWN_HEIGHT = 1280, 720  # drawn at this size and scaled up, for smooth frames
FPS = 24
SECONDS = 10
STILL_AT = 0.40                    # the part of the loop the still picture is taken from


def smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def gradient(field, stops):
    out = np.empty(field.shape + (3,), np.float32)
    positions = np.array([stop[0] for stop in stops], np.float32)
    for channel in range(3):
        out[..., channel] = np.interp(field, positions, np.array([stop[1][channel] for stop in stops], np.float32))
    return out


W, H = DRAWN_WIDTH, DRAWN_HEIGHT
_rows, _columns = np.mgrid[0:H, 0:W].astype(np.float32)
X = (_columns + 0.5) / W * 2.0 - 1.0
Y = (_rows + 0.5) / H * 2.0 - 1.0

# The ground: the twilight sea the ribbons hang in, the same for every frame.
_ground = gradient(Y * 0.9 + X * 0.05, [
    (-1.0, (0.010, 0.016, 0.085)), (-0.45, (0.03, 0.05, 0.24)), (0.05, (0.08, 0.07, 0.40)),
    (0.45, (0.13, 0.06, 0.42)), (0.8, (0.05, 0.03, 0.22)), (1.0, (0.012, 0.014, 0.08)),
])
_glow = np.exp(-(((X + 0.35) ** 2 + (Y - 0.35) ** 2) / 0.9))
GROUND = _ground * (1.0 - (_glow * 0.5)[..., None]) + np.array([0.36, 0.15, 0.72], np.float32)[None, None, :] * (_glow * 0.5)[..., None]
_glow = np.exp(-(((X - 0.8) ** 2 + (Y + 0.55) ** 2) / 0.8))
GROUND = GROUND * (1.0 - (_glow * 0.35)[..., None]) + np.array([0.05, 0.48, 0.62], np.float32)[None, None, :] * (_glow * 0.35)[..., None]

# The ribbons, from the far and faint ones to the near and solid. Each weaves with two sine
# waves; `cyc` and `cyc2` are how many times each wave goes round over the loop, whole
# numbers so the film loops without a seam.
RIBBONS = [
    dict(base=-0.42, tilt=0.16, amp=0.17, freq=1.15, phase=0.5, cyc=1, amp2=0.05, freq2=2.8, phase2=1.2, cyc2=-2,
         top=(0.15, 0.30, 0.80), bottom=(0.04, 0.05, 0.28), alpha_top=0.55, alpha_bottom=0.08,
         rim=(0.35, 0.72, 1.0), rim_strength=0.36, rim_width=0.011, depth=0.42, shadow=0.10),
    dict(base=-0.18, tilt=-0.20, amp=0.21, freq=1.00, phase=2.2, cyc=-1, amp2=0.06, freq2=2.3, phase2=0.4, cyc2=2,
         top=(0.30, 0.20, 0.88), bottom=(0.06, 0.05, 0.34), alpha_top=0.70, alpha_bottom=0.12,
         rim=(0.66, 0.50, 1.0), rim_strength=0.48, rim_width=0.010, depth=0.46, shadow=0.14),
    dict(base=0.10, tilt=0.22, amp=0.20, freq=1.10, phase=4.0, cyc=1, amp2=0.05, freq2=2.6, phase2=2.0, cyc2=-1,
         top=(0.12, 0.14, 0.66), bottom=(0.03, 0.03, 0.22), alpha_top=0.80, alpha_bottom=0.18,
         rim=(0.30, 0.80, 1.0), rim_strength=0.60, rim_width=0.009, depth=0.50, shadow=0.20),
    dict(base=0.36, tilt=-0.18, amp=0.19, freq=0.92, phase=0.9, cyc=-1, amp2=0.05, freq2=2.1, phase2=1.5, cyc2=2,
         top=(0.42, 0.14, 0.60), bottom=(0.04, 0.03, 0.20), alpha_top=0.86, alpha_bottom=0.26,
         rim=(0.85, 0.42, 1.0), rim_strength=0.54, rim_width=0.009, depth=0.55, shadow=0.22),
    dict(base=0.64, tilt=0.12, amp=0.16, freq=1.05, phase=3.1, cyc=1, amp2=0.04, freq2=2.7, phase2=0.6, cyc2=-2,
         top=(0.08, 0.06, 0.40), bottom=(0.012, 0.010, 0.09), alpha_top=0.92, alpha_bottom=0.42,
         rim=(0.28, 0.52, 1.0), rim_strength=0.36, rim_width=0.008, depth=0.50, shadow=0.22),
]
# Fine threads of light riding just above three of the ribbons: (ribbon, offset, width, strength).
THREADS = [(1, -0.030, 0.0035, 0.60), (2, -0.033, 0.0030, 0.50), (3, -0.034, 0.0030, 0.55)]

_random = np.random.default_rng(21)
MOTES = []
for _ in range(64):
    MOTES.append(dict(
        x=_random.uniform(-1.0, 1.0), y0=_random.uniform(-1.0, 1.0), rise=_random.uniform(0.35, 1.1),
        wobble=_random.uniform(0.03, 0.10), wobble_freq=_random.uniform(0.6, 1.8), wobble_phase=_random.uniform(0, 6.28),
        radius=_random.uniform(0.008, 0.035),
        colour=[(0.55, 0.85, 1.0), (0.78, 0.60, 1.0), (1.0, 0.78, 0.95), (0.55, 1.0, 0.95)][_random.integers(0, 4)],
        strength=_random.uniform(0.18, 0.60), sway=_random.uniform(1, 3), sway_phase=_random.uniform(0, 6.28),
        twinkle=_random.uniform(1, 3)))


def frame(t):
    """The picture at time t, from 0 to 1 of one loop."""
    turn = 2.0 * np.pi * t
    picture = GROUND.copy()
    for ribbon in RIBBONS:
        curve = (ribbon["base"] + ribbon["tilt"] * X
                 + ribbon["amp"] * np.sin(ribbon["freq"] * X + ribbon["phase"] + ribbon["cyc"] * turn)
                 + ribbon["amp2"] * np.sin(ribbon["freq2"] * X + ribbon["phase2"] + ribbon["cyc2"] * turn))
        below = Y - curve
        inside = smoothstep(-0.0035, 0.0035, below)
        down = smoothstep(0.0, ribbon["depth"], below)
        colour = (np.asarray(ribbon["top"], np.float32)[None, None, :] * (1.0 - down)[..., None]
                  + np.asarray(ribbon["bottom"], np.float32)[None, None, :] * down[..., None])
        alpha = ribbon["alpha_top"] * (1.0 - down) + ribbon["alpha_bottom"] * down
        cover = inside * alpha
        picture = picture * (1.0 - cover[..., None]) + colour * cover[..., None]
        rim = np.exp(-((below - ribbon["rim_width"] * 0.25) / ribbon["rim_width"]) ** 2)
        picture = picture + (rim * ribbon["rim_strength"])[..., None] * np.asarray(ribbon["rim"], np.float32)[None, None, :]
        shade = np.exp(-((below - 0.04) / 0.032) ** 2)
        picture = picture * (1.0 - (shade * ribbon["shadow"])[..., None])
    for index, offset, width, strength in THREADS:
        ribbon = RIBBONS[index]
        curve = (ribbon["base"] + ribbon["tilt"] * X
                 + ribbon["amp"] * np.sin(ribbon["freq"] * X + ribbon["phase"] + ribbon["cyc"] * turn)
                 + ribbon["amp2"] * np.sin(ribbon["freq2"] * X + ribbon["phase2"] + ribbon["cyc2"] * turn) + offset)
        light = np.exp(-((Y - curve) / width) ** 2)
        picture = picture + (light * strength)[..., None] * np.asarray(ribbon["rim"], np.float32)[None, None, :]
    # Motes rising: they fade out at the top and the bottom of the loop, so each one is gone
    # when it jumps back to its start for the next round.
    fade = np.sin(np.pi * t) ** 2
    for mote in MOTES:
        px = mote["x"] + mote["wobble"] * np.sin(mote["wobble_freq"] * turn + mote["wobble_phase"])
        py = mote["y0"] + 0.25 * np.sin(mote["wobble_phase"] + mote["sway"] * turn) - mote["rise"] * t
        twinkle = 0.75 + 0.25 * np.sin(mote["twinkle"] * turn + mote["sway_phase"])
        centre_x = (px + 1.0) * 0.5 * W
        centre_y = (py + 1.0) * 0.5 * H
        reach_x = mote["radius"] * 4.0 * W * 0.5
        reach_y = mote["radius"] * 4.0 * H * 0.5
        left = max(0, int(centre_x - reach_x))
        right = min(W, int(centre_x + reach_x) + 1)
        top = max(0, int(centre_y - reach_y))
        bottom = min(H, int(centre_y + reach_y) + 1)
        if right <= left or bottom <= top:
            continue
        dx = X[top:bottom, left:right] - px
        dy = (Y[top:bottom, left:right] - py) * (W / H)
        glow = np.exp(-((dx * dx + dy * dy) / (mote["radius"] ** 2)))
        picture[top:bottom, left:right] += (glow * (mote["strength"] * fade * twinkle))[..., None] * np.asarray(mote["colour"], np.float32)
    return np.clip(picture, 0.0, 1.0)


def full_size(picture):
    array = (picture * 255.0 + 0.5).astype(np.uint8)
    if (W, H) == (WIDTH, HEIGHT):
        return array
    return np.asarray(Image.fromarray(array, "RGB").resize((WIDTH, HEIGHT), Image.Resampling.LANCZOS))


def main():
    ffmpeg = os.environ.get("WAVEOS_FFMPEG") or shutil.which("ffmpeg")
    if not ffmpeg:
        raise SystemExit("ffmpeg is needed: put it on the PATH or name it with WAVEOS_FFMPEG")
    videos = os.path.join(HERE, "videos")
    stills = os.path.join(HERE, "stills")
    os.makedirs(videos, exist_ok=True)
    os.makedirs(stills, exist_ok=True)
    film = os.path.join(videos, NAME + ".mp4")
    still = os.path.join(stills, NAME + ".mp4.jpg")
    command = [ffmpeg, "-hide_banner", "-loglevel", "error", "-y",
               "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{WIDTH}x{HEIGHT}", "-r", str(FPS), "-i", "-",
               "-vf", "scale=in_range=pc:out_range=tv:out_color_matrix=bt709,format=yuv420p",
               "-c:v", "libx264", "-preset", "slow", "-crf", "20", "-profile:v", "high", "-level", "4.0",
               "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
               "-movflags", "+faststart", "-an", film]
    encoder = subprocess.Popen(command, stdin=subprocess.PIPE)
    frames = FPS * SECONDS
    still_frame = int(round(frames * STILL_AT))
    for number in range(frames):
        picture = full_size(frame(number / frames))
        if number == still_frame:
            Image.fromarray(picture, "RGB").save(still, "JPEG", quality=90, optimize=True, progressive=True)
            print(still, WIDTH, HEIGHT, os.path.getsize(still) // 1024, "KiB")
        encoder.stdin.write(picture.tobytes())
        if number % 48 == 0:
            print(f"frame {number}/{frames}", flush=True)
    encoder.stdin.close()
    code = encoder.wait()
    if code != 0:
        raise SystemExit(f"ffmpeg ended with {code}")
    print(film, WIDTH, HEIGHT, FPS, "fps", SECONDS, "s", os.path.getsize(film) // 1024, "KiB")


if __name__ == "__main__":
    main()
