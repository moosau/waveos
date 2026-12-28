#!/bin/sh
# Builds the programs that give the second screen its own keyboard, pointer and pen.
# Run as the desktop user. Needs a C compiler, libwayland-dev,
# plasma-wayland-protocols and kwin-dev.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/screens"
# How a program asks a KDE desktop to take input from it.
protocol=/usr/share/plasma-wayland-protocols/fake-input.xml

mkdir -p "$build"
wayland-scanner client-header "$protocol" "$build/fake-input-client-protocol.h"
wayland-scanner private-code "$protocol" "$build/fake-input-protocol.c"
# shellcheck disable=SC2046
cc -O2 -Wall -Wextra -I"$build" -o "$build/waveos-screens-input" \
    "$here/input/waveos-screens-input.c" "$build/fake-input-protocol.c" \
    $(pkg-config --cflags --libs wayland-client libsystemd)

# The window manager's side: reads those devices itself, pen pressure and all.
. "$here/../../scripts/cmake-fresh.sh"
cmake_fresh "$here/seat" "$build/seat"
cmake -S "$here/seat" -B "$build/seat" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr >/dev/null
cmake --build "$build/seat" -j"$(nproc)"
