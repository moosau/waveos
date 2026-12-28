#!/bin/sh
# Builds this repo's kscreenlocker: Ubuntu's source package, plus
#   - greeter.patch        a lock screen that runs the login interface from inside its binary;
#   - interfacehost.*      the objects that interface expects, backed by a locked session;
#   - ../status            battery and network status;
#   - ../interface         the login interface, the same one SDDM's greeter carries.
# Leaves the .deb files in the build directory. Run in the VM as the desktop user;
# needs `apt-get build-dep kscreenlocker` and devscripts.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
login=$(cd "$here/.." && pwd)
work="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/kscreenlocker"
scripts=$(cd "$here/../../../scripts" && pwd)
. "$scripts/deb-build.sh"

# Built again only when Ubuntu's source version or what is added to it has changed.
key=$(deb_key kscreenlocker "$scripts/deb-build.sh" "$here" "$login/status" "$login/interface")
if deb_unchanged "$work" "$key"; then
    echo "kscreenlocker: unchanged since it was last built; keeping those packages"
    exit 0
fi
rm -rf "$work"
mkdir -p "$work"
cd "$work"
apt-get source kscreenlocker
cd kscreenlocker-*/

patch -p1 < "$here/greeter.patch"
cp "$here"/interfacehost.* "$login"/status/* greeter/
cp -r "$login/interface" greeter/interface

dch --local +waveos "The lock screen runs the login interface."
deb_build
deb_done "$work" "$key"
ls -1 "$work"/*.deb
