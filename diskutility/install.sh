#!/bin/sh
# Installs the Disk Utility built by build.sh, and takes KDE's Partition Manager and GNOME's
# Disks out of the launcher: WaveOS has one Disk Utility. Run as root.
#   install.sh /path/to/build/dir
# It needs UDisks2 (udisks2), and the tools of the formats Erase offers: e2fsprogs (ext4),
# exfatprogs, dosfstools (FAT32) and ntfs-3g (NTFS); a format whose tools are missing is not
# offered.
set -eu
build=${1:?the directory build.sh built into}

overrides=/usr/local/share/applications
REPLACED="org.kde.partitionmanager org.gnome.DiskUtility"

cmake --install "$build"

install -d "$overrides"
for entry in $REPLACED; do
    cat > "$overrides/$entry.desktop" <<HIDDEN
[Desktop Entry]
Type=Application
Name=Disk Utility
Exec=waveos-diskutility
Icon=org.gnome.DiskUtility
NoDisplay=true
HIDDEN
done
update-desktop-database --quiet "$overrides" 2> /dev/null || true
