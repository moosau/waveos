#!/usr/bin/env python3
"""Draws WaveOS's mark, "Wave", for the session splash. (The file keeps its old name, from
when the mark was a ring; system/fixed-look/global-themes.py runs it by that name.)

    ring.py /path/to/waveos.png

The shape is shared/brand/waveosmark.py's. Needs python3-pil.
"""

import sys
from pathlib import Path

sys.dont_write_bytecode = True  # no cache left beside the shared mark, owned by root
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "framework" / "brand"))
import waveosmark  # noqa: E402

# Shown large on the splash.
SIZE = 256


if __name__ == "__main__":
    waveosmark.draw(SIZE).save(sys.argv[1])
