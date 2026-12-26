#!/bin/sh
# Installs the Contacts built by build.sh, and takes KDE's address book apps, where
# installed, out of the launcher: WaveOS has one Contacts. Run as root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"

overrides=/usr/local/share/applications
REPLACED="org.kde.merkuro.contact org.kde.kaddressbook org.gnome.Contacts"
install -d "$overrides"
for entry in $REPLACED; do
    [ -f "/usr/share/applications/$entry.desktop" ] || continue
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Contacts
Exec=waveos-contacts
Icon=org.waveos.Contacts
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
