#!/bin/sh
# Installs the Photos built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# It needs to run: Qt SQL's SQLite driver (libqt6sql6-sqlite), Qt Multimedia's QML types
# (qml6-module-qtmultimedia) for videos, and ffmpegthumbs for their thumbnails. KDE's
# Gwenview, which it stands in for as the library of pictures, is hidden already (Preview's
# install hides it; Preview opens a single picture).
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
