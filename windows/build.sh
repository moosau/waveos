#!/bin/sh
# Builds the WaveOS window decoration in decoration/, and the glass effect in glass/. Run in
# the VM as the desktop user.
# Needs cmake, extra-cmake-modules, libkdecorations3-dev and the KF6 CoreAddons dev package.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/decoration"

. "$here/../scripts/cmake-fresh.sh"
cmake_fresh "$here/decoration" "$build"
cmake -S "$here/decoration" -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
# As many compilers at once as there are processors: with no number, make starts one
# for every file, which once took all the memory there was.
cmake --build "$build" --parallel "$(nproc)"

# The glass: a KWin effect, built against the installed KWin (needs kwin-dev and the
# XCB headers its own headers include).
glass="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/glass"
cmake_fresh "$here/glass" "$glass"
cmake -S "$here/glass" -B "$glass" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build "$glass" --parallel "$(nproc)"
