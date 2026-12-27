# Where the kit's pictures come from

Every picture in `kit/light` and `kit/dark` is original WaveOS artwork, drawn by
`apps.py` beside this file and licensed GPL-3.0-or-later as part of WaveOS. They carry
WaveOS's rounded tiles with gradients, gloss, soft shadows and layered objects, keeping
the richness of WaveOS's older app icons without using another vendor's artwork or icon
data. Each app has one picture in each set; both appearances share the coloured drawing.

To change an icon, edit `apps.py` and run:

    python3 system/icons/apps.py            # every icon
    python3 system/icons/apps.py notes      # one app, or "folder", "downloads", "trash"

Needs python3-pil and numpy.
