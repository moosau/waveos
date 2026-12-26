#!/bin/sh
# Installs the packages build-patched.sh built, and keeps apt from replacing them.
#   install-patched.sh <directory holding the .deb files>
# Run as root. Of the packages built, every one that is installed here is replaced, not
# only the one that was changed: packages of one source depend on each other at exactly
# their own version, and with some at our version and some at Ubuntu's apt counts the
# rest as broken and mends that by removing whatever depends on them.
set -eu
debs=${1:?directory holding the built .deb files}

files=""
packages=""
for file in "$debs"/*.deb; do
    package=$(dpkg-deb -f "$file" Package)
    if dpkg-query -W -f='${Status}' "$package" 2> /dev/null | grep -q "ok installed"; then
        files="$files $file"
        packages="$packages $package"
    fi
done
[ -n "$files" ] || { echo "none of the packages in $debs is installed" >&2; exit 1; }

. "$(dirname "$0")/wait-dpkg.sh"
# shellcheck disable=SC2086
dpkg_install $files
# Ubuntu's own build would undo the change at the next upgrade.
# shellcheck disable=SC2086
apt-mark hold $packages
