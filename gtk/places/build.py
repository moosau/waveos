#!/usr/bin/env python3
"""Writes WaveOS's folder icons: the blue folder of the WaveOS kit (system/icons/kit/light/folder.png)
redrawn as a scalable picture, and the same folder with a sign pressed into its front for each
of the account's own folders, as Files shows them.

The folder's measures and colours are read off the kit's 256 px picture: the back with its
tab from x 11 to 244 and y 34 to 220, a sheet of paper showing between y 56 and 67, the front
from y 67 to 225 with corners of 12; light blue at the top, deeper at the bottom.

They form a small icon theme, WaveOS-places, that the WaveOS icon themes stand on before Breeze,
so Files (and anything else that shows a folder) shows these in place of Breeze's flat ones.

The pictures are committed, so this only runs to change them.
"""

from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / "scalable" / "places"

FOLDER = """<defs>
  <linearGradient id="back" x1="0" y1="34" x2="0" y2="220" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="#7bc1ea"/><stop offset="1" stop-color="#5fa9da"/>
  </linearGradient>
  <linearGradient id="paper" x1="0" y1="56" x2="0" y2="70" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="#f7f7f7"/><stop offset="1" stop-color="#d2cfce"/>
  </linearGradient>
  <linearGradient id="front" x1="0" y1="67" x2="0" y2="225" gradientUnits="userSpaceOnUse">
    <stop offset="0" stop-color="#8bcef4"/><stop offset="1" stop-color="#65aedd"/>
  </linearGradient>
</defs>
<path d="M11 46 Q11 34 23 34 L80 34 Q86 34 89.5 39.5 L95 48 Q96 49 98 49 L232 49 Q244 49 244 61 L244 208 Q244 220 232 220 L23 220 Q11 220 11 208 Z" fill="url(#back)"/>
<rect x="19" y="55" width="217" height="40" rx="6" fill="url(#paper)"/>
<rect x="11" y="67" width="233" height="158" rx="12" fill="url(#front)"/>
<path d="M23 67.75 L232 67.75" stroke="#a4dcf9" stroke-width="1.5" stroke-linecap="round"/>
"""

# The sign on the front: drawn in a deeper blue, as if pressed into it, in a box about 72
# across round the middle of the front (128, 148).
INK = 'fill="none" stroke="#3b8ccb" stroke-opacity="0.62" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"'
SOLID = 'fill="#3b8ccb" fill-opacity="0.62"'

SIGNS = {
    # A page with its corner turned down and two lines of writing.
    "documents": f'<path {INK} d="M106 114 L138 114 L154 130 L154 182 L106 182 Z M138 114 L138 130 L154 130 M117 150 L143 150 M117 164 L143 164"/>',
    # An arrow down into a ring, Files's sign for Downloads.
    "download": f'<circle {INK} cx="128" cy="148" r="33"/><path {INK} d="M128 128 L128 166 M114 153 L128 167 L142 153"/>',
    # A screen on a stand.
    "desktop": f'<rect {INK} x="96" y="120" width="64" height="44" rx="5"/><path {INK} d="M128 164 L128 178 M112 180 L144 180"/>',
    # A house.
    "home": f'<path {INK} d="M96 148 L128 120 L160 148 M104 141 L104 178 L152 178 L152 141 M121 178 L121 160 L135 160 L135 178"/>',
    # A picture of hills under a sun.
    "pictures": f'<rect {INK} x="96" y="122" width="64" height="52" rx="5"/><path {INK} d="M100 168 L118 148 L132 162 L141 154 L156 168"/><circle {SOLID} cx="142" cy="137" r="5.5"/>',
    # Two notes joined.
    "music": f'<path {INK} d="M116 168 L116 124 L148 116 L148 160"/><circle {SOLID} cx="109" cy="170" r="9"/><circle {SOLID} cx="141" cy="162" r="9"/>',
    # A film's frame with a play sign.
    "videos": f'<rect {INK} x="96" y="122" width="64" height="52" rx="6"/><path {SOLID} d="M120 134 L142 148 L120 162 Z"/>',
    # A ruled page with a pencil line across.
    "templates": f'<path {INK} d="M106 114 L150 114 L150 182 L106 182 Z M116 132 L140 132 M116 146 L140 146 M116 160 L130 160"/>',
    # A person.
    "publicshare": f'<circle {INK} cx="128" cy="132" r="12"/><path {INK} d="M104 178 Q104 154 128 154 Q152 154 152 178"/>',
    # A globe.
    "remote": f'<circle {INK} cx="128" cy="148" r="32"/><path {INK} d="M96 148 L160 148 M128 116 Q110 148 128 180 Q146 148 128 116"/>',
}

# Which icon names show which picture. The names are those of the freedesktop icon naming
# specification and of Breeze, which Files and GIO ask for.
NAMES = {
    None: ["folder", "inode-directory", "folder-open", "folder-drag-accept", "folder-blue"],
    "documents": ["folder-documents"],
    "download": ["folder-download", "folder-downloads"],
    "desktop": ["folder-desktop", "user-desktop"],
    "home": ["user-home", "folder-home"],
    "pictures": ["folder-pictures", "folder-images"],
    "music": ["folder-music", "folder-sound"],
    "videos": ["folder-videos", "folder-video"],
    "templates": ["folder-templates"],
    "publicshare": ["folder-publicshare", "folder-public"],
    "remote": ["folder-remote", "folder-network"],
}


def picture(sign):
    body = FOLDER + (SIGNS[sign] if sign else "")
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">\n'
        + body
        + "</svg>\n"
    )


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.svg"):
        old.unlink()
    for sign, names in NAMES.items():
        for name in names:
            (OUT / f"{name}.svg").write_text(picture(sign), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
