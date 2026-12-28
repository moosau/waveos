#!/bin/sh
# Gives the account running it the WaveOS desktop, once install.sh has installed it: the
# panel layout, the window frame, and the settings the patched components read. Run as
# the desktop user from inside the Plasma session, then log out and in.
set -eu
repo=$(cd "$(dirname "$0")" && pwd)

sh "$repo/compositor/apply.sh"
sh "$repo/distribution/patches/apply.sh"
sh "$repo/distribution/gtk/apply.sh"
sh "$repo/system/icons/apply.sh"
sh "$repo/system/colors/apply.sh"
sh "$repo/desktop/shell/apply.sh"
# Last: it restarts the shell.
sh "$repo/desktop/apply-layout.sh"
# The settings of accounts set up before this release move to the names WaveOS uses now.
# After the layout, not before: while it reconfigures the window manager, the window manager
# writes back the table of shortcuts it read when the session started, old names and all,
# over anything written before that.
python3 "$repo/desktop/forget-old-names.py"
