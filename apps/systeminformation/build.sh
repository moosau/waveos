#!/bin/sh
# Builds WaveOS's System Information. Run in the VM as the desktop user. Needs cmake, the Qt 6
# base and declarative development packages, KWindowSystem's, and WaveOS.Design installed
# (the design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
