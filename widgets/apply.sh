#!/bin/sh
# Sets what the patched style reads from its settings. Run as the desktop user.
set -eu

# Menus let what is behind them show through, blurred, as in WaveOS.
kwriteconfig6 --file breezerc --group Style --key MenuOpacity 80

# Menu text in the system font's regular weight. The kit's menus are set in a medium (510), but
# measured menus (2026-11-21) carry the ink of Inter's regular, and its
# medium is 16% heavier.
font=$(kreadconfig6 --file kdeglobals --group General --key font --default "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1")
kwriteconfig6 --file kdeglobals --group General --key menuFont "$(printf '%s' "$font" | awk -F, -v OFS=, '{ $5 = 400; print }')"
