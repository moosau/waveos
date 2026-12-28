#!/bin/sh
# Only the disposable mount is size-limited. Leave the guest filesystem alone.
set -eu
if [ "${1:-}" != --inside ]; then
    exec unshare --mount --propagation private sh "$0" --inside
fi
dir=$(mktemp -d)
trap 'umount "$dir" 2>/dev/null || true; rmdir "$dir"' EXIT
mount -t tmpfs -o size=1m,nodev,nosuid,noexec tmpfs "$dir"
cd "$(dirname "$0")"
python3 -B - "$dir" <<'PY'
import errno
import sys
import tempfile
from pathlib import Path
import refresh

root = Path(sys.argv[1])
(root / "usr").mkdir()
with tempfile.TemporaryDirectory() as scratch:
    stage = Path(scratch) / "stage"
    (stage / "usr").mkdir(parents=True)
    for name, size in (("a", 10000), ("b", 1200000)):
        (root / "usr" / name).write_bytes(b"old")
        (stage / "usr" / name).write_bytes(b"x" * size)
    backup = Path(scratch) / "backup"
    try:
        refresh.refresh(stage, root, backup, refresh.paths(stage, root))
    except OSError as exc:
        if exc.errno != errno.ENOSPC:
            raise
    else:
        raise AssertionError("Expected real ENOSPC")
    assert sorted(f.name for f in (root / "usr").iterdir()) == ["a", "b"]
    assert all(f.read_bytes() == b"old" for f in (root / "usr").iterdir())
    assert not refresh.recovery_paths(backup, root)
    print("ENOSPC during second publish, both original files verified")
PY
