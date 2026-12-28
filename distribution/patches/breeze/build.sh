#!/bin/sh
# Builds this repo's Breeze, the style every Qt app draws its controls with: menus,
# buttons, fields, checkboxes, sliders and scroll bars in WaveOS's shapes
# (menus.patch, then controls.patch, which takes every control to the numbers of the
# design kit; both made against Breeze 6.6.4, and applied in that order).
# Run in the VM as the desktop user; see scripts/build-patched.sh.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

sh "$here/../../../scripts/build-patched.sh" breeze breeze-package "Menus and controls drawn as WaveOS draws them." "$here/menus.patch" "$here/controls.patch"
