#!/bin/sh
# Installs the window decoration built by build.sh, how windows open and close, and the
# terminal's look. Run as root.
#   install.sh /path/to/build/dir
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build=${1:?the directory build.sh built into}

cmake --install "$build"
# The glass effect, built beside the decoration (build.sh). KWin loads it when it next
# starts, in place of its own blur (system/fixed-look's kwinrc).
cmake --install "$(dirname "$build")/glass"

# Windows open and close with WaveOS's timing (effect/), in place of KWin's own
# "scale", which system/fixed-look/xdg/kwinrc turns off. KWin finds an effect by the name
# of its directory, which has to be the Id in its metadata.
effect=/usr/share/kwin/effects/waveos_windowopen
rm -rf "$effect"
install -Dm644 "$here/effect/metadata.json" "$effect/metadata.json"
install -Dm644 "$here/effect/contents/code/main.js" "$effect/contents/code/main.js"

# Overview and App Windows as WaveOS has them (overview/), in place of KWin's own
# Overview; system/fixed-look's kwinrc turns it on. Its effect went by another name in the
# release before this one: left, KWin would load both and both would take the same keys.
rm -rf /usr/share/kwin/effects/waveos_missioncontrol
overview=/usr/share/kwin/effects/waveos_overview
rm -rf "$overview"
mkdir -p "$overview"
cp -r "$here/overview/." "$overview/"
find "$overview" -type d -exec chmod 755 {} +
find "$overview" -type f -exec chmod 644 {} +

# Konsole looks like Terminal with its default profile: the profiles and their colours
# where Konsole looks for them for every account, and the light one as the default.
install -Dm644 -t /usr/share/konsole "$here"/konsole/*.profile "$here"/konsole/*.colorscheme \
    "$here/konsole/WaveOS.bashrc" "$here/konsole/waveos-tab-close.svg"
# Its tabs as WaveOS's window tabs (konsolerc's TabBar group names this).
install -Dm644 "$here/konsole/tabs.qss" /usr/share/konsole/waveos-tabs.qss
install -Dm644 "$here/konsole/konsolerc" /etc/xdg/konsolerc
# What switches the terminal between the light and dark profiles with the system (the
# shell runs it).
install -Dm755 "$here/konsole/waveos-terminal-look" /usr/bin/waveos-terminal-look
# Without its two toolbars (Terminal has none; the menus are in the menu bar). They are
# Konsole's own layout files with the toolbars marked hidden, and are only read while
# their version matches the installed Konsole's (25.12); a newer Konsole uses its own.
install -Dm644 -t /usr/share/kxmlgui5/konsole "$here"/konsole/kxmlgui5/*.rc

# Haruna looks like Video Player: what it starts with for every account (haruna/), read
# before the account's own settings, as konsolerc is.
install -Dm644 "$here/haruna/haruna.conf" /etc/xdg/haruna/haruna.conf
