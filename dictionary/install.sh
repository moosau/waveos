#!/bin/sh
# Installs the Dictionary built by build.sh, which also opens dict:// links. Run as root.
#   install.sh /path/to/build/dir
# What it needs to run: a word list in /usr/share/dict (wamerican, which Ubuntu installs),
# qml6-module-qt-labs-platform (its menus in the menu bar) and qml6-module-qtcore. No
# dictionary data is installed: its definitions come from Wiktionary, online.
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
