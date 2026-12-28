#!/bin/sh
# Installs what keeps WaveOS up to date: the check for a newer release, run at start-up and
# daily, the update itself, which the shell starts when its dialog is accepted, and the
# putting off of it to a time chosen in Settings.
# Run as root.
#
# A public release needs no token. Where releases are kept in a private mirror, the machine
# needs its own token that may read them; it is not in this repository. Put it on a machine
# with
#   sudo install -Dm600 /dev/stdin /etc/waveos/update-token    (paste it, then Ctrl+D)
#
# Updates are installed only when their manifest is signed by the release signing key whose
# public half is installed here, from updater/waveos-release-key.pem. The private key is
# never in this repository.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)

# What is installed, for the check to compare releases with.
install -Dm644 "$repo/VERSION" /usr/share/waveos/VERSION

# The public key waveos-update checks every release manifest's signature against.
install -Dm644 "$here/waveos-release-key.pem" /usr/libexec/waveos-release-key.pem

install -Dm755 "$here/waveos-update-check" /usr/libexec/waveos-update-check
install -Dm755 "$here/waveos-update" /usr/libexec/waveos-update
# What waveos-update asks whether a release was installed whole; by hand, the same
# question for the release installed now: waveos-health /var/lib/waveos/bundles/current/build
install -Dm755 "$here/waveos-health" /usr/libexec/waveos-health
# What sees to it that only root can change the releases kept, whose install.sh is run as root.
install -Dm755 "$here/waveos-own-releases" /usr/libexec/waveos-own-releases
install -Dm755 "$here/waveos-update-schedule" /usr/libexec/waveos-update-schedule
install -Dm644 -t /usr/lib/systemd/system "$here/waveos-update-check.service" "$here/waveos-update-check.timer" "$here/waveos-update.service" "$here/waveos-update-schedule@.service"
install -Dm644 "$here/50-waveos-update.rules" /etc/polkit-1/rules.d/50-waveos-update.rules
install -d -m755 /var/lib/waveos /var/lib/waveos/bundles /etc/waveos

systemctl daemon-reload
systemctl enable --now waveos-update-check.timer
