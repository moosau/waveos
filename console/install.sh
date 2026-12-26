#!/bin/sh
# Installs the Console built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# It reads the system's journal, which the desktop user may read as a member of adm (as
# Ubuntu makes the first user), and WaveOS's reports in /var/log/waveos/reports, which are
# adm's too.
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
update-desktop-database --quiet /usr/share/applications 2> /dev/null || true
