# Where the kit's pictures come from

The app icon pictures in `kit/light` and `kit/dark` are WaveOS's app set. Most are the
macOS-style artwork of pearOS's `pearOS-blue` icon theme and its dock's Launchpad pictures,
kept in `artwork/` (with their vector sources in `artwork/svg/`) and rendered to 512 x 512
PNGs by `apps.py`; `artwork/README.md` lists where each one comes from and credits its
upstream authors. They are licensed GPL-3.0-or-later as part of WaveOS.

The remaining pictures are WaveOS's own drawings made by `apps.py` beside this file:
`folder` and `downloads` are blue folders, and `trash` is WaveOS's plain light can with
its lid, handle and ribs, as it was before the macOS-style set. `folder`, `downloads` and
`trash` are pictures on nothing. Each app has one picture in each set; only the Launchpad
(`apps`) differs between light and dark.

To change an icon, edit `apps.py` (or replace the picture in `artwork/`) and run:

    python3 system/icons/apps.py            # every icon
    python3 system/icons/apps.py notes      # one app, or "folder", "downloads", "trash"

Needs python3-pil and numpy.
