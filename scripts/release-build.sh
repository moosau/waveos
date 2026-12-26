#!/bin/sh
# Builds a release of WaveOS once, ready-built, for every machine to install without
# compiling anything: builds and installs the checkout it is in, the way install.sh does,
# at the place machines keep releases, and packs that up. Run as root in the VM, from a
# checkout (scripts/vm.ps1 sync puts one at ~/waveos-desktop):
#
#   sudo sh scripts/release-build.sh
#
# Leaves /var/tmp/waveos-<version>-bundle.tar.zst: the source and its build directory as
# /var/lib/waveos/bundles/<version>/{source,build}, which is where a machine unpacks it,
# since what was built names the paths it was built at; and in the build directory
# "compat", the Ubuntu packages it was built against, which a machine must have at those
# versions to use it (updater/waveos-update). The VM itself is left with this release
# installed, for the release's tests.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
version=$(cat "$here/VERSION")
bundles=/var/lib/waveos/bundles
place=$bundles/$version
out=/var/tmp/waveos-$version-bundle.tar.zst

[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
builder=${SUDO_USER:-$(stat -c %U "$here")}
[ "$builder" != root ] || { echo "run with sudo from the desktop user's checkout: nothing is compiled as root" >&2; exit 1; }

# The build of the last release made here is kept as a start: the patched packages in it
# are not built again while nothing they are made from has changed (scripts/deb-build.sh).
previous=$(ls -1d "$bundles"/*/build 2> /dev/null | grep -v "^$place/" | sort -V | tail -n 1 || true)

rm -rf "$place"
install -d -o "$builder" "$place" "$place/build"
# The source as released: the checkout, without what is only the developer's.
tar -C "$here" --exclude=./.git -cf - . | runuser -u "$builder" -- tar -C "$place" --one-top-level=source -xf -
for kept in "${previous:-/nonexistent}"/* "$(getent passwd "$builder" | cut -d: -f6)/waveos-build"/*; do
    [ -f "$kept/built-from" ] && [ ! -e "$place/build/$(basename "$kept")" ] && cp -a "$kept" "$place/build/"
done
chown -R "$builder" "$place/build"

WAVEOS_BUILD_DIR="$place/build" sh "$place/source/install.sh"

# What was compiled into the programs is not needed to install them.
find "$place/build" -name '*.o' -delete

# The Ubuntu packages that what was built links against, and those it replaces with
# patched ones, at the versions they had here. A machine with other versions of these
# compiles the release itself instead. Not what only building uses: a computer need not have a
# library's developer package, and one that has it gets it with the library (waveos-update).
to_run() { grep -vE '^$|-(dev|doc|dbgsym)$' | sort -u; }
{
    find "$place/build" -type f \( -name '*.so*' -o -perm -u+x \) -exec sh -c '
        for file; do
            [ "$(head -c 4 "$file" | od -An -c | tr -d " ")" = "177ELF" ] || continue
            ldd "$file" 2> /dev/null | sed -n "s/.*=> \(\/[^ ]*\).*/\1/p"
        done' sh {} + |
        sort -u | xargs -r realpath | xargs -r dpkg -S 2> /dev/null | cut -d: -f1 | tr ', ' '\n\n'
    for deb in "$place"/build/*/*.deb; do
        dpkg-deb -f "$deb" Package
    done
} | to_run | while read -r package; do
    # Ours, from the patched packages, are named for what Ubuntu's version was.
    version_here=$(dpkg-query -W -f='${Version}' "$package" 2> /dev/null) || continue
    echo "$package ${version_here%+waveos*}"
done > "$place/build/compat"

# Built by the desktop's user, and root's from here on: its install.sh is run as root, and in the
# disc image the builder's number would be the first account's (updater/waveos-own-releases).
chown -Rh root:root "$place"
chmod -R go-w "$place"

tar -C "$bundles" -cf - "$version" | zstd -q -T0 -15 -f -o "$out"
# Installed here as a machine keeps it once installed (updater/waveos-update).
touch "$place/complete"
ln -sfn "$place" "$bundles/current"
# And only this one and the one before it are kept.
for kept in "$bundles"/*/; do
    kept=${kept%/}
    [ ! -L "$kept" ] || continue
    [ "$kept" = "$place" ] || [ "$kept/build" = "$previous" ] || rm -rf "$kept"
done
echo "bundle: $out ($(du -h "$out" | cut -f1)), built against $(wc -l < "$place/build/compat") packages"
