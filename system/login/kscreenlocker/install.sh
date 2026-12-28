#!/bin/sh
# Installs the kscreenlocker built by build.sh. Run as root.
#   install.sh /path/to/dir/with/debs
# The lock screen is started fresh each time the session locks, so the next lock uses it.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
debs=${1:?directory holding the built .deb files}

# The settings module depends on the library at exactly its own version, so the two
# move together.
. "$here/../../../scripts/wait-dpkg.sh"
dpkg_install "$debs"/libkscreenlocker6_*.deb "$debs"/kde-config-screenlocker_*.deb
# Ubuntu's own build would put the stock lock screen back.
apt-mark hold libkscreenlocker6 kde-config-screenlocker
