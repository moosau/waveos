#!/bin/sh
# Builds WaveOS's Preview. Run in the VM as the desktop user. Needs cmake, the Qt 6 base and
# declarative development packages (qt6-base-dev, qt6-declarative-dev), KWindowSystem's
# (libkf6windowsystem-dev), and WaveOS.Design installed (the design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
