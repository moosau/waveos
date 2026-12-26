#!/bin/sh
# Installs the Calendar built by build.sh, and its agent, which starts with every session.
# Run as root.
#   install.sh /path/to/build/dir
# The agent tells of events' and reminders' alerts in its stead, so Evolution's own alarm
# notifier (GNOME's windows) is kept from starting with the session: its autostart entry is
# diverted, as a package's file is put aside on Debian, so that an update of
# evolution-data-server does not bring it back. KDE's calendar apps, where installed, are
# taken out of the launcher: WaveOS has one Calendar.
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"

alarms=/etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop
if command -v dpkg-divert > /dev/null; then
    dpkg-divert --quiet --local --rename --divert "$alarms.waveos-disabled" --add "$alarms"
fi

overrides=/usr/local/share/applications
REPLACED="org.kde.merkuro.calendar org.kde.korganizer"
install -d "$overrides"
for entry in $REPLACED; do
    [ -f "/usr/share/applications/$entry.desktop" ] || continue
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Calendar
Exec=waveos-calendar
Icon=org.waveos.Calendar
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
