#!/bin/sh
# Installs the second-screen programs built by build.sh. Run as root.
#   install.sh /path/to/build/dir
set -eu
here=$(cd "$(dirname "$0")" && pwd)
build=${1:?the directory build.sh built into}

install -Dm755 "$here/waveos-screens" /usr/bin/waveos-screens
install -Dm755 "$here/waveos-screens-session" /usr/libexec/waveos-screens-session
install -Dm755 "$here/waveos-screens-launch" /usr/libexec/waveos-screens-launch
install -Dm755 "$here/waveos-screens-systemd" /usr/libexec/waveos-screens-systemd
install -Dm644 "$here/place.js" /usr/share/waveos/screens/place.js
# Applies the chosen use of the displays whenever one is plugged in.
install -Dm644 "$here/waveos-screens-watch.desktop" /etc/xdg/autostart/waveos-screens-watch.desktop

# Keyboards and mice can be read only by the input group. The program is given that
# group rather than the account: it opens the devices it is told to and gives the group
# up, where an account in the group would let everything it runs read every key.
install -Dm755 -g input "$build/waveos-screens-input" /usr/libexec/waveos-screens-input
# Set after the group is: given both at once, this system's install leaves the bit off.
chmod 2755 /usr/libexec/waveos-screens-input
# A desktop takes input only from a program whose launcher entry says it may give it.
install -Dm644 "$here/input/waveos-screens-input.desktop" /usr/share/applications/waveos-screens-input.desktop
# Loaded by every KWin; it acts only in the second desktop's.
cmake --install "$build/seat" >/dev/null
# Its source, and what builds it again for a KWin that apt updates.
rm -rf /usr/share/waveos/screens/seat
install -Dm644 -t /usr/share/waveos/screens/seat "$here/seat/CMakeLists.txt" "$here/seat/main.cpp" \
    "$here/seat/libinputbackend.h" "$here/seat/metadata.json"
install -Dm755 "$here/seat/rebuild" /usr/libexec/waveos-screens-rebuild-seat
install -Dm644 "$here/seat/80waveos-screens-seat" /etc/apt/apt.conf.d/80waveos-screens-seat
mkdir -p /var/lib/waveos
dpkg-query -W -f '${Version}\n' kwin-wayland > /var/lib/waveos/screens-seat-kwin 2>/dev/null || true

echo "screens: waveos-screens installed"
