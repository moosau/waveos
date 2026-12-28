#!/bin/sh
# Builds WaveOS's Activity Monitor. Run in the VM as the desktop user. Needs cmake, the Qt 6
# base and declarative development packages, KService's
# and KWindowSystem's, and WaveOS.Design installed (the design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
