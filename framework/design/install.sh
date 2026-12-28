#!/bin/sh
# Installs what build.sh built: the WaveOS.Design module into Qt's QML import path, where
# every program that imports it finds it, its C++ header, and waveos-design-gallery. Run as
# root.
#   install.sh /path/to/build/dir
set -eu
build=${1:?the directory build.sh built into}

cmake --install "$build"
