#!/usr/bin/env python3
"""Turns Plasma's two global themes into the WaveOS ones, in place.

"Breeze" and "Breeze Dark" stay installed under their own ids, because Plasma falls back
on the first for its logout screen and other pieces, but they are the only global themes
left and choosing one must give the WaveOS desktop, not Breeze's. So each is renamed, the
colour scheme and window frame it sets are the WaveOS ones, and the panel layout it applies
is replaced with the WaveOS layout. The originals are diverted,
not overwritten, so an update of the package does not undo this. Run as root.

    global-themes.py /path/to/desktop/layout.js
"""

import json
import re
import subprocess
import sys
from pathlib import Path

THEMES = Path("/usr/share/plasma/look-and-feel")
# The package's id, what it is called from now on, and the colour scheme and the icon
# theme it sets. The icon themes are made by system/icons.
NAMES = {
    "org.kde.breeze.desktop": ("WaveOS Light", "The WaveOS desktop, light", "WaveOSLight", "WaveOS"),
    "org.kde.breezedark.desktop": ("WaveOS Dark", "The WaveOS desktop, dark", "WaveOSDark", "WaveOS-dark"),
}
# Kubuntu's own looks, which Kubuntu's settings make the default: their defaults are made
# to give WaveOS's colours, icons and window frame too, so that an account on one of them
# still gets the WaveOS desktop. They keep their names and are not offered anywhere.
KUBUNTU = {
    "org.kubuntu.desktop": ("WaveOSLight", "WaveOS"),
    "org.kubuntulight.desktop": ("WaveOSLight", "WaveOS"),
    "org.kubuntudark.desktop": ("WaveOSDark", "WaveOS-dark"),
}
# What a theme's defaults say, and what they are made to say instead.
DEFAULTS = {
    r"^library=.*$": "library=org.waveos.decoration",
    r"^theme=Breeze$": "theme=WaveOS",
    # The default wallpaper, whose pictures are WaveOS's (desktop/wallpaper). Kubuntu's themes,
    # which a new account starts with, name one of its own, and it showed for a moment before
    # the account's first greeting.
    r"^Image=.*$": "Image=Next",
}
LAYOUT = Path("contents/layouts/org.kde.plasma.desktop-layout.js")
SPLASH = Path("contents/splash/Splash.qml")
# WaveOS's mark drawn for the splash, made by session-splash/ring.py beside this file.
SPLASH_MARK = Path(__file__).resolve().parent.parent / "session-splash" / "ring.py"
SPLASH_QML = Path(__file__).resolve().parent.parent / "session-splash" / "Splash.qml"


def stock(path):
    """The package's own copy of a file, moved aside the first time this runs."""
    aside = path.with_name(path.name + ".stock")
    subprocess.run(["dpkg-divert", "--quiet", "--rename", "--divert", str(aside), "--add", str(path)], check=True)
    return aside


def rename(theme, name, description):
    target = THEMES / theme / "metadata.json"
    metadata = json.loads(stock(target).read_text(encoding="utf-8"))
    plugin = metadata["KPlugin"]
    # The translated names would still say Breeze.
    for key in [key for key in plugin if key.startswith(("Name[", "Description["))]:
        del plugin[key]
    plugin["Name"] = name
    plugin["Description"] = description
    target.write_text(json.dumps(metadata, indent=4, ensure_ascii=False) + "\n", encoding="utf-8")


def set_defaults(theme, colours, icons):
    target = THEMES / theme / "contents" / "defaults"
    text = stock(target).read_text(encoding="utf-8")
    chosen = {r"^ColorScheme=.*$": "ColorScheme=" + colours, r"^Theme=breeze(-dark)?$": "Theme=" + icons}
    for pattern, replacement in {**DEFAULTS, **chosen}.items():
        text = re.sub(pattern, replacement, text, flags=re.MULTILINE)
    target.write_text(text, encoding="utf-8")


def set_splash(theme):
    """Wallpaper, WaveOS mark, progress bar, and credit in place of Plasma's splash."""
    target = THEMES / theme / SPLASH
    aside = target.with_name(target.name + ".stock")
    if target.exists() and not aside.exists():
        stock(target)
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(SPLASH_QML.read_text(encoding="utf-8"), encoding="utf-8")
    images = target.parent / "images"
    images.mkdir(parents=True, exist_ok=True)
    subprocess.run([sys.executable, str(SPLASH_MARK), str(images / "waveos.png")], check=True)


def main(layout):
    for theme, (name, description, colours, icons) in NAMES.items():
        rename(theme, name, description)
        set_defaults(theme, colours, icons)
        set_splash(theme)
        target = THEMES / theme / LAYOUT
        if target.exists() or target.with_name(target.name + ".stock").exists():
            stock(target)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(layout.read_text(encoding="utf-8"), encoding="utf-8")
    for theme, (colours, icons) in KUBUNTU.items():
        if not (THEMES / theme / "contents" / "defaults").exists() and not (THEMES / theme / "contents" / "defaults.stock").exists():
            continue
        set_defaults(theme, colours, icons)
        target = THEMES / theme / LAYOUT
        if target.exists() or target.with_name(target.name + ".stock").exists():
            stock(target)
            target.write_text(layout.read_text(encoding="utf-8"), encoding="utf-8")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
