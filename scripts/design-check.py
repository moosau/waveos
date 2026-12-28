#!/usr/bin/env python3
"""Holds the apps to the design system: what framework/design has, an app does not draw again.

    python scripts/design-check.py            fails when an app does
    python scripts/design-check.py --count    how much of each app is still its own

A part of the interface that is in framework/design is changed there once and every app has it.
That holds only while no app has a copy, so a release is not made with one (release.sh).
What is allowed is written in ALLOWED, each with its reason.
"""
import collections
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DESIGN = ROOT / "framework" / "design"

# Where a file or a pattern is right as it is: (rule, path) and why.
ALLOWED = {
    ("toggle", "desktop/shell/qml/MenuBar.qml"): "maps menu commands to a shared icon, without rendering a toolbar button",
    ("name", "desktop/shell/qml/Alert.qml"): "the shell's dialogs hold more than the design's alert, which it is made of",
    ("name", "desktop/shell/qml/ControlDetail.qml"): "Control Center's slider is a track with no knob, which the kit's is not",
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
    # experiments/kit is the GPU Liquid Glass kit itself (glass, tokens and controls),
    # a standalone library rather than an app drawing with WaveOS.Design.
    files = [f for f in tracked("*.qml")
             if not f.startswith("framework/") and not f.startswith(("experiments/kit/", "experiments/fallback-shell/", "experiments/prefs/"))]
    bodies = collections.defaultdict(list)
    for name in files:
        text = (ROOT / name).read_text(encoding="utf-8")
        code = re.sub(r"//[^\n]*", "", text)

        def found(rule, words):
            if (rule, name) not in ALLOWED:
                yield f"{name}: {words}"

        # QML can resolve a property instead of a same-named helper at runtime.
        # Compare root declarations only. Delegates have their own scopes.
        if re.search(r"^pragma Singleton\s*$", code, re.M):
            fields = set(re.findall(r"^    (?:readonly )?property \S+ (\w+)", code, re.M))
            methods = set(re.findall(r"^    function (\w+)\s*\(", code, re.M))
            for member in sorted(fields & methods):
                yield from found("collision", f"{member} is both a property and a function")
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
        if name.startswith(("apps/files/qml/", "apps/preview/qml/")) and re.search(
                r"property var (host|owner|preferences)\b", code):
            yield from found("controller", "declare a typed controller or pass the specific value required")
        if name in ("apps/files/qml/AppMenuBar.qml", "apps/preview/qml/AppMenuBar.qml") and re.search(
                r"property\s+Window\s+", code):
            yield from found("controller", "request window actions through signals")
        if name.startswith("apps/"):
            for button in re.finditer(r"\b(?:ToolbarButton|GlassButton|FilesToolButton|PullDownButton)\s*\{([^{}]*)", code):
                body = button[1]
                if re.search(r"\b(?:icon\.source|symbol|glyph):", body) and not re.search(
                        r"\b(?:Accessible\.name|text):", body):
                    yield from found("accessible", "provide an accessible name for the icon button")
        if name.startswith(("apps/", "desktop/shell/", "system/setup/")):
            if "WindowBackground {" in code and re.search(r"layer.enabled:\s*frame.radius > 0", code):
                yield from found("frame", "use WindowFrame for window clipping and rim")
            if re.search(r"property real radius:.*Window.Maximized.*Tokens.windowRadius", code):
                yield from found("corners", "derive frame corners with WindowMetrics.radiusFor")
            if re.search(r'["\x27](?:[^"\x27]*/)?(?:symbol-)?sidebar(?:\.svg|Left|Right)?["\x27]', code):
                yield from found("toggle", "use SidebarToggle for the sidebar icon and action")
            if re.search(r"MouseArea\s*\{\s*(?:id:\s*\w+\s*;?\s*)?anchors\.fill:\s*parent\s*;?\s*"
                         r"(?:anchors\.margins:\s*-?\d+\s*;?\s*)?onClicked:\s*[^{}\n]+\s*\}", code):
                yield from found("action", "use ActionArea with an accessible label for click-only content")
            if re.search(r"cursorShape:\s*Qt\.SplitHCursor", code) and "sidebarWidth" in code:
                yield from found("resize", "use SidebarResizeHandle for draggable sidebar boundaries")
            if re.search(r"\bfont.pixelSize:\s*(10|11|12|13|15|17|22|26)\b(?!\.)\s*(?:[;}]|$)", code, re.M):
                yield from found("font", "use the matching Tokens text style or WindowMetrics")
            if re.search(r"easing\.type:\s*Easing\.", code):
                yield from found("easing", "use a WaveOS.Design Motion easing token")
            # Weather models sky effects in real time. Media duration properties are data.
            if name != "apps/weather/qml/Sky.qml" and re.search(
                    r"(?<!property real )(?<!property int )\bduration:\s*\d", code):
                yield from found("motion", "use Motion for animation timing")
        bodies[re.sub(r"^import\s+WaveOS\w+\s*$", "", text, flags=re.M)].append(name)
    for same in bodies.values():
        if len(same) > 1:
            yield f"{', '.join(same)}: the same file; it belongs in framework/design"


def count():
    shared = {p.stem for p in DESIGN.glob("*.qml")}
    rows = collections.defaultdict(lambda: [0, 0, 0])
    for name in tracked("*.qml"):
        if name.startswith("framework/") or name.startswith(("experiments/kit/", "experiments/fallback-shell/", "experiments/prefs/")):
            continue
        code = re.sub(r"//[^\n]*", "", (ROOT / name).read_text(encoding="utf-8"))
        row = rows[name.split("/")[1] if name.startswith(("apps/", "desktop/")) else name.split("/")[0]]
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
    print("\n".join(wrong) or "checked shared controls, motion, text sizes and sidebar usage")
    sys.exit(1 if wrong else 0)
