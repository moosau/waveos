#!/usr/bin/env python3
"""Draws the pictures of WaveOS's start-up screen: WaveOS's mark, white, and the pieces of
the progress bar under it, on black.

    build.py /path/to/theme/directory

The sizes are the session splash's (system/session-splash/Splash.qml), so that the screen
the computer starts with and the one shown after logging in are the same picture: the mark
90 points wide, the bar 216 by 4 points, 36 points under it; the bar's track white at a
quarter, its fill white. Each piece is drawn at 1x and 2x (for screens of 1600 pixels high
and more), at its exact size, so nothing is scaled on the screen. The mark's shape is
shared/brand/waveosmark.py's. Needs python3-pil.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.dont_write_bytecode = True  # no cache left beside the shared mark, owned by root
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "framework" / "brand"))
import waveosmark  # noqa: E402

MARK = 90
BAR_WIDTH = 216
BAR_HEIGHT = 4
TRACK = (255, 255, 255, 64)
FILL = (255, 255, 255, 255)
# Drawn this many times larger and scaled down, for smooth round ends.
FINE = 8


def capsule(width, height, colour):
    """A bar with round ends."""
    big = Image.new("RGBA", (width * FINE, height * FINE), colour[:3] + (0,))
    ImageDraw.Draw(big).rounded_rectangle((0, 0, width * FINE - 1, height * FINE - 1), radius=height * FINE / 2, fill=colour)
    return big.resize((width, height), Image.LANCZOS)


def end(height, colour, side):
    """One round end of the fill, half a circle as wide as half the bar is high."""
    whole = capsule(height, height, colour)
    half = height // 2
    return whole.crop((0, 0, half, height)) if side == "left" else whole.crop((height - half, 0, height, height))


# What the screen says, drawn here and not by Plymouth: it has no font to draw with that has
# letters, neither as the computer starts nor once a disc's own files are gone, and showed a
# row of empty boxes. By the name of the picture.
SAID = {
    "unlock": "Enter the password to unlock the disk",
    "wrong": "That password is not right. Enter it again to unlock the disk",
    "disc": "Take out the disc or USB drive, then press Enter to restart",
}
FONTS = ("/usr/share/fonts/opentype/inter/Inter-Regular.otf", "/usr/share/fonts/truetype/inter/Inter-Regular.ttf",
         "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf")


def words(text, size):
    """A line of text, white at 0.85, 17 pixels high at 1x (13 points)."""
    path = next(font for font in FONTS if Path(font).exists())
    font = ImageFont.truetype(path, size)
    left, top, right, bottom = font.getbbox(text)
    picture = Image.new("RGBA", (right - left + 4, bottom - top + 4), (255, 255, 255, 0))
    ImageDraw.Draw(picture).text((2 - left, 2 - top), text, font=font, fill=(255, 255, 255, 217))
    return picture


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for scale in (1, 2):
        height = BAR_HEIGHT * scale
        waveosmark.draw(MARK * scale).save(out / f"mark-{scale}.png")
        capsule(BAR_WIDTH * scale, height, TRACK).save(out / f"track-{scale}.png")
        end(height, FILL, "left").save(out / f"fill-left-{scale}.png")
        end(height, FILL, "right").save(out / f"fill-right-{scale}.png")
        Image.new("RGBA", (1, height), FILL).save(out / f"fill-middle-{scale}.png")
        # What the password field shows for each character typed.
        capsule(8 * scale, 8 * scale, FILL).save(out / f"bullet-{scale}.png")
        for name, text in SAID.items():
            words(text, 15 * scale).save(out / f"said-{name}-{scale}.png")


if __name__ == "__main__":
    main()
