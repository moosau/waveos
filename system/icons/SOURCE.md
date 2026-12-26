# Where the kit's pictures come from

Every picture in `kit/light` and `kit/dark` is WaveOS's own drawing or a licensed icon,
made by the scripts beside this file. Each app has one picture in each set.

## Tiles

Each app's picture is a rounded tile in the app's colour, lighter at the top, with a white
line drawing centred on it. `apps.py` draws them: its table `APPS` gives each app's two
colours for the light set and the dark set (and `EDGES` the fine line round the tile).
They are 824 x 824 PNGs that the tile fills to its edges. The glyphs are Lucide icons
(ISC licence; `LICENSE-lucide.txt` must stay beside them), drawn by the renderer in
`apps.py` from the path data embedded there for `lucide-static` 1.96.0. To change one, or
add an app, edit the table and run:

    python3 system/icons/apps.py            # every tile, the folder and the trash can
    python3 system/icons/apps.py notes      # one app

## Files

`kit/light/files.png` and `kit/dark/files.png` are the icon of Files, drawn by `files.py`:
a blue folder on the white or dark tile whose front rises and falls as the wave of
WaveOS's mark (`shared/brand/waveosmark.py`), with a sheet of paper in it. They are
824 x 824 PNGs. To change them, change that and run:

    python3 system/icons/files.py

## Folder, Downloads and Trash

`folder.png` of each set (256 x 256, on nothing, so it shows as a folder rather than a
tile) is WaveOS's blue folder, drawn by `apps.py`: the back with its tab, and the front
rising and falling as the mark's wave. `apps.py` also draws `trash.png` (256 x 256): a
light can with its lid, handle and ribs. `downloads.png` of each set is `folder.png` with
a disc and a down arrow on its front, put there by `downloads.py`.

Needs python3-pil.
