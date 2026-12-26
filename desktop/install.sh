#!/bin/sh
# Installs the small pieces the layout uses: the KWin scripts and the tooltip background.
# Run as root.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

place() {
    rm -rf "$2"
    mkdir -p "$2"
    cp -r "$1/." "$2/"
    chmod -R a+rX "$2"
}

# The menu bar was once two Plasma widgets; it is shell/ now.
rm -rf /usr/share/plasma/plasmoids/WaveOSClearPanel /usr/share/plasma/plasmoids/WaveOSAppName
# Search's key script went by another name in the release before this one: left, both
# scripts would hear the same keys.
rm -rf /usr/share/kwin/scripts/waveos-spotlight-key
place "$here/search-key" /usr/share/kwin/scripts/waveos-search-key
place "$here/screenshot-key" /usr/share/kwin/scripts/waveos-screenshot-key
place "$here/front-window" /usr/share/kwin/scripts/waveos-front-window

# The tooltip background of the default Plasma style, in each of the variants Plasma
# picks between by what the compositor can do. The originals are diverted, not
# overwritten, so an update of plasma-desktoptheme leaves ours in place.
style=/usr/share/plasma/desktoptheme/default
for variant in "" translucent/ opaque/ solid/; do
    tooltip="$style/${variant}widgets/tooltip.svgz"
    [ -e "$tooltip" ] || [ -e "$tooltip.stock" ] || continue
    dpkg-divert --quiet --rename --divert "$tooltip.stock" --add "$tooltip"
    install -Dm644 "$here/tooltip/tooltip.svgz" "$tooltip"
done
