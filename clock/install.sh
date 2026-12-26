#!/bin/sh
# Installs the Clock built by build.sh, and takes GNOME's and KDE's clocks out of the
# launcher: WaveOS has one Clock. Run as root.
#   install.sh /path/to/build/dir
# What it needs to run: qml6-module-qt-labs-platform (its menus in the menu bar),
# qml6-module-qtquick-shapes (the world map), qml6-module-qtcore (its settings), the time
# zone database (tzdata: its cities), systemd's user manager (the alarms and timers go off
# through it) and PipeWire's pw-play or PulseAudio's paplay (their sounds).
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"

# Entries here come before the packaged ones of the same name, so nothing of Ubuntu's is
# overwritten. Whatever asks for one of these gets WaveOS's Clock.
overrides=/usr/local/share/applications
REPLACED="org.gnome.clocks org.kde.kclock"
install -d "$overrides"
for entry in $REPLACED; do
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Clock
Exec=waveos-clock
Icon=org.waveos.Clock
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
