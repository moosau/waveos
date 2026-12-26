#!/usr/bin/env python3
"""Writes the two WaveOS colour schemes, WaveOSDark.colors and WaveOSLight.colors.

Each is Plasma's Breeze scheme of the same mode with the colours below put over it, so
that everything a scheme has to define is defined. The colours are WaveOS's: a sidebar a
step away from the content beside it, a title bar the
same colour as that content, and WaveOS blue as the accent. The text, the rows of a list
and the accent are WaveOS's system colours: labels are black or white at 85 %, lesser
labels at 50 % and 55 %,
both worked out here over the content's colour; every other row of a list is #F4F5F5,
or white at 5 % in the dark; and blue is 0,122,255 in both.
Change them here and run this again; it needs the
Breeze schemes, so run it where they are still installed, or point it at copies of them:

    build.py [directory holding BreezeDark.colors and BreezeLight.colors]
"""

import configparser
import sys
from pathlib import Path

# Per scheme: its name, the Breeze scheme it starts from, and its colours as "r,g,b".
SCHEMES = {
    "WaveOSDark": {
        "base": "BreezeDark",
        "title": "WaveOS Dark",
        "content": "30,30,30",
        "content_alternate": "41,41,41",
        # Sidebars.
        "chrome": "22,22,22",
        "chrome_alternate": "28,28,28",
        "button": "58,58,60",
        "tooltip": "40,40,40",
        "text": "221,221,221",
        "text_dim": "154,154,154",
        # Measured (2026-11-19): the accent.
        "accent": "0,122,255",
        "on_accent": "255,255,255",
    },
    "WaveOSLight": {
        "base": "BreezeLight",
        "title": "WaveOS Light",
        "content": "255,255,255",
        "content_alternate": "244,245,245",
        "chrome": "229,229,229",
        "chrome_alternate": "236,236,236",
        "button": "255,255,255",
        "tooltip": "246,246,246",
        "text": "38,38,38",
        "text_dim": "127,127,127",
        # Measured (2026-11-19): the accent.
        "accent": "0,122,255",
        "on_accent": "255,255,255",
    },
}

# Which of a scheme's colours is the background of each of Plasma's colour sets, and its
# alternate. A title bar is "Header", and takes the content's colour so the two run
# together. A window is the content's colour too; its alternate is the sidebar's, which is
# where WaveOS's own sidebars take their colour from.
BACKGROUNDS = {
    "Colors:View": ("content", "content_alternate"),
    "Colors:Window": ("content", "chrome"),
    "Colors:Header": ("content", "content_alternate"),
    "Colors:Header][Inactive": ("content", "content_alternate"),
    "Colors:Complementary": ("chrome", "chrome_alternate"),
    "Colors:Button": ("button", "button"),
    "Colors:Tooltip": ("tooltip", "tooltip"),
    "Colors:Selection": ("accent", "accent"),
}


def scheme(name, colours, breeze):
    settings = configparser.RawConfigParser(interpolation=None, strict=False)
    settings.optionxform = str
    settings.read(breeze / (colours["base"] + ".colors"), encoding="utf-8")

    for section, (normal, alternate) in BACKGROUNDS.items():
        on_accent = section == "Colors:Selection"
        settings[section].update({
            "BackgroundNormal": colours[normal],
            "BackgroundAlternate": colours[alternate],
            "ForegroundNormal": colours["on_accent" if on_accent else "text"],
            "ForegroundInactive": colours["on_accent" if on_accent else "text_dim"],
            "ForegroundActive": colours["on_accent" if on_accent else "accent"],
            "ForegroundLink": colours["on_accent" if on_accent else "accent"],
            "DecorationFocus": colours["accent"],
            "DecorationHover": colours["accent"],
        })

    settings["WM"].update({
        "activeBackground": colours["content"],
        "inactiveBackground": colours["content"],
        "activeBlend": colours["content"],
        "inactiveBlend": colours["content"],
        "activeForeground": colours["text"],
        "inactiveForeground": colours["text_dim"],
    })

    general = settings["General"]
    for key in [key for key in general if key.startswith("Name")]:
        del general[key]
    general["ColorScheme"] = name
    general["Name"] = colours["title"]
    return settings


def main(breeze):
    here = Path(__file__).parent
    for name, colours in SCHEMES.items():
        with (here / (name + ".colors")).open("w", encoding="utf-8", newline="\n") as out:
            scheme(name, colours, breeze).write(out, space_around_delimiters=False)


if __name__ == "__main__":
    main(Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/usr/share/color-schemes"))
