#!/bin/sh
# Installs the System Information built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# What its report reads, where installed: pciutils (lspci), usbutils (lsusb),
# NetworkManager (nmcli), CUPS (lpstat), fontconfig (fc-list) and BlueZ; a part whose
# tool is missing says it has nothing to list.
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
