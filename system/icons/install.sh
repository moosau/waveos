#!/bin/sh
# Installs the kit's pictures and gives every app its WaveOS icon, now and whenever an app
# is installed or removed later. Run as root.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
kit=/usr/share/waveos/icons

for set in light dark; do
    install -d "$kit/$set"
    # The kit's pictures of the file manager, the store, the video player's app and the
    # browser went by other names in the release before this one: the old files go.
    for old in finder appstore quicktime safari; do
        rm -f "$kit/$set/$old.png"
    done
    install -m644 "$here/kit/$set"/*.png "$kit/$set/"
done

install -Dm755 "$here/waveos-app-icons" /usr/libexec/waveos-app-icons
install -Dm644 -t /usr/lib/systemd/system "$here/waveos-app-icons.service" "$here/waveos-app-icons.path"
/usr/libexec/waveos-app-icons
systemctl daemon-reload
systemctl enable --now waveos-app-icons.path
