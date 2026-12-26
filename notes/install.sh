#!/bin/sh
# Installs the Notes built by build.sh, and takes KDE's and GNOME's note-taking apps out of
# the launcher, should they be there. Run as root.
#   install.sh /path/to/build/dir
# What it needs to run: libqt6sql6-sqlite (the notes are kept in SQLite),
# qml6-module-qtquick-dialogs (the export dialogs), qml6-module-qt-labs-platform (its menus
# in the menu bar) and qml6-module-qtcore (its settings).
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"

overrides=/usr/local/share/applications
REPLACED="org.kde.knotes org.gnome.Notes"
install -d "$overrides"
for entry in $REPLACED; do
    [ -f "/usr/share/applications/$entry.desktop" ] || continue
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Notes
Exec=waveos-notes
Icon=org.waveos.Notes
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
