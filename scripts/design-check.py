#!/usr/bin/env python3
"""Holds the apps to the design system: what shared/design has, an app does not draw again.

    python scripts/design-check.py            fails when an app does
    python scripts/design-check.py --count    how much of each app is still its own

A part of the interface that is in shared/design is changed there once and every app has it.
That holds only while no app has a copy, so a release is not made with one (release.sh).
What is allowed is written in ALLOWED, each with its reason.
"""
import collections
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DESIGN = ROOT / "shared" / "design"

# Where a file or a pattern is right as it is: (rule, path) and why.
ALLOWED = {
    ("name", "shell/qml/Alert.qml"): "the shell's dialogs hold more than the design's alert, which it is made of",
    ("name", "shell/qml/ControlDetail.qml"): "Control Center's slider is a track with no knob, which the kit's is not",
    ("name", "shell/qml/Search.qml"): "a line drawing given by its path, not one of the kit's glyphs",
    ("edges", "stickies/qml/StickyNote.qml"): "a note rolls up into its title, and is resized only under it",
    ("sidebar", "weather/qml/Sidebar.qml"): "Weather's pane is of the sky, darkened, with no desktop behind it",
}
# What a copy of a shared part looks like in an app: the pattern, and what to use.
COPIES = {
    "edges": (r"startSystemResize\(", "ResizeEdges"),
    "lights": (r"component\s+(TrafficLight|WindowButton)s?\b", "WindowControls"),
    "switch": (r":\s*T\.Switch\b|^\s*T\.Switch\s*\{", "Switch"),
    "checkbox": (r":\s*T\.CheckBox\b|^\s*T\.CheckBox\s*\{", "CheckBox"),
    "slider": (r"^\s*T\.Slider\s*\{", "Slider"),
    "scrollbar": (r"^\s*T\.ScrollBar\s*\{", "ScrollBar"),
}


def tracked(pattern):
    out = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-co", "--exclude-standard", pattern],
                         capture_output=True, text=True, check=True).stdout
    return sorted({line for line in out.splitlines() if line and (ROOT / line).exists()})


def problems():
    shared = {p.stem for p in DESIGN.glob("*.qml")}
    # packages/waveos-kit is the GPU Liquid Glass kit itself (glass, tokens and controls),
    # a standalone library rather than an app drawing with WaveOS.Design.
    files = [f for f in tracked("*.qml")
             if not f.startswith("shared/") and not f.startswith("packages/")]
    bodies = collections.defaultdict(list)
    for name in files:
        text = (ROOT / name).read_text(encoding="utf-8")
        code = re.sub(r"//[^\n]*", "", text)

        def found(rule, words):
            if (rule, name) not in ALLOWED:
                yield f"{name}: {words}"

        if Path(name).stem in shared:
            yield from found("name", f"has the name of a part of the design system ({Path(name).stem}): use that")
        for part in re.findall(r"^\s*component\s+(\w+)\s*:", code, re.M):
            if part in shared:
                yield from found("name", f"makes its own {part}: use the design system's")
        for rule, (pattern, instead) in COPIES.items():
            if re.search(pattern, code, re.M):
                yield from found(rule, f"has a {rule} of its own: use {instead}")
        if Path(name).stem.endswith("Sidebar") and "SidebarPanel" not in code:
            yield from found("sidebar", "is a sidebar without SidebarPanel")
        bodies[re.sub(r"^import\s+WaveOS\w+\s*$", "", text, flags=re.M)].append(name)
    for same in bodies.values():
        if len(same) > 1:
            yield f"{', '.join(same)}: the same file; it belongs in shared/design"


def count():
    shared = {p.stem for p in DESIGN.glob("*.qml")}
    rows = collections.defaultdict(lambda: [0, 0, 0])
    for name in tracked("*.qml"):
        if name.startswith("shared/") or name.startswith("packages/"):
            continue
        code = re.sub(r"//[^\n]*", "", (ROOT / name).read_text(encoding="utf-8"))
        row = rows[name.split("/")[0]]
        row[0] += sum(len(re.findall(rf"\b{part}\s*\{{", code)) for part in shared)
        row[1] += len(re.findall(r"\bMouseArea\s*\{", code))
        row[2] += len(re.findall(r"#[0-9a-fA-F]{6,8}\b", code))
    print(f"{'app':20}{'shared parts':>13}{'own presses':>13}{'own colours':>13}")
    for app, row in sorted(rows.items()):
        print(f"{app:20}{row[0]:13}{row[1]:13}{row[2]:13}")


if "--count" in sys.argv:
    count()
else:
    wrong = list(problems())
    print("\n".join(wrong) or "every app uses the design system's parts")
    sys.exit(1 if wrong else 0)
