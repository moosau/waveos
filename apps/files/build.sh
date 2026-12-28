#!/bin/sh
# Builds WaveOS's Files. Run in the VM as the desktop user. Needs cmake, the Qt 6 base and
# declarative development packages, KIO's (libkf6kio-dev, with KCoreAddons, KService,
# KConfig), KWindowSystem's, and WaveOS.Design installed (the design stage).
. "$(dirname "$0")/../../tools/build/component.sh"
