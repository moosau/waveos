#!/bin/sh
# Installs the Voice Memos built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# What it needs to run: qml6-module-qtmultimedia (playing, and Qt Multimedia's FFmpeg
# backend, which records the AAC), qml6-module-qt-labs-platform (its menus in the menu bar)
# and qml6-module-qtcore. KDE's sound recorder is not installed, so nothing is hidden.
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
