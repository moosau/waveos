#!/bin/sh
# Has every account get the WaveOS desktop at its first login, without anyone running
# apply.sh for it: installs the per-account half of this repository and a program that
# applies it once per account and once more after each update. Run as root.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
account=/usr/share/waveos/account

# What apply.sh and the steps it runs read, at the same paths under $account.
NEEDED="apply.sh compositor/apply.sh distribution/patches/apply.sh distribution/gtk system/icons/apply.sh system/colors/apply.sh desktop/shell/apply.sh
        desktop/forget-old-names.py desktop/apply-layout.sh desktop/layout.js"

rm -rf "$account"
for item in $NEEDED; do
    install -d "$account/$(dirname "$item")"
    cp -r "$repo/$item" "$account/$item"
done
# Changes with every install, so that accounts set up before it are set up again.
date +%Y%m%d%H%M%S > "$account/VERSION"
chmod -R a+rX "$account"

install -Dm755 "$here/waveos-account-setup" /usr/libexec/waveos-account-setup
install -Dm644 "$here/waveos-account-setup.desktop" /etc/xdg/autostart/waveos-account-setup.desktop
install -Dm644 "$here/waveos-setup.desktop" /etc/xdg/autostart/waveos-setup.desktop
