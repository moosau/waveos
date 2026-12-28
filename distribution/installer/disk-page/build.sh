#!/bin/sh
# Builds the installer's step that chooses the disk with WaveOS's look (WaveOSDiskPage.h, put
# in by disk-page.patch): Calamares' partition module, from the source of the very version
# installed, since a module only loads in the version it was built with. Only that module is
# built; what it does to a disk is Calamares' own code.
#   build.sh <directory to leave the module in>
# Run as root where the build dependencies can be thrown away after: iso/build.sh does, in a
# layer over the copy of the system that goes on the disc.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?the directory to leave the module in}
work=$(mktemp -d /var/tmp/disk-page.XXXXXX)
trap 'rm -rf "$work"' EXIT
export DEBIAN_FRONTEND=noninteractive

version=$(dpkg-query -W -f='${source:Version}' calamares)
for sources in /etc/apt/sources.list.d/*.sources; do
    [ -f "$sources" ] && sed -i 's/^Types: deb$/Types: deb deb-src/' "$sources"
done
apt-get update -qq
apt-get build-dep -y -qq calamares > /dev/null
cd "$work"
apt-get source -qq "calamares=$version" > /dev/null
cd calamares-*/
cp "$here/WaveOSDiskPage.h" src/modules/partition/gui/
patch -p1 < "$here/disk-page.patch"
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DWITH_QT6=ON > /dev/null
cmake --build build --parallel "$(nproc)" --target calamares_viewmodule_partition
install -Dm644 "$(find build -name libcalamares_viewmodule_partition.so | head -n 1)" "$out/libcalamares_viewmodule_partition.so"
