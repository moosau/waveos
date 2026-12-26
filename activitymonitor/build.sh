#!/bin/sh
# Builds WaveOS's Activity Monitor. Run in the VM as the desktop user. Needs cmake, the Qt 6
# base and declarative development packages, KService's
# and KWindowSystem's, and WaveOS.Design installed (the design stage).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/activitymonitor"

. "$here/../scripts/cmake-fresh.sh"
cmake_fresh "$here" "$build"
cmake -S "$here" -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
# As many compilers at once as there are processors.
cmake --build "$build" --parallel "$(nproc)"
