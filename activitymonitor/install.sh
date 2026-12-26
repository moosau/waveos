#!/bin/sh
# Installs the Activity Monitor built by build.sh, and takes KDE's System Monitor out of the
# launcher: WaveOS has one Activity Monitor. Run as root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

# Entries here come before the packaged ones of the same name, so nothing of Ubuntu's is
# overwritten.
overrides=/usr/local/share/applications
# The launcher entries of the other system monitors that may be installed: KDE's and
# GNOME's. Whatever asks for one of these gets WaveOS's Activity Monitor.
REPLACED="org.kde.plasma-systemmonitor org.gnome.SystemMonitor gnome-system-monitor"

cmake --install "$build"

install -d "$overrides"
for entry in $REPLACED; do
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Activity Monitor
Exec=waveos-activitymonitor
Icon=utilities-system-monitor
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
