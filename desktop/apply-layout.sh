#!/bin/sh
# Gives the running Plasma session the part of the WaveOS layout it still hosts, which is no
# panels: the menu bar and the Dock are the shell's. Run as the desktop user, from inside the
# session or with its bus address set.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

# The Dock of WaveOS 0.9.82 and older was one of those panels, and taking it away takes what
# the account had made of it: the apps kept in it, its size. They are put by first, for the
# shell's Dock to take over (shell/src/DockStore.cpp), which may start after this.
config="${XDG_CONFIG_HOME:-$HOME/.config}"
if grep -qs '^plugin=PearDock$' "$config/plasma-org.kde.plasma.desktop-appletsrc"; then
    mkdir -p "$config/waveos"
    cp "$config/plasma-org.kde.plasma.desktop-appletsrc" "$config/waveos/dock-before"
    cp "$config/plasmashellrc" "$config/waveos/dock-before-panels" 2> /dev/null || true
fi

qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$here/layout.js")"

# The script that brought back the Dock when it was a panel of Plasma's, and the effect and
# key script that went by other names in the release before this one, left on by an older
# WaveOS.
kwriteconfig6 --file kwinrc --group Plugins --key waveos-dock-revealEnabled --delete
kwriteconfig6 --file kwinrc --group Plugins --key waveos-spotlight-keyEnabled --delete
kwriteconfig6 --file kwinrc --group Plugins --key waveos_missioncontrolEnabled --delete
# The key that opens Search: Meta+Space, and Alt+Space, which is taken from KDE's own
# launcher (KRunner) so that it does not open in Search's place. A key the window
# manager already holds for something else is not given to a script, so both are written
# here; they are in force from the next login.
kwriteconfig6 --file kwinrc --group Plugins --key waveos-search-keyEnabled true
kwriteconfig6 --file kglobalshortcutsrc --group services --group org.kde.krunner.desktop --key _launch none
kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "WaveOS Search (Alt)" "Alt+Space,none,Search\\, from the key beside the space bar"
# Overview is WaveOS's own (windows/overview), on ⌃↑, ⌃↓ and the keyboard's
# Overview key, which KWin gives Present Windows by default: it is taken from there
# and written for Overview, as a key held already is not given to an effect. KDE's own
# overviews, which look nothing like it, are left without keys.
kwriteconfig6 --file kwinrc --group Plugins --key waveos_overviewEnabled true
for action in "ExposeAll:Toggle Present Windows (All desktops)" "Expose:Toggle Present Windows (Current desktop)" \
    "ExposeClass:Toggle Present Windows (Window class)" "Overview:Toggle Overview" "Grid View:Toggle Grid View" "Edit Tiles:Toggle Tiles Editor"; do
    kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "${action%%:*}" "none,none,${action#*:}"
done
kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "WaveOS Overview (key)" "Launch (C),none,Overview\\, from the keyboard's own key"
# The screenshot keys (Command-Shift-3, 4 and 5, and Print for the toolbar). Screenshots are
# the shell's own; KDE gives Spectacle Print and a handful of Meta keys, which are taken from
# it (its launcher entry no longer asks for them either: system/hidden-apps). Print is
# written for the toolbar below, once the script has started.
kwriteconfig6 --file kwinrc --group Plugins --key waveos-screenshot-keyEnabled true
for action in _launch FullScreenScreenShot CurrentMonitorScreenShot ActiveWindowScreenShot RectangularRegionScreenShot \
    WindowUnderCursorScreenShot RecordRegion RecordScreen RecordWindow OpenWithoutScreenshot; do
    kwriteconfig6 --file kglobalshortcutsrc --group services --group org.kde.spectacle.desktop --key "$action" none
done
# Which app is in front, for the menu bar: the window manager says, dialogs included.
kwriteconfig6 --file kwinrc --group Plugins --key waveos-front-windowEnabled true
# KWin's glow along a screen edge that is about to reveal a panel has nothing to announce.
kwriteconfig6 --file kwinrc --group Plugins --key screenedgeEnabled false
# The screen corners chosen for Overview before the effect went by its new name move to
# its group first, so the window manager reads them when it reconfigures below.
python3 "$here/forget-old-names.py" --hot-corners
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure
# Reconfiguring reads the settings but leaves a newly enabled script unstarted and an
# already loaded effect running.
qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect screenedge
# Print for the screenshot toolbar. A key held already is not given to a script, and in a session
# begun while Spectacle still had Print the script's entry has just been written with no key; so
# it is written now, after the start, and is in force from the next login.
sleep 1
kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "WaveOS Screenshot Toolbar (Print)" "Print,none,Screenshot and recording options"
