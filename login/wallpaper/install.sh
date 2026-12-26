#!/bin/sh
# Makes every account's desktop wallpaper available to the login and lock screens.
# Run as root. Sessions already running pick it up at their next login.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

install -Dm755 "$here/waveos-publish-wallpaper" /usr/libexec/waveos-publish-wallpaper
install -Dm644 -t /usr/lib/systemd/user "$here/waveos-publish-wallpaper.service" "$here/waveos-publish-wallpaper.path"
install -Dm644 "$here/waveos-login.conf" /usr/lib/tmpfiles.d/waveos-login.conf
systemd-tmpfiles --create /usr/lib/tmpfiles.d/waveos-login.conf

# For every account, and once at each login as well as on every change.
systemctl --global enable waveos-publish-wallpaper.path
mkdir -p /usr/lib/systemd/user/graphical-session.target.wants
ln -sf ../waveos-publish-wallpaper.service /usr/lib/systemd/user/graphical-session.target.wants/waveos-publish-wallpaper.service
