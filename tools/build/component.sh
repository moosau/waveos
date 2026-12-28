#!/bin/sh
# Sourced by components with a standard CMake build. Run in a separate shell
# for each component so the caller's stage and installation paths stay intact.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/$(basename "$here")"
. "$here/../../scripts/cmake-fresh.sh"
cmake_fresh "$here" "$build"
cmake -S "$here" -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build "$build" --parallel "${WAVEOS_JOBS:-$(nproc)}"
