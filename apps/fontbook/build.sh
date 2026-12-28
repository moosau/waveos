#!/bin/sh
# Builds WaveOS's Font Book. Run in the VM as the desktop user. Needs cmake, the Qt 6 base
# and declarative development packages, KF6 WindowSystem's, libfontconfig-dev and
# libfreetype-dev, and WaveOS.Design installed (the design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
