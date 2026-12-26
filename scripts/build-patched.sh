#!/bin/sh
# Builds one of Ubuntu's source packages with this repo's changes on top, as .deb files.
# Every component that changes a piece of KDE's own code is built this way.
#   build-patched.sh <source package> <work directory name> <changelog line> <patch>...
# Leaves the .deb files in $WAVEOS_BUILD_DIR/<work directory name> (default ~/waveos-build).
# Run as the desktop user; needs the package's build dependencies and devscripts.
# Built again only when Ubuntu's source version or a patch has changed (deb-build.sh).
set -eu
scripts=$(cd "$(dirname "$0")" && pwd)
. "$scripts/deb-build.sh"
source_package=$1
work="${WAVEOS_BUILD_DIR:-$HOME/waveos-build}/$2"
changelog=$3
shift 3

key=$(deb_key "$source_package" "$0" "$scripts/deb-build.sh" "$@")
if deb_unchanged "$work" "$key"; then
    echo "$source_package: unchanged since it was last built; keeping those packages"
    exit 0
fi
rm -rf "$work"
mkdir -p "$work"
cd "$work"
apt-get source "$source_package"
cd "$source_package"-*/

# A newer version of Ubuntu's can have a change of ours already, taken from the same place. That
# must not stop an update of a machine that compiles it for itself.
apply() {
    if patch -p1 --dry-run --forward --silent < "$1" > /dev/null 2>&1; then
        patch -p1 --forward < "$1"
    elif patch -p1 --dry-run --reverse --force --fuzz=0 --silent < "$1" > /dev/null 2>&1; then
        echo "$source_package has $(basename "$1") already: it can be taken out of WaveOS"
    else
        echo "$(basename "$1") does not go onto this version of $source_package" >&2
        patch -p1 --dry-run --forward < "$1" >&2 || true
        return 1
    fi
}
for patch in "$@"; do
    apply "$patch"
done

dch --local +waveos "$changelog"
deb_build
deb_done "$work" "$key"
ls -1 "$work"/*.deb
