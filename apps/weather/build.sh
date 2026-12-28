#!/bin/sh
# Builds WaveOS's Weather. Run in the VM as the desktop user. Needs cmake, the Qt 6 base and
# declarative development packages, KF6 WindowSystem's, and WaveOS.Design installed (the
# design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
