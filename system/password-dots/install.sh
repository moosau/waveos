#!/bin/sh
# Sets the size of the dot in password fields for every user and toolkit. Run as root.
# Programs pick it up when they next start; the login screen at the next boot.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

install -Dm644 "$here/WaveOSPasswordDots.ttf" /usr/share/fonts/truetype/waveos/WaveOSPasswordDots.ttf
install -Dm644 "$here/75-waveos-password-dots.conf" /etc/fonts/conf.d/75-waveos-password-dots.conf
fc-cache -f
