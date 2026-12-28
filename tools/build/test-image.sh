#!/bin/bash
# Verify a locally built image and exercise detached checksum signing without a release key.
set -euo pipefail
image=$(realpath -e "${1:?path to ISO}")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$(dirname "$image")"
name=$(basename "$image")
sha256sum -c "$name.sha256"
xorriso -indev "$name" -report_el_torito plain >"$tmp/boot" 2>&1
grep -E 'El Torito boot img.*BIOS' "$tmp/boot"
grep -E 'El Torito boot img.*UEFI' "$tmp/boot"
xorriso -osirrox on -indev "$name" -extract /boot/grub/grub.cfg "$tmp/grub" \
    -extract /casper/filesystem.manifest "$tmp/packages" \
    -extract /casper/vmlinuz "$tmp/kernel" \
    -extract /casper/initrd "$tmp/initrd" >"$tmp/extract" 2>&1
grep -q 'boot=casper' "$tmp/grub"
test -s "$tmp/kernel" && test -s "$tmp/initrd"
LC_ALL=C sort "$tmp/packages" | cmp "$name.packages" -
grep -E '^calamares[[:space:]]|^casper[[:space:]]' "$tmp/packages"
export GNUPGHOME="$tmp/gnupg"
mkdir -m700 "$GNUPGHOME"
gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key 'WaveOS test only' ed25519 sign 1d
gpg --batch --detach-sign --output "$tmp/check.sig" "$name.sha256"
gpg --export > "$tmp/public.gpg"
gpgv --keyring "$tmp/public.gpg" "$tmp/check.sig" "$name.sha256"
printf 'changed\n' > "$tmp/bad"
if gpgv --keyring "$tmp/public.gpg" "$tmp/check.sig" "$tmp/bad" >/dev/null 2>&1; then
    echo "unexpected successful verification of modified checksum" >&2
    exit 1
fi
echo "Boot entries, manifest, test signature and rejection of a modified checksum verified"
