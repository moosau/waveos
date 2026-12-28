#!/bin/sh
# Builds WaveOS's Photos. Run in the VM as the desktop user. Needs cmake, the Qt 6 base,
# declarative and multimedia development packages, KIO's and KWindowSystem's
# (libkf6kio-dev, libkf6windowsystem-dev), and WaveOS.Design installed (the design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
