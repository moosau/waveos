#!/bin/sh
# Installs the Stickies built by build.sh, and takes KDE's notes on the desktop (KNotes)
# out of the launcher should it be there. Run as root.
#   install.sh /path/to/build/dir
# What it needs to run: XWayland (each note is put back where it was left, which only an
# X11 window can ask for), qml6-module-qtquick-dialogs (Import and Export Text),
# qml6-module-qt-labs-platform (its menus in the menu bar) and qml6-module-qtcore.
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"

overrides=/usr/local/share/applications
install -d "$overrides"
for entry in org.kde.knotes; do
    [ -f "/usr/share/applications/$entry.desktop" ] || continue
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Stickies
Exec=waveos-stickies
Icon=org.waveos.Stickies
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
