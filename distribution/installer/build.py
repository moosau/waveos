#!/usr/bin/env python3
"""Makes the pictures the installer shows: WaveOS's mark, and the wallpaper out of focus that
its pages are drawn over.

    build.py <wallpaper picture> <directory to write into>

Run by install.sh, with the wallpaper the system is installed with. Needs python3-pil.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

sys.dont_write_bytecode = True  # no cache left beside the shared mark, owned by root
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "framework" / "brand"))
import waveosmark  # noqa: E402

# The backdrop: the size it is kept at, how far it is blurred, and how light it is left
# (1 is as it was). It is drawn larger than this, so it need not be sharp.
BACKDROP_SIZE = (1920, 1080)
BACKDROP_BLUR = 38
BACKDROP_LIGHT = 0.8

# The mark: WaveOS's "Wave" (shared/brand/waveosmark.py), as at the start of the menu bar,
# white on a rounded tile of the accent colour, covering this share of the tile.
MARK_SIDE = 256
MARK_CORNER = 0.225
MARK_TOP = (58, 160, 255)
MARK_BOTTOM = (11, 111, 245)
MARK_SHARE = 0.56

# Drawn this many times larger and reduced, for smooth edges.
OVERSAMPLE = 4


def mark(side):
    big = side * OVERSAMPLE
    tile = Image.new("RGB", (big, big))
    shade = ImageDraw.Draw(tile)
    for y in range(big):
        share = y / (big - 1)
        shade.line([(0, y), (big, y)], fill=tuple(round(a + (b - a) * share) for a, b in zip(MARK_TOP, MARK_BOTTOM)))

    shape = Image.new("L", (big, big), 0)
    ImageDraw.Draw(shape).rounded_rectangle([0, 0, big - 1, big - 1], radius=round(big * MARK_CORNER), fill=255)
    picture = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    picture.paste(tile, (0, 0), shape)

    inner = round(big * MARK_SHARE)
    inset = (big - inner) // 2
    picture.alpha_composite(waveosmark.draw(inner, oversample=2), (inset, inset))
    return picture.resize((side, side), Image.LANCZOS)


def backdrop(wallpaper):
    picture = Image.open(wallpaper).convert("RGB")
    # Filling the size, cropped about its middle.
    scale = max(BACKDROP_SIZE[0] / picture.width, BACKDROP_SIZE[1] / picture.height)
    picture = picture.resize((round(picture.width * scale), round(picture.height * scale)), Image.LANCZOS)
    left = (picture.width - BACKDROP_SIZE[0]) // 2
    top = (picture.height - BACKDROP_SIZE[1]) // 2
    picture = picture.crop((left, top, left + BACKDROP_SIZE[0], top + BACKDROP_SIZE[1]))
    picture = picture.filter(ImageFilter.GaussianBlur(BACKDROP_BLUR))
    return ImageEnhance.Brightness(picture).enhance(BACKDROP_LIGHT)


def main():
    wallpaper, target = Path(sys.argv[1]), Path(sys.argv[2])
    target.mkdir(parents=True, exist_ok=True)
    backdrop(wallpaper).save(target / "backdrop.jpg", quality=90)
    mark(MARK_SIDE).save(target / "logo.png")


if __name__ == "__main__":
    main()
