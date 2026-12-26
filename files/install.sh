#!/bin/sh
# Installs the Files built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# It installs waveos-files, its launcher entry (org.waveos.Files.desktop, which opens
# folders: inode/directory) and the session bus service through which other programs'
# "Show in Folder" reaches it (org.freedesktop.FileManager1).
set -eu
build=${1:?the directory build.sh built into}

# The release before this one installed the file manager under another program name and with
# another launcher entry: what it left would still answer for folders and for
# org.freedesktop.FileManager1 beside the ones installed here.
rm -f /usr/bin/waveos-finder /usr/share/applications/org.waveos.Finder.desktop \
    /usr/share/dbus-1/services/org.waveos.Finder.FileManager1.service

cmake --install "$build"
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
