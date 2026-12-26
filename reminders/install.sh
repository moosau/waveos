#!/bin/sh
# Installs the Reminders built by build.sh. Run as root.
#   install.sh /path/to/build/dir
# Its due reminders are told of by Calendar's agent (calendar/), which watches every list.
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
