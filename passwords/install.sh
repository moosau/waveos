#!/bin/sh
# Installs Passwords built by build.sh, and takes the keyring managers out of the launcher:
# WaveOS has one Passwords, which is also its Keyring Access. Run as root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

# Entries here come before the packaged ones of the same name, so nothing of Ubuntu's is
# overwritten.
overrides=/usr/local/share/applications
# KDE's wallet manager and GNOME's Passwords and Keys (Seahorse), where either is installed
# again: whatever asks for one of them gets Passwords.
REPLACED="org.kde.kwalletmanager org.kde.kwalletmanager5 org.gnome.seahorse.Application"

cmake --install "$build"

install -d "$overrides"
for entry in $REPLACED; do
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Passwords
Exec=waveos-passwords
Icon=org.waveos.Passwords
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
