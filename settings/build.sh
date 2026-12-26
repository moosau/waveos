#!/bin/sh
# Builds WaveOS's Settings app. Run in the VM as the desktop user. Needs cmake and the Qt 6
# base and declarative development packages.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/settings"

. "$here/../scripts/cmake-fresh.sh"
cmake_fresh "$here" "$build"
cmake -S "$here" -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
# As many compilers at once as there are processors: with no number, make starts one
# for every file, which once took all the memory there was.
cmake --build "$build" --parallel "$(nproc)"
