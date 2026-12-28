#!/bin/sh
# Installs the Font Book built by build.sh, and makes it what opens font files. Run as root.
#   install.sh /path/to/build/dir
# KDE's font viewer (kfontview) and GNOME's (purged already) are hidden: a font file that
# asks for one by name gets Font Book. What it needs to run: qml6-module-qtquick-dialogs
# (Add Fonts), qml6-module-qt-labs-platform (its menus in the menu bar), qml6-module-qtcore
# and fontconfig (fc-cache, which makes the fonts it installs known).
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"

overrides=/usr/local/share/applications
install -d "$overrides"
for entry in org.kde.kfontview org.gnome.font-viewer; do
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Font Book
Exec=waveos-fontbook %F
Icon=org.waveos.FontBook
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
