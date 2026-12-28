#!/bin/sh
# A small, reproducible fixture for the same GRUB and EFI path used by build.sh.
set -eu
here=$(cd "$(dirname "$0")/../../distribution/iso" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/disc/boot/grub"
echo 'echo WaveOS' > "$tmp/disc/boot/grub/grub.cfg"
export SOURCE_DATE_EPOCH=1798156800
for name in first second; do
    sh "$here/assemble.sh" "$tmp/$name.iso" "$tmp/disc" WAVEOS
    sleep 2
done
cmp "$tmp/first.iso" "$tmp/second.iso"
sha256sum "$tmp"/*.iso
