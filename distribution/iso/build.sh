#!/bin/sh
# Makes an installable WaveOS disc image out of the machine this runs on: a copy of the
# installed system, with what belongs to this one machine taken out, set up to start
# from the disc and to install itself. Run as root on a machine WaveOS is installed on:
#
#   sudo sh iso/build.sh [/path/to/work/dir]
#
# The work directory is this build's own: new, empty, or left by an earlier build, which goes.
#
# Everything is done in a copy under the work directory. The running system is only
# read; nothing of it is changed, and no package is installed on it. Needs rsync and
# squashfs-tools here, about three times the system's size in free space, and the
# network, for the packages the copy is given.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=${1:-/var/tmp/waveos-iso}

# What the image is called, on the disc and in its boot menu.
NAME=WaveOS
VERSION=$(cat "$here/../../VERSION")
LABEL="WAVEOS_$(printf '%s' "$VERSION" | tr . _)"
# The account the disc logs in as while nothing is installed, and the machine's name then.
LIVE_USER=waveos
LIVE_HOST=waveos

# What the copy is given: starting from a disc, and the installer with a configuration
# for a system that starts that way; and what assembles a disc that starts on old and new
# firmware alike. The disc tools stay in the image; they are small.
LIVE_PACKAGES="casper calamares calamares-settings-kubuntu"
DISC_TOOLS="grub-pc-bin grub-efi-amd64-bin grub-common xorriso mtools"
# What an installed system needs to start on a computer with Secure Boot on, whatever the
# machine the copy is of starts with. Without the first, such a computer refused WaveOS.
SECURE_BOOT="shim-signed grub-efi-amd64-signed"

