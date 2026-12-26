"""Compares the screenshots of a run of tests/visual/run.sh with the references, and writes
a page showing each scene's reference, the run's picture and where they differ.

    python compare.py <run folder> [--accept]

A scene passes when, outside its masks, no more than the tolerated share of its pixels
differs by more than the tolerated amount in some channel (scenes.json). Exits 1 when any
scene fails or has no reference. With --accept, the run's pictures become the references.
"""

import html
import json
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

HERE = Path(__file__).resolve().parent
REFERENCE = HERE / "reference"


def masked(image, masks):
    image = image.convert("RGB")
    draw = ImageDraw.Draw(image)
    for x, y, width, height in masks:
        draw.rectangle([x, y, x + width - 1, y + height - 1], fill=(0, 0, 0))
    return image


def compare(reference, picture, masks, channel):
    """The share of pixels that differ, and a picture of where they do."""
    if reference.size != picture.size:
        return 1.0, None
    a = masked(reference, masks)
    b = masked(picture, masks)
    difference = ImageChops.difference(a, b)
    # A pixel differs when its largest channel difference passes the tolerance.
    channels = difference.split()
    largest = ImageChops.lighter(ImageChops.lighter(channels[0], channels[1]), channels[2])
    differs = largest.point(lambda value: 255 if value > channel else 0)
    counted = sum(differs.histogram()[255:])
    area = picture.size[0] * picture.size[1] - sum(w * h for _, _, w, h in masks)
    # The run's picture, dimmed, with what differs in red.
    shown = Image.blend(picture.convert("RGB"), Image.new("RGB", picture.size, (0, 0, 0)), 0.6)
    shown.paste((255, 40, 40), mask=differs)
    return counted / max(area, 1), shown


def main():
    run = Path(sys.argv[1]).resolve()
    accept = "--accept" in sys.argv[2:]
    scenes = json.loads((HERE / "scenes.json").read_text(encoding="utf-8"))
    channel = scenes["tolerance"]["channel"]
    fraction = scenes["tolerance"]["fraction"]

    if accept:
        REFERENCE.mkdir(exist_ok=True)
        for name in scenes["scenes"]:
            picture = run / f"{name}.png"
            if picture.exists():
                shutil.copyfile(picture, REFERENCE / f"{name}.png")
                print(f"{name}: is now the reference")
        return 0

    rows = []
    failed = []
    for name, scene in scenes["scenes"].items():
        picture_path = run / f"{name}.png"
        reference_path = REFERENCE / f"{name}.png"
        if not picture_path.exists():
            failed.append(name)
            rows.append((name, "not taken", None))
            print(f"{name}: FAILED, not taken")
            continue
        if not reference_path.exists():
            failed.append(name)
            rows.append((name, "no reference yet", None))
            print(f"{name}: FAILED, no reference yet (run with --accept once it looks right)")
            continue
        share, shown = compare(Image.open(reference_path), Image.open(picture_path), scene.get("masks", []), channel)
        passed = share <= fraction
        if shown is not None:
            shown.save(run / f"{name}-difference.png")
        verdict = f"{share * 100:.2f}% differs ({'passes' if passed else 'FAILS'}, at most {fraction * 100:.2f}%)"
        print(f"{name}: {verdict}")
        rows.append((name, verdict, shown is not None))
        if not passed:
            failed.append(name)

    page = ["<!doctype html><meta charset=utf-8><title>WaveOS visual test</title>",
            "<style>body{font:14px system-ui;background:#111;color:#eee;margin:16px}"
            "figure{margin:0}img{width:100%;display:block}.row{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:8px 0 32px}"
            ".fail{color:#ff6b6b}</style>",
            f"<h1>WaveOS visual test: {'passed' if not failed else 'FAILED: ' + ', '.join(failed)}</h1>"]
    for name, verdict, has_difference in rows:
        css = "fail" if name in failed else ""
        page.append(f"<h2 class='{css}'>{html.escape(name)}: {html.escape(verdict)}</h2><div class=row>")
        reference_uri = (REFERENCE / f"{name}.png").as_uri()
        page.append(f"<figure><img src='{reference_uri}'><figcaption>reference</figcaption></figure>")
        page.append(f"<figure><img src='{name}.png'><figcaption>this run</figcaption></figure>")
        if has_difference:
            page.append(f"<figure><img src='{name}-difference.png'><figcaption>what differs, in red</figcaption></figure>")
        page.append("</div>")
    (run / "report.html").write_text("\n".join(page), encoding="utf-8")
    print(f"report: {run / 'report.html'}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
