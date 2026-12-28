#!/bin/sh
# The Dock is part of the shell (shell/qml/Dock.qml). This takes away the one before it, the
# legacy Plasma dock widget of WaveOS 0.9.82 and older. Run as root.
set -eu

rm -rf /usr/share/plasma/plasmoids/PearDock /usr/share/plasma/layout-templates/PearDock.panel \
    /usr/lib/*/qt6/qml/PearDock /usr/share/kwin/scripts/waveos-dock-reveal
for picture in launchpad.svg user-trash.svg user-trash-full.svg; do
    rm -f "/usr/share/extras/$picture"
done
rmdir /usr/share/extras 2> /dev/null || true