# What is not copied: what the kernel and the session make up as they run, the accounts'
# own files, downloads that can be fetched again, this machine's logs, its token for
# fetching updates, the networks it has joined, the memory of programs that crashed on it,
# the list of every file's name on it, what its battery did, its printers and print jobs, what
# it was first set up with, what it is signed in to, what it serves, the keys that are its alone, and the work directory itself. /snap is
# copied: what is mounted there is another file system and is left out anyway, and the
# links beside it are what start a snap; without them Firefox was installed and would
# not open.
NOT_COPIED="/proc/* /sys/* /dev/* /run/* /tmp/* /mnt/* /media/* /lost+found /swap.img
            /swapfile /home/*/ /root/* /var/tmp/* /var/cache/apt/archives/*.deb /var/log/*
            /var/crash/* /var/lib/waveos-login/wallpapers/* /var/lib/sddm/.cache
            /etc/waveos/update-token /var/lib/waveos/update* /var/lib/waveos/bundles/*
            /etc/NetworkManager/system-connections/* /var/lib/NetworkManager/*
            /var/lib/systemd/coredump/* /var/lib/systemd/random-seed
            /var/lib/systemd/credential.secret /var/lib/plocate/plocate.db /var/lib/upower/*
            /var/lib/bluetooth/* /var/lib/fprint/* /var/lib/misc/dnsmasq.leases
            /etc/cups/subscriptions.conf* /var/cache/cups/job.cache* /var/spool/cups/*
            /var/lib/cloud/* /etc/cloud/cloud.cfg.d/99-installer.cfg
            /var/lib/fwupd/pki/* /var/lib/snapd/device/private-keys-v1/*
            /var/lib/snapd/snapshots/* /var/cache/waveos/* /var/backups/* /srv/*
            /etc/wireguard/* /etc/cups/printers.conf* /etc/cups/classes.conf* /etc/cups/ppd/* /etc/cups/ssl/*
            /etc/apt/auth.conf /etc/apt/auth.conf.d/* /etc/ubuntu-advantage/machine-token*
            /var/lib/ubuntu-advantage/private/* /var/lib/ubuntu-advantage/machine-token*
            /var/lib/ubuntu-advantage/status.json /etc/sddm.conf.d/95-waveos-autologin.conf
            $work"

# How hard the system is packed; the machine is in use while this runs.
PACKERS=2
PACK_LEVEL=${WAVEOS_PACK_LEVEL:-15}
case "$PACK_LEVEL" in [1-9]|1[0-9]|2[0-2]) ;; *) echo "invalid zstd level" >&2; exit 2;; esac

root="$work/root"
disc="$work/disc"
image="$work/$NAME-$VERSION.iso"

[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
case "$work" in /*) ;; *) echo "name the work folder from / on, not $work" >&2; exit 1 ;; esac

in_copy() {
    chroot "$root" /usr/bin/env DEBIAN_FRONTEND=noninteractive HOME=/root LC_ALL=C TZ=UTC "$@"
}

# A clean, pre-provisioned WaveOS filesystem can be used instead of the host.
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
    case $SOURCE_DATE_EPOCH in *[!0-9]*) echo "invalid SOURCE_DATE_EPOCH" >&2; exit 2;; esac
    [ "$SOURCE_DATE_EPOCH" -le 4294967295 ] || exit 2
    clocklib=${WAVEOS_FAKETIME_LIB:-/usr/lib/x86_64-linux-gnu/faketime/libfaketime.so.1}
    test -r "$clocklib" || { echo "install libfaketime on the builder" >&2; exit 1; }
fi

# Validate the source before cleaning a previous work directory.
base=$(realpath -e "${WAVEOS_IMAGE_ROOT:-/}")
if [ "$base" != / ]; then
    [ -d "$base" ] && [ -f "$base/usr/share/waveos/VERSION" ] &&
        [ "$(cat "$base/usr/share/waveos/VERSION")" = "$VERSION" ] ||
        { echo "image source must contain WaveOS $VERSION" >&2; exit 1; }
    destination=$(realpath -m "$work")
    case "$destination/" in "$base/"*) echo "work directory inside image source" >&2; exit 1 ;; esac
    case "$base/" in "$destination/"*) echo "image source inside work directory" >&2; exit 1 ;; esac
fi

# Refuse to clean or publish anything when the requested lock cannot be used.
if [ -n "${WAVEOS_IMAGE_LOCK:-}" ]; then
    lock=$(realpath -e "$WAVEOS_IMAGE_LOCK")
    case "$lock" in "$(realpath -m "$work")"/*) echo "keep the lock outside the work directory" >&2; exit 1;; esac
    current=$(mktemp)
    trap 'rm -f "$current"' EXIT
    sh "$here/inputs.sh" "$base" > "$current"
    diff -u "$lock" "$current"
    rm -f "$current"
    trap - EXIT
fi

# Whether nothing is mounted in a folder, or on it. Not so either when it cannot be told.
MOUNTS=/proc/self/mountinfo
free_of_mounts() {
    place=$(readlink -f "$1") || return 1
    awk -v place="$place" '$5 == place || index($5, place "/") == 1 {found = 1} END {exit found}' "$MOUNTS"
}
# Takes away a folder of this build's. This machine's own /dev is mounted in some of them for a
# while, and what is removed there is removed from this machine.
clear_away() {
    [ -e "$1" ] || return 0
    free_of_mounts "$1" || { echo "something is still mounted in $1, so it is left as it is" >&2; return 1; }
    rm -rf --one-file-system -- "$1"
}

# Its own folder, empty: anything of an earlier build in it would go on the disc unseen. One
# that has other things in it is not this build's to empty.
if [ -e "$work" ] && [ -n "$(ls -A "$work")" ]; then
    [ -f "$work/.waveos-iso" ] || { echo "$work has something in it that is not of a build; empty it, or name another folder" >&2; exit 1; }
    clear_away "$work" || exit 1
fi
mkdir -p "$work"
: > "$work/.waveos-iso"

# The copy needs the kernel's own file systems while programs run inside it, and the
# disc directory while the image is assembled from inside it.
attach() {
    for part in proc sys dev dev/pts; do
        mount --bind "/$part" "$root/$part"
    done
    mkdir -p "$root/disc"
    mount --bind "$disc" "$root/disc"
    # Name lookups, for fetching packages.
    cp -L /etc/resolv.conf "$root/run/resolv.conf.host"
    if [ -e "$root/etc/resolv.conf" ] || [ -L "$root/etc/resolv.conf" ]; then
        mv "$root/etc/resolv.conf" "$root/etc/resolv.conf.kept"
    fi
    cp "$root/run/resolv.conf.host" "$root/etc/resolv.conf"
}
detach() {
    if [ -e "$root/etc/resolv.conf.kept" ] || [ -L "$root/etc/resolv.conf.kept" ]; then
        rm -f "$root/etc/resolv.conf"
        mv "$root/etc/resolv.conf.kept" "$root/etc/resolv.conf"
    fi
    for part in disc dev/pts dev sys proc; do
        mountpoint -q "$root/$part" && umount -l "$root/$part"
    done
    rmdir "$root/disc" 2> /dev/null || true
}
unlayer() { :; }
trap 'unlayer || true; detach' EXIT
# Stopped from outside, it still leaves through the line above.
trap 'exit 1' INT TERM

echo "== copying the system"
mkdir -p "$root" "$disc/casper" "$disc/boot/grub" "$disc/.disk"
# The patterns are for rsync to match, not for the shell: opened up by the shell they missed
# every name that starts with a dot, the keys root lets in among them, and any file made
# after this point.
set -f
excludes=""
for path in $NOT_COPIED; do
    excludes="$excludes --exclude=$path"
done
# shellcheck disable=SC2086
rsync -aAXH --delete --one-file-system $excludes "${base%/}/" "$root/"
set +f
if [ -n "${WAVEOS_IMAGE_LOCK:-}" ]; then
    sh "$here/inputs.sh" "$root" > "$image.inputs"
    diff -u "$lock" "$image.inputs"
fi
# Root's folder as a new system has it.
for file in bashrc profile; do
    cp "$root/usr/share/base-files/dot.$file" "$root/root/.$file"
done

attach

echo "== taking this machine out of the copy"
# Every account that can log in is this machine's; the installer makes the new one.
accounts=$(awk -F: '$3 >= 1000 && $3 < 60000 {print $1}' "$root/etc/passwd")
for account in $accounts; do
    in_copy userdel -f "$account" || true
    rm -rf "$root/var/lib/AccountsService/users/$account" "$root/var/lib/AccountsService/icons/$account" \
        "$root/var/lib/systemd/linger/$account" "$root/var/lib/sudo/lectured/$account" \
        "$root/var/spool/cron/crontabs/$account" "$root/var/mail/$account" \
        "$root/usr/share/sddm/faces/$account.face.icon"
    # What lets it be root without its password. A file a package brought is not touched.
    for rule in "$root"/etc/sudoers.d/*; do
        [ -f "$rule" ] || continue
        in_copy dpkg -S "${rule#"$root"}" > /dev/null 2>&1 && continue
        [ "$(basename "$rule")" != "$account" ] && ! grep -qwF -e "$account" "$rule" || rm -f "$rule"
    done
done
# Drop only the exact duplicate sudo group grant generated by Calamares.
# Any customized or unknown policy still goes through the privacy check.
rule="$root/etc/sudoers.d/10-installer"
if [ -f "$rule" ] && [ ! -L "$rule" ] && printf '%s\n' '%sudo ALL=(ALL) ALL' | cmp -s - "$rule" &&
    ! in_copy dpkg -S /etc/sudoers.d/10-installer >/dev/null 2>&1; then
    rm -f "$rule"
fi
# The releases that are kept, whose install.sh is run as root when one is gone back to, are
# root's: they had the builder's number, which is the first account's on a new computer.
if [ -d "$root/var/lib/waveos/bundles" ]; then
    chown -Rh root:root "$root/var/lib/waveos/bundles"
    chmod -R go-w "$root/var/lib/waveos/bundles"
fi
# Root has no password, as on any Ubuntu: this machine's own was that of its first account.
in_copy usermod -p '*' root
# The login screen's memory of who came in last. Which kind of session it was stays.
[ ! -f "$root/var/lib/sddm/state.conf" ] || sed -i '/^User=/d' "$root/var/lib/sddm/state.conf"
# What it shows, the message written for it among that, as WaveOS brings it.
[ ! -e "$root/etc/sddm/login.conf" ] || cp "$here/../../system/login/sddm/login.conf" "$root/etc/sddm/login.conf"
# What set the first system up is not to run again now that its settings are gone.
[ ! -d "$root/etc/cloud" ] || touch "$root/etc/cloud/cloud-init.disabled"
# What names this one machine; each is made anew where the system is installed.
: > "$root/etc/machine-id"
rm -f "$root/var/lib/dbus/machine-id" "$root"/etc/ssh/ssh_host_*
printf '%s\n' "$LIVE_HOST" > "$root/etc/hostname"
sed -i "s/^127\.0\.1\.1[[:space:]].*/127.0.1.1 $LIVE_HOST/" "$root/etc/hosts"
# Who this machine is to the store snaps come from, and who is signed in to it. Without the
# first snapd asks for its own.
python3 - "$root/var/lib/snapd/state.json" << 'EOF'
import json, os, sys
path = sys.argv[1]
if os.path.exists(path):
    with open(path) as file:
        state = json.load(file)
    auth = state.get("data", {}).get("auth") or {}
    auth.pop("macaroon-key", None)
    auth.pop("users", None)
    device = auth.get("device") or {}
    for name in ("serial", "key-id", "session-macaroon"):
        device.pop(name, None)
    # Written into the same file, which keeps its owner and that only root reads it.
    with open(path, "w") as file:
        json.dump(state, file, separators=(",", ":"))
