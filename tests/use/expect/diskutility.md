# Disk Utility

## Checked by run.py

- `diskutility.open` Disk Utility opens, puts its menus in the menu bar, and closes.
- `diskutility.show` Show Only Volumes and Show All Devices can each be chosen, and the menu ticks the one in use.

## By hand

- The sizes are those of the disks.
  How: Compare with "lsblk -b" and "df -B1 /".
- First Aid, Erase and Partition work on a disk that may be lost.
  How: Never on the VM's own disk: add a second, empty virtual disk first.
- The system's own volume cannot be erased or unmounted.
  How: Choose it: Erase and Unmount must be grey.
