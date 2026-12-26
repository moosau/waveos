#!/bin/sh
# For running WaveOS as a VirtualBox guest: the Guest Additions, and their clipboard and
# drag-and-drop service started in every Plasma session. Run as root.
# Without these the host reports "Drag and drop to guest not possible".
# The disc image is a copy of the machine this was run on, so the service is on every
# computer WaveOS is installed to; it starts only where the computer is a VirtualBox guest.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

DEBIAN_FRONTEND=noninteractive apt-get install -y virtualbox-guest-utils virtualbox-guest-x11
install -Dm644 "$here/vboxclient-wayland.desktop" /etc/xdg/autostart/vboxclient-wayland.desktop