EOF
rm -rf "$root"/var/lib/snapd/assertions/asserts-v0/serial
# Its name to storage reached over the network: this line has one made at the first start.
[ ! -e "$root/etc/iscsi/initiatorname.iscsi" ] || echo "GenerateName=yes" > "$root/etc/iscsi/initiatorname.iscsi"
# The network set up for this machine's own sockets, where the installer of the system
# under WaveOS wrote it down; what says the network service looks after them all stays.
for plan in "$root"/etc/netplan/*.yaml; do
    [ -e "$plan" ] || continue
    # Anything else in one is a network of this machine's: a cable's, one with a password, or a
    # private one with its keys. iso/leftovers.sh looks for the same.
    grep -q 'renderer: *NetworkManager' "$plan" &&
        ! grep -qvE '^[[:space:]]*(#.*)?$|^network:[[:space:]]*$|^[[:space:]]+(version|renderer):[[:space:]]*[A-Za-z0-9]+[[:space:]]*$' "$plan" ||
        rm -f "$plan"
done
# A machine WaveOS is developed on is reached from another; one it is installed to is not,
# until its owner says so. The server stays, switched off, and makes its keys the first
# time it is started: the ones above were this machine's.
if [ -x "$root/usr/sbin/sshd" ]; then
    in_copy systemctl disable ssh.socket ssh.service > /dev/null 2>&1 || true
    install -d "$root/etc/systemd/system/ssh.service.d"
    cat > "$root/etc/systemd/system/ssh.service.d/keys.conf" << 'EOF'
# Written by WaveOS's iso/build.sh: the keys are made before they are checked.
[Service]
ExecStartPre=
ExecStartPre=/usr/bin/ssh-keygen -A
ExecStartPre=/usr/sbin/sshd -t
EOF
fi

# Everything installed is kept by an install from the disc. The installer clears away
# what nothing else needs once it has removed itself, and that took apps with it (the
# text editors among them) that had only come in beside something since removed. What is
# installed from here on, for the disc alone, is not marked, and does go.
in_copy sh -c 'apt-mark showauto | xargs -r apt-mark manual > /dev/null'

echo "== making the copy start from a disc and install itself"
# What was answered here to where the start-up program goes: this machine's own disks. Those are
# there for the copy as well while packages are installed in it, and would be written to. On
# another computer they are not, and an update of that program with nobody to ask would fail;
# with no answer it finds the disk it started from, or leaves it be.
forget_disks() {
    # 10 is debconf's word for a question it does not have.
    for question in grub-pc/install_devices grub-pc/install_devices_disks_changed grub-pc/install_devices_empty \
        grub-efi/install_devices grub-efi/install_devices_disks_changed grub-efi/install_devices_empty; do
        echo "RESET $question" | in_copy debconf-communicate || [ $? -eq 10 ]
    done
}
forget_disks
# In the copy it is right that there is none; said beforehand, or a package can stop over it.
printf '%s\n' "SET grub-efi/install_devices_empty true" "FSET grub-efi/install_devices_empty seen true" |
    in_copy debconf-communicate || [ $? -eq 10 ]
# A locked build uses exactly the indices in the verified copy. A missing
# archive fails installation instead of silently switching to newer packages.
if [ -z "${WAVEOS_IMAGE_LOCK:-}" ]; then
    in_copy apt-get update -qq
fi
# shellcheck disable=SC2086
in_copy apt-get install -y $LIVE_PACKAGES $DISC_TOOLS $SECURE_BOOT
# shellcheck disable=SC2086
in_copy apt-mark manual $SECURE_BOOT > /dev/null
# One of them makes a key as it is installed, for signing this computer's own drivers. On the
# disc it would be the same, and known, on every computer; each makes its own when it needs one.
[ ! -d "$root/var/lib/shim-signed/mok" ] || find "$root/var/lib/shim-signed/mok" -type f -delete
# Calamares pulls btrfs-progs back in; WaveOS installs on ext4, and leaving it in the
# start-up image made UEFI installs hang behind the splash. Drop it again here.
if in_copy dpkg-query -W -f='${Status}' btrfs-progs 2>/dev/null | grep -q "ok installed"; then
    in_copy apt-get purge -y btrfs-progs
fi
cat > "$root/etc/casper.conf" << EOF
# Who is logged in while WaveOS runs from the disc. Written by iso/build.sh.
export USERNAME="$LIVE_USER"
export USERFULLNAME="$NAME"
export HOST="$LIVE_HOST"
export BUILD_SYSTEM="Ubuntu"
export FLAVOUR="$NAME"
EOF
# The installer wears WaveOS's name and look; what makes it so is run inside the copy.
mkdir -p "$root/tmp/waveos/framework" "$root/tmp/waveos/distribution"
cp -r "$here/../installer" "$root/tmp/waveos/distribution/"
cp "$here/../../VERSION" "$root/tmp/waveos/"
# WaveOS's mark, which the installer's pictures are drawn with.
cp -r "$here/../../framework/brand" "$root/tmp/waveos/framework/"
in_copy sh /tmp/waveos/distribution/installer/install.sh
rm -rf "$root/tmp/waveos"

echo "== the installer's step that chooses the disk"
# Built in a layer laid over the copy, which is thrown away with all that building needs, so
# that the disc carries the module and nothing of what made it. If it cannot be built, the
# disc has Calamares' own page: plain, but it installs.
layer="$work/layer"
unlayer() {
    for part in dev/pts dev sys proc; do
        mountpoint -q "$layer/root/$part" && umount -l "$layer/root/$part"
    done
    mountpoint -q "$layer/root" && umount -l "$layer/root"
    clear_away "$layer"
}
clear_away "$layer"
mkdir -p "$layer/upper" "$layer/work" "$layer/root"
mount -t overlay overlay -o "lowerdir=$root,upperdir=$layer/upper,workdir=$layer/work" "$layer/root"
for part in proc sys dev dev/pts; do
    mount --bind "/$part" "$layer/root/$part"
done
cp -L /etc/resolv.conf "$layer/root/etc/resolv.conf"
mkdir -p "$layer/root/tmp/disk-page"
cp "$here"/../installer/disk-page/* "$layer/root/tmp/disk-page/"
if chroot "$layer/root" /usr/bin/env HOME=/root LC_ALL=C sh /tmp/disk-page/build.sh /tmp/disk-page/out; then
    module=$(find "$root/usr/lib" -name libcalamares_viewmodule_partition.so | head -n 1)
    install -m644 "$layer/root/tmp/disk-page/out/libcalamares_viewmodule_partition.so" "$module"
else
    echo "the disk page could not be built; the disc has the installer's own" >&2
fi
unlayer
# Asked again by none of it, and so that nothing answered meanwhile goes along.
forget_disks
kernel=$(basename "$(ls "$root"/boot/vmlinuz-* | sort -V | tail -n 1)" | sed 's/^vmlinuz-//')
in_copy update-initramfs -u -k "$kernel"
in_copy apt-get clean
rm -rf "$root"/var/lib/apt/lists/*

echo "== looking for what must not be on the disc"
# The accounts' files as they were before the last change, which have the password of the
# account taken out above. Last, for every package that makes an account writes them anew.
rm -f "$root"/etc/passwd- "$root"/etc/shadow- "$root"/etc/group- "$root"/etc/gshadow- \
    "$root"/etc/subuid- "$root"/etc/subgid-
# The key servers show one another where nothing better is set up, for the same reason: on the disc
# it would be the same, and known, everywhere. Ubuntu's own service makes one at the first start.
if [ -e "$root/etc/ssl/private/ssl-cert-snakeoil.key" ]; then
    [ -e "$root/usr/lib/systemd/system/ssl-cert.service" ] && [ -L "$root/etc/systemd/system/multi-user.target.wants/ssl-cert.service" ] ||
        { echo "nothing would make a new ssl-cert-snakeoil.key at the first start" >&2; exit 1; }
    rm -f "$root/etc/ssl/private/ssl-cert-snakeoil.key" "$root/etc/ssl/certs/ssl-cert-snakeoil.pem"
    for link in "$root"/etc/ssl/certs/*.[0-9]; do
        [ "$(readlink "$link")" != ssl-cert-snakeoil.pem ] || rm -f "$link"
    done
fi
# Looks, and goes on only when it looked everywhere and found nothing.
left=$(sh "$here/leftovers.sh" "$root" "$here/../.." $accounts) || left="$left
(it could not be looked through)"
if [ "$left" != "looked everywhere" ]; then
    echo "not packed: the copy still has these of this machine, or could not be looked through" >&2
    printf '%s\n' "$left" | grep -vx "looked everywhere" >&2 || true
    exit 1
fi
echo "== packing the system"
install -m644 "$root/boot/vmlinuz-$kernel" "$disc/casper/vmlinuz"
install -m644 "$root/boot/initrd.img-$kernel" "$disc/casper/initrd"
in_copy dpkg-query -W -f='${binary:Package}\t${Version}\n' > "$disc/casper/filesystem.manifest"
# A release builder can require a reviewed package inventory. Keep the
# manifest outside the image for comparing builds on different hosts.
LC_ALL=C sort "$disc/casper/filesystem.manifest" > "$image.packages"
if [ -n "${WAVEOS_IMAGE_PACKAGES:-}" ]; then
    diff -u "$WAVEOS_IMAGE_PACKAGES" "$image.packages"
fi
detach
free_of_mounts "$root" || { echo "something is still mounted in $root, and would be packed" >&2; exit 1; }
set --
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
    set -- -mkfs-time "$SOURCE_DATE_EPOCH" -inode-time "$SOURCE_DATE_EPOCH"
fi
env -u SOURCE_DATE_EPOCH mksquashfs "$root" "$disc/casper/filesystem.squashfs" -comp zstd -Xcompression-level "$PACK_LEVEL" \
    -processors "$PACKERS" "$@" -noappend -no-progress -wildcards -e 'boot/initrd.img-*'
du -sx --block-size=1 "$root" | cut -f1 > "$disc/casper/filesystem.size"

echo "== assembling the image"
printf '%s %s\n' "$NAME" "$VERSION" > "$disc/.disk/info"
cat > "$disc/boot/grub/grub.cfg" << EOF
# It starts at once, with nothing on the screen but the start-up picture.
# Escape or Shift, held as it starts, brings the list, for safe graphics.
set default=0
set timeout_style=hidden
set timeout=1
set gfxpayload=keep
insmod all_video

menuentry "$NAME" {
    linux /casper/vmlinuz boot=casper quiet splash loglevel=3 systemd.show_status=false rd.systemd.show_status=false vt.global_cursor_default=0 ---
    initrd /casper/initrd
}
menuentry "$NAME (safe graphics)" {
    linux /casper/vmlinuz boot=casper nomodeset ---
    initrd /casper/initrd
}
EOF
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
    find "$disc" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
fi
attach
# Assembled inside the copy, where the tools are, and then taken out of it.
# The packed system is one file larger than a disc of the plain kind can hold; the
# level says files of any size are to be expected.
# Keep build-only tools out of the packed OS.
install -m644 "$here/assemble.sh" "$root/tmp/waveos-assemble.sh"
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
    install -m644 "$clocklib" "$root/tmp/waveos-faketime.so"
fi
in_copy env WAVEOS_FAKETIME_LIB=/tmp/waveos-faketime.so sh /tmp/waveos-assemble.sh "/tmp/$(basename "$image")" /disc "$LABEL"
rm -f "$root/tmp/waveos-assemble.sh" "$root/tmp/waveos-faketime.so"
detach
mv "$root/tmp/$(basename "$image")" "$image"

# Named without its directory, so the check works wherever the two files are taken.
( cd "$work" && sha256sum "$(basename "$image")" > "$image.sha256" )
echo "== done: $image"
ls -lh "$image"
