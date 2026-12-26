#!/bin/sh
# Builds WaveOS's Calendar and its agent. Run in the VM as the desktop user. Needs cmake, the
# Qt 6 base and declarative development packages, GLib's (libglib2.0-dev), KWindowSystem's,
# and WaveOS.Design installed (the design stage). Evolution Data Server and KF6 Holidays
# are used as installed, without their development files.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/calendar"

. "$here/../scripts/cmake-fresh.sh"
cmake_fresh "$here" "$build"
cmake -S "$here" -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
# As many compilers at once as there are processors.
cmake --build "$build" --parallel "$(nproc)"
