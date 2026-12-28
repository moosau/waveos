"""Check private desktop captures for missing, unreadable or empty windows."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops


def read_capture(path):
    with Image.open(path) as image:
        image.load()
        if image.size != (1440, 900):
            raise ValueError(f"{path}: expected a 1440 by 900 display")
        return image.convert("RGB")


def visible(image, background):
    # Measure only the middle so clock, weather and dock changes do not count.
    region = (440, 213, 1010, 678)
    delta = ImageChops.difference(image.crop(region), background.crop(region)).convert("L")
    return sum(delta.histogram()[16:]) >= 5000


def capture(name):
    import os
    import time
    from PIL import ImageGrab

    desktop = name == "desktop"
    background = None if desktop else read_capture("desktop.png")
    # With software rendering, the bus name can appear before the first composite.
    for _ in range(40):
        image = ImageGrab.grab(xdisplay=os.environ["DISPLAY"]).convert("RGB")
        if desktop:
            dock = image.crop((400, 827, 1040, 890)).convert("L")
            ready = sum(dock.histogram()[210:]) > 500
        else:
            ready = visible(image, background)
        if ready:
            image.save(name + ".png", compress_level=1)
            return
        time.sleep(0.5)
    raise SystemExit(f"{name}: timed out waiting for a visible surface")


def check(directory, names, pane_manifest=None):
    background = read_capture(directory / "desktop.png")
    captures = {}
    for name in ["toggleSearch", "toggleApps", *names]:
        path = directory / f"{name}.png"
        current = read_capture(path)
        pixels = current.crop((440, 88, 1030, 748)).resize((160, 128)).tobytes()
        if pixels in captures:
            raise ValueError(f"{path} duplicated {captures[pixels]}")
        captures[pixels] = name
        if not visible(current, background):
            raise ValueError(f"{path}: no visible content over the desktop")
    titles = directory / "panes" / "titles"
    if pane_manifest is not None:
        expected = [entry["title"] for entry in json.loads(pane_manifest.read_text(encoding="utf-8"))]
        if not titles.is_file() or titles.read_text(encoding="utf-8").splitlines() != expected:
            raise ValueError(f"{titles}: capture list differs from {pane_manifest}")
    if "settings" in names and titles.is_file():
        seen = {}
        pages = titles.read_text(encoding="utf-8").splitlines()
        if not pages or any(not title or "/" in title for title in pages):
            raise ValueError(f"{titles}: missing or invalid pane titles")
        for title in pages:
            page = read_capture(titles.parent / (title + ".png"))
            # Only compare pane content, ignoring wallpaper, toolbar and sidebar changes.
            content = page.crop((595, 203, 1070, 764)).resize((140, 180)).tobytes()
            if content in seen:
                raise ValueError(f"{title} duplicated {seen[content]} in {directory}")
            if not visible(page, background):
                raise ValueError(f"{title}: no visible Settings window in {directory}")
            seen[content] = title
        print(f"{len(seen)} distinct Settings panes")
    print(f"{directory}: {len(names)} application windows and both shell overlays visible")


def main():
    import sys
    if len(sys.argv) == 3 and sys.argv[1] == "--grab":
        capture(sys.argv[2])
        return
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("captures", type=Path)
    parser.add_argument("apps", nargs="*")
    parser.add_argument("--pane-manifest", type=Path, help="require the complete ordered Settings capture list")
    args = parser.parse_args()
    registry = Path(__file__).resolve().parents[2] / "core/components.tsv"
    names = [line.split()[0] for line in registry.read_text().splitlines()]
    if set(args.apps) - set(names):
        parser.error("unknown application")
    check(args.captures, args.apps or names, args.pane_manifest)


if __name__ == "__main__":
    main()
