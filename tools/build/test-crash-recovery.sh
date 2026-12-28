#!/bin/sh
# Capture only a disposable loop filesystem after the first committed publish.
# The second mount sees the on-disk state without a clean shutdown.
set -eu
if [ "${1:-}" != --inside ]; then
    exec unshare --mount --propagation private sh "$0" --inside
fi
cd "$(dirname "$0")"
tmp=$(mktemp -d)
cleanup() {
    if mountpoint -q "$tmp/mount"; then umount "$tmp/mount" || return 1; fi
    rm -rf "$tmp"
}
trap cleanup EXIT
mkdir "$tmp/mount"
truncate -s 64M "$tmp/disk"
mkfs.ext4 -q -E lazy_itable_init=0,lazy_journal_init=0 "$tmp/disk"
mount -o loop,nodev,nosuid,noexec "$tmp/disk" "$tmp/mount"
python3 -B - "$tmp" <<'PY'
import os, sys, shutil
from pathlib import Path
import refresh

tmp = Path(sys.argv[1])
root = tmp / "mount"
stage = tmp / "stage"
for base, value in ((root, b"old"), (stage, b"new")):
    (base / "usr").mkdir(parents=True)
    for name in ("one", "two"):
        (base / "usr" / name).write_bytes(value)
        with (base / "usr" / name).open("rb") as stream:
            os.fsync(stream.fileno())
    refresh.sync_directory(base / "usr")
    refresh.sync_directory(base)
pid = os.fork()
if not pid:
    original = refresh.sync_directory
    def interrupt(directory):
        original(directory)
        if directory == root / "usr":
            os._exit(77)
    refresh.sync_directory = interrupt
    refresh.refresh(stage, root, root / "backup", refresh.paths(stage, root))
    os._exit(1)
assert os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]) == 77
shutil.copyfile(tmp / "disk", tmp / "checkpoint")
PY
umount "$tmp/mount"
LC_ALL=C dumpe2fs -h "$tmp/checkpoint" 2>/dev/null | grep 'Filesystem features:.*needs_recovery'
mount -o loop,nodev,nosuid,noexec "$tmp/checkpoint" "$tmp/mount"
python3 -B - "$tmp/mount" <<'PY'
import sys
from pathlib import Path
import refresh

root = Path(sys.argv[1])
backup = root / "backup"
changed = refresh.recovery_paths(backup, root)
assert changed == [Path("usr/one")], changed
refresh.refresh(backup, root, root / "rollback", changed)
assert not refresh.recovery_paths(backup, root)
assert all((root / "usr" / f).read_bytes() == b"old" for f in ("one", "two"))
print("Ext4 journal replay and rollback verified after interruption between files")
PY
