#!/bin/sh
# Corrects one answer that a computer installed from a disc image of WaveOS up to 0.9.87 has from
# the machine the image was made on: the disk that Ubuntu's start-up program for old BIOS (grub-pc)
# is written to when it is updated. It names that machine's disk, and over a disk that is not
# there an update of grub-pc with nobody to ask stops half way, on UEFI as well, which then stops
# every later one. Run as root.
#
# Only the answer is changed: nothing is written to a disk, and the start-up program is not
# installed. Any other answer is its owner's, or right, and is left. Nothing here is a reason for
# an update to fail, so it always ends well.
set -u
export DEBIAN_FRONTEND=noninteractive

# The build machine's disk, by the name it has nowhere else.
THEIRS="/dev/disk/by-id/ata-VBOX_HARDDISK_VB7f790c00-864a0c71"

ask() { timeout 60 debconf-communicate 2> /dev/null; }
answer() { echo "GET grub-pc/install_devices" | ask; }

command -v debconf-communicate > /dev/null || exit 0
[ "$(answer)" = "0 $THEIRS" ] || exit 0
# There, it is that machine, and right.
[ ! -e "$THEIRS" ] || exit 0

leave() {
    echo "The disk the start-up program is written to is recorded wrongly, and left as it is: $1."
    echo "To put it right: sudo dpkg-reconfigure grub-pc"
    exit 0
}

if [ -d /sys/firmware/efi ]; then
    # No disk, and that this is meant, which is how grub-pc's own questions say it. In this order:
    # the first alone changes nothing.
    said=$(printf '%s\n' "SET grub-pc/install_devices_empty true" "FSET grub-pc/install_devices_empty seen true" | ask) &&
        ! printf '%s\n' "$said" | grep -qv '^0 ' || leave "the answer was not taken"
    said=$(printf '%s\n' "SET grub-pc/install_devices" "FSET grub-pc/install_devices seen true" | ask)
    said=$(answer)
    [ "${said% }" = "0" ] || leave "the answer was not taken"
    echo "The start-up program for old BIOS is written to no disk any more: this computer starts by UEFI."
    exit 0
fi

# The one disk that begins with the start-up program, of all there are. Only read.
found=
disks=$(lsblk -bdnro NAME,TYPE,SIZE) || leave "the disks could not be listed"
for disk in $(printf '%s\n' "$disks" | awk '$2 == "disk" && $3 > 0 {print $1}'); do
    start=$(head -c 440 "/dev/$disk" 2> /dev/null | tr -cd 'A-Z') && [ -r "/dev/$disk" ] || leave "$disk could not be read"
    case "$start" in *GRUB*) found="$found $disk" ;; esac
done
found=${found# }
case "$found" in "" | *" "*) leave "not one disk alone has the start-up program" ;; esac
# And the system's own part of the start-up program is on that disk, and on no other.
part=$(findmnt -nro SOURCE --target /boot) && [ -n "$part" ] || leave "what /boot is on could not be found"
under=$(lsblk -snro NAME,TYPE "$part") || leave "what /boot is on could not be found"
under=$(printf '%s\n' "$under" | awk '$2 == "disk" {print $1}' | sort -u)
[ "$under" = "$found" ] || leave "/boot is not on the disk that has the start-up program"
# By a name that stays the same from one start to the next, the first there is, as grub-pc does.
name=
for link in /dev/disk/by-id/*; do
    [ -z "$name" ] && [ "$(readlink -f "$link")" = "/dev/$found" ] && name=$link
done
[ -n "$name" ] || leave "$found has no lasting name"

said=$(printf '%s\n' "SET grub-pc/install_devices $name" "FSET grub-pc/install_devices seen true" | ask)
[ "$(answer)" = "0 $name" ] || leave "the answer was not taken"
echo "The disk the start-up program is written to is recorded rightly now: $name"
exit 0
