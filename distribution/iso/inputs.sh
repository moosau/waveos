#!/bin/sh
# Snapshot the trusted provisioned root, before the ISO builder edits its copy.
set -eu
export LC_ALL=C
case ${SOURCE_DATE_EPOCH:-} in ''|*[!0-9]*) echo "set SOURCE_DATE_EPOCH to a Unix timestamp" >&2; exit 2;; esac
[ "$SOURCE_DATE_EPOCH" -le 4294967295 ] || exit 2
echo "epoch $SOURCE_DATE_EPOCH"
for tool in rsync mksquashfs; do
    path=$(command -v "$tool")
    sha256sum "$path"
done
cd "${1:-/}"
# Pin the actual index files used by APT as well as authenticated release metadata.
# Only hashes and relative paths are recorded. Do not export source credentials.
set -- var/lib/apt/lists/*InRelease
test -f "$1" || { echo "missing signed APT indices" >&2; exit 1; }
set -- var/lib/apt/lists/*Packages*
test -f "$1" || { echo "missing APT package lists" >&2; exit 1; }
for file in etc/apt/sources.list etc/apt/sources.list.d/*.sources etc/apt/sources.list.d/*.list \
            etc/apt/preferences etc/apt/preferences.d/* etc/apt/apt.conf etc/apt/apt.conf.d/* \
            var/lib/apt/lists/*Release* var/lib/apt/lists/*Packages* var/lib/dpkg/status; do
    if [ -f "$file" ]; then sha256sum "$file"; fi
done
