# Where the kit's pictures come from

Every picture in `kit/light` and `kit/dark` is original WaveOS artwork, drawn by
`apps.py` beside this file and licensed GPL-3.0-or-later as part of WaveOS. The Settings
icon, the Notes icon and the Spotlight/Apps icon are the project's glossy artwork, kept in
`artwork/settings.png`, `artwork/notes.png` and `artwork/spotlight.png` and resized into
both sets by `apps.py`. The other app icons carry WaveOS's rounded tiles with gradients,
gloss, soft shadows and layered objects, keeping the richness of WaveOS's older app icons
without using another vendor's artwork or icon data. `folder`, `downloads` and `trash` are pictures on nothing; `trash` is
WaveOS's plain light can with its lid, handle and ribs, as it was before the macOS-style
set. Each app has one picture in each set; both appearances share the coloured drawing.

To change an icon, edit `apps.py` and run:

    python3 system/icons/apps.py            # every icon
    python3 system/icons/apps.py notes      # one app, or "folder", "downloads", "trash"

Needs python3-pil and numpy.
