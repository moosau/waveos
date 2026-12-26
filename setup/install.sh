#!/bin/sh
# Installs Setup, built by build.sh. Run as root. It is started at the very start of every
# session (system/first-login installs its autostart entry) and ends at once for an
# account that has been through it.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
