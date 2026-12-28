#!/bin/sh
# Builds this repo's SDDM: Ubuntu's source package, plus
#   - greeter.patch   a greeter that carries its login interface inside the binary and
#                     hands it battery and network status;
#   - ../status       the code that reads that status;
#   - ../interface    the login interface.
# Leaves the .deb files in the build directory. Run in the VM as the desktop user;
# needs `apt-get build-dep sddm` and devscripts.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
login=$(cd "$here/.." && pwd)
work="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/sddm"
scripts=$(cd "$here/../../../scripts" && pwd)
. "$scripts/deb-build.sh"

# Built again only when Ubuntu's source version or what is added to it has changed.
key=$(deb_key sddm "$0" "$scripts/deb-build.sh" "$here/greeter.patch" "$login/status" "$login/interface")
if deb_unchanged "$work" "$key"; then
    echo "sddm: unchanged since it was last built; keeping those packages"
    exit 0
fi
rm -rf "$work"
mkdir -p "$work"
cd "$work"
apt-get source sddm
cd sddm-*/

patch -p1 < "$here/greeter.patch"
cp "$login"/status/* src/greeter/
cp -r "$login/interface" src/greeter/interface

dch --local +waveos "Built-in login interface; battery and network status for the greeter."
deb_build
deb_done "$work" "$key"
ls -1 "$work"/*.deb
