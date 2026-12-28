#!/bin/sh
# Build the final container from a prepared disc tree. A fixed epoch must
# control the GRUB marker and FAT volume ID as well as ISO directory dates.
set -eu
image=${1:?output ISO}
disc=${2:?disc tree}
label=${3:?volume label}
set -- -o "$image" "$disc" -iso-level 3 -volid "$label"
[ -n "${SOURCE_DATE_EPOCH:-}" ] || exec grub-mkrescue "$@"
case $SOURCE_DATE_EPOCH in *[!0-9]*) echo "invalid SOURCE_DATE_EPOCH" >&2; exit 2;; esac
[ "$SOURCE_DATE_EPOCH" -le 4294967295 ] || exit 2
lib=${WAVEOS_FAKETIME_LIB:-/usr/lib/x86_64-linux-gnu/faketime/libfaketime.so.1}
test -r "$lib" || { echo "missing libfaketime for timestamped ISO assembly" >&2; exit 1; }
helpers=$(mktemp -d)
trap 'rm -rf "$helpers"' EXIT
cat > "$helpers/mformat" <<'SH'
#!/bin/sh
exec /usr/bin/mformat -N "$(printf %08x "$SOURCE_DATE_EPOCH")" "$@"
SH
chmod +x "$helpers/mformat"
export TZ=UTC
stamp=$(date -ud "@$SOURCE_DATE_EPOCH" +%Y%m%d%H%M%S00)
frozen=$(date -ud "@$SOURCE_DATE_EPOCH" '+%Y-%m-%d %H:%M:%S')
PATH="$helpers:$PATH" FAKETIME="$frozen" FAKETIME_DONT_FAKE_MONOTONIC=1 LD_PRELOAD="$lib" \
    grub-mkrescue "$@" --modification-date="$stamp" --set_all_file_dates "$stamp"
