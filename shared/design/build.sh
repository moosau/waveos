#!/bin/sh
# Builds WaveOS.Design, the design system's QML module, and its gallery. Run in the VM as the
# desktop user. Needs cmake, the Qt 6 base and declarative development packages and
# KDE's KConfig and KWindowSystem (the glass's blur).
#
# The tokens are not made here: Tokens.qml and the files beside it are generated from
# the design kit by tokens/build.py and kept in the repository (README.md says how).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/design"

. "$here/../../scripts/cmake-fresh.sh"
cmake_fresh "$here" "$build"
cmake -S "$here" -B "$build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
# As many compilers at once as there are processors.
cmake --build "$build" --parallel "$(nproc)"
