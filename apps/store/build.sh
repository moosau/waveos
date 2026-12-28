#!/bin/sh
# Builds WaveOS's Store. Run in the VM as the desktop user. Needs cmake, the Qt 6 base
# and declarative development packages, AppStream's and PackageKit's Qt libraries
# (libappstreamqt-dev, libpackagekitqt6-dev), KIO's and KWindowSystem's, and WaveOS.Design
# installed (the design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
