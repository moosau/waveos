#!/bin/sh
# Installs the Music built by build.sh, and takes KDE's Elisa, which it stands in for, out of
# Search and the Applications view: it stays installed and can still be started by name.
# It needs to run: Qt Multimedia (libqt6multimedia6 and its FFmpeg plugin, which play the
# songs), Qt SQL's SQLite driver (libqt6sql6-sqlite) and QtCore's QML Settings
# (qml6-module-qtcore). Run as root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"

# Elisa, out of sight: a copy of its entry with NoDisplay set, in a folder before Ubuntu's, so
# nothing of Ubuntu's is changed. Audio files it was asked to open still open in it.
packaged=/usr/share/applications
overrides=/usr/local/share/applications
install -d "$overrides"
for entry in org.kde.elisa.desktop; do
    [ -f "$packaged/$entry" ] || continue
    awk '
        /^NoDisplay=/ && main { next }
        /^\[/ { if (main) { print "NoDisplay=true"; done = 1 } main = ($0 == "[Desktop Entry]") && !done }
        { print }
        END { if (main) print "NoDisplay=true" }
    ' "$packaged/$entry" > "$overrides/$entry"
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
