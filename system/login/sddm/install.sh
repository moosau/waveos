#!/bin/sh
# Installs the SDDM built by build.sh and makes it the login screen. Run as root.
#   install.sh /path/to/dir/with/debs
set -eu
here=$(cd "$(dirname "$0")" && pwd)
debs=${1:?directory holding the built .deb files}

. "$here/../../../scripts/wait-dpkg.sh"
dpkg_install "$debs"/sddm_*.deb
# Ubuntu's own sddm would put its greeter back, without the interface or the status code.
apt-mark hold sddm

# An empty theme name means the interface built into the greeter. The file sorts last so
# it wins over any package that names a theme.
install -Dm644 "$here/90-waveos.conf" /etc/sddm.conf.d/90-waveos.conf
# The login picture, copied to where this screen can read it.
install -Dm755 "$here/waveos-set-face" /usr/libexec/waveos-set-face
install -Dm644 "$here/org.waveos.set-face.policy" /usr/share/polkit-1/actions/org.waveos.set-face.policy
install -Dm644 "$here/50-waveos-face.rules" /etc/polkit-1/rules.d/50-waveos-face.rules
# The faces of accounts with no picture, built into the login and lock screens, for the other
# programs that show one (shared/accounts).
install -Dm644 -t /usr/share/waveos/faces "$here"/../interface/faces/face-*.png
# The one file to restyle the login screen with. Kept if it is already there.
[ -e /etc/sddm/login.conf ] || install -Dm644 "$here/login.conf" /etc/sddm/login.conf

echo "sddm shared/default-x-display-manager select sddm" | debconf-set-selections
echo /usr/bin/sddm > /etc/X11/default-display-manager
systemctl disable gdm3.service 2>/dev/null || true
systemctl enable sddm.service
