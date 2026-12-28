"""Refresh direct-installed files on a provisioned test desktop. No package changes."""
import argparse
from contextlib import suppress
from pathlib import Path
import filecmp
import hashlib
import json
import os
import shutil
import subprocess
import tempfile


MANIFEST = ".waveos-restore.json"


def identity(path):
    with path.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    return {"sha256": digest, "mode": path.stat().st_mode & 0o7777}


def paths(stage, root, *, restoring=False):
    paths = []
    for file in sorted(stage.rglob("*")):
        relative = file.relative_to(stage)
        target = root / relative
        if file.is_symlink() or target.resolve() != target:
            raise ValueError(f"Unexpected link: {relative}")
        if restoring and relative == Path(MANIFEST):
            continue
        if file.is_dir():
            continue
        if relative.parts[0] not in ("usr", "etc") or not file.is_file() or not target.is_file():
            raise ValueError(f"Only refresh existing system files: {relative}")
        if file.stat().st_mode & 0o7022 or target.stat().st_mode & 0o7022:
            raise ValueError(f"Unexpected permissions: {relative}")
        paths.append(relative)
    if not paths:
        raise ValueError("Empty payload")
    return paths


def sync_directory(directory):
    fd = os.open(directory, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def replace(source, target):
    # Create a new inode even if the desktop currently maps the old library.
    fd, name = tempfile.mkstemp(dir=target.parent)
    try:
        with os.fdopen(fd, "wb") as out, source.open("rb") as src:
            shutil.copyfileobj(src, out)
            out.flush()
            os.fchmod(out.fileno(), source.stat().st_mode & 0o777)
            os.fsync(out.fileno())
        os.replace(name, target)
    finally:
        with suppress(FileNotFoundError):
            os.unlink(name)


def recovery_paths(backup, root):
    files = paths(backup, root, restoring=True)
    records = json.loads((backup / MANIFEST).read_text(encoding="utf-8"))
    if set(records) != {str(p) for p in files}:
        raise ValueError("Incomplete or unexpected backup contents")
    pending = []
    for relative in files:
        entry = records[str(relative)]
        if identity(backup / relative) != entry["previous"]:
            raise ValueError(f"Damaged backup: {relative}")
        current = identity(root / relative)
        if current == entry["previous"]:
            continue
        if current != entry["published"]:
            raise ValueError(f"File changed since refresh: {relative}")
        pending.append(relative)
    return pending


def check_unmanaged(files, root):
    if not files:
        return
    owned = subprocess.run(["dpkg-query", "-S", *(str(root / path) for path in files)],
                           capture_output=True, text=True)
    if owned.stdout or owned.returncode != 1:
        raise SystemExit("Cannot refresh package-managed files\n" + owned.stdout + owned.stderr)


def refresh(stage, root, backup, files):
    # Finish and flush the entire backup before publishing a single change.
    directories = {backup, backup.parent}
    for relative in files:
        copy = backup / relative
        copy.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(root / relative, copy)
        with copy.open("rb") as data:
            os.fsync(data.fileno())
        if not filecmp.cmp(root / relative, copy, shallow=False):
            raise IOError(f"Backup verification failed for {relative}")
        for directory in copy.parents:
            if directory == backup:
                break
            directories.add(directory)
    # A complete, flushed manifest is required before the first replacement.
    # The old and staged identities let recovery distinguish a partial upgrade
    # from a newer edit that should never be overwritten.
    records = {str(path): {"previous": identity(backup / path), "published": identity(stage / path)}
               for path in files}
    with (backup / MANIFEST).open("x", encoding="utf-8") as manifest:
        json.dump(records, manifest, sort_keys=True)
        manifest.flush()
        os.fsync(manifest.fileno())
    for directory in sorted(directories, key=lambda path: len(path.parts), reverse=True):
        sync_directory(directory)
    applied = []
    try:
        for relative in files:
            target = root / relative
            record = records[str(relative)]
            if identity(target) != record["previous"] or identity(stage / relative) != record["published"]:
                raise ValueError(f"File changed during refresh: {relative}")
            replace(stage / relative, target)
            applied.append(relative)
            sync_directory(target.parent)
            if identity(target) != record["published"] or not filecmp.cmp(stage / relative, target, shallow=False):
                raise IOError(f"Verification failed for {relative}")
    except BaseException:
        failures = []
        for relative in reversed(applied):
            try:
                replace(backup / relative, root / relative)
                sync_directory((root / relative).parent)
            except OSError as error:
                failures.append(f"{relative}: {error}")
        if failures:
            raise RuntimeError(f"Recovery incomplete. Restore from {backup}: " + ", ".join(failures))
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", type=Path)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--restore", action="store_true", help="check or restore a verified desktop backup")
    args = parser.parse_args()
    root = Path("/")
    stage = args.stage.resolve()
    if args.restore:
        if stage.parent != Path("/var/backups") or not stage.name.startswith("waveos-desktop-") or stage.stat().st_uid != 0 or stage.stat().st_mode & 0o077:
            raise SystemExit("Restore requires a private root-owned WaveOS backup in /var/backups")
        files = recovery_paths(stage, root)
    else:
        files = paths(stage, root)
    check_unmanaged(files, root)
    print(f"Checked {len(files)} direct-installed files")
    if args.apply and files:
        if os.geteuid() != 0:
            raise SystemExit("--apply needs root")
        backup = Path(tempfile.mkdtemp(prefix="waveos-desktop-", dir="/var/backups"))
        print(f"Previous files saved in {backup}", flush=True)
        refresh(stage, root, backup, files)
        print(f"Installed and verified {len(files)} files")


if __name__ == "__main__":
    main()
