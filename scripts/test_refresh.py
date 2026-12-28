"""Check desktop refresh without writing to the installed system."""
import importlib.util
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch


source = Path(__file__).resolve().parents[1] / "tools/build/refresh.py"
spec = importlib.util.spec_from_file_location("refresh", source)
refresh = importlib.util.module_from_spec(spec)
spec.loader.exec_module(refresh)


@unittest.skipUnless(os.name == "posix", "Linux installer")
class RefreshTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        base = Path(temp.name).resolve()
        self.stage, self.root, self.backup = (base / name for name in ("stage", "root", "backup"))
        for tree, data in ((self.stage, "new"), (self.root, "old")):
            (tree / "usr").mkdir(parents=True)
            for name in ("first", "second"):
                path = tree / "usr" / name
                path.write_text(data)
                path.chmod(0o755)

    def install(self):
        files = refresh.paths(self.stage, self.root)
        refresh.refresh(self.stage, self.root, self.backup, files)

    def test_backup_and_mode(self):
        self.install()
        self.assertEqual((self.backup / "usr/first").read_text(), "old")
        path = self.root / "usr/first"
        self.assertEqual(path.read_text(), "new")
        self.assertEqual(path.stat().st_mode & 0o777, 0o755)

    def test_incomplete_backup_never_changes_desktop(self):
        with patch.object(refresh, "sync_directory", side_effect=OSError("disk full")):
            with self.assertRaises(OSError):
                self.install()
        self.assertEqual((self.root / "usr/first").read_text(), "old")

    def test_restore_continues_after_an_error(self):
        replace = refresh.replace

        def fail_last_restore(src, dest):
            if src == self.backup / "usr/second":
                raise OSError("write failed")
            replace(src, dest)

        with patch.object(refresh, "replace", fail_last_restore), patch.object(
                refresh.filecmp, "cmp", side_effect=[True, True, True, False]):
            with self.assertRaisesRegex(RuntimeError, "usr/second"):
                self.install()
        self.assertEqual((self.root / "usr/first").read_text(), "old")

    def test_partial_failure_restores_previous_files(self):
        replace = refresh.replace

        def fail_second(src, dest):
            if src == self.stage / "usr/second":
                raise OSError("simulated disk error")
            replace(src, dest)

        with patch.object(refresh, "replace", fail_second), self.assertRaises(OSError):
            self.install()
        for name in ("first", "second"):
            self.assertEqual((self.root / "usr" / name).read_text(), "old")

    def test_interrupted_install_recovers_offline_and_is_repeatable(self):
        # Stop a child after its first atomic replace, bypassing Python cleanup.
        pid = os.fork()
        if not pid:
            replace = refresh.replace
            def interrupt(src, dest):
                replace(src, dest)
                os._exit(73)
            refresh.replace = interrupt
            self.install()
            os._exit(1)
        self.assertEqual(os.waitpid(pid, 0)[1], 73 << 8)
        pending = refresh.recovery_paths(self.backup, self.root)
        self.assertEqual(pending, [Path("usr/first")])
        refresh.refresh(self.backup, self.root, self.root.parent / "reverse", pending)
        self.assertEqual(refresh.recovery_paths(self.backup, self.root), [])
        self.assertEqual((self.root / "usr/first").read_text(), "old")

    def test_corrupt_backup_and_newer_edits_are_rejected(self):
        self.install()
        target = self.root / "usr/second"
        target.write_text("newer")
        with self.assertRaisesRegex(ValueError, "changed since"):
            refresh.recovery_paths(self.backup, self.root)
        target.write_text("new")
        (self.backup / "usr/first").write_text("corrupt")
        with self.assertRaisesRegex(ValueError, "Damaged backup"):
            refresh.recovery_paths(self.backup, self.root)

    def test_package_takeover_rejected_before_publish(self):
        for status, output in [(0, "owner: /usr/first"), (1, "owner: /usr/second"), (2, "")]:
            result = refresh.subprocess.CompletedProcess([], status, output, "")
            with patch.object(refresh.subprocess, "run", return_value=result), self.assertRaises(SystemExit):
                refresh.check_unmanaged([Path("usr/first"), Path("usr/second")], self.root)

    def test_full_disk_while_recording_manifest(self):
        import errno
        with patch.object(refresh.json, "dump", side_effect=OSError(errno.ENOSPC, "full")):
            with self.assertRaises(OSError):
                self.install()
        self.assertEqual((self.root / "usr/first").read_text(), "old")

    def test_reject_missing_link_and_unsafe_mode_before_writing(self):
        dest = self.root / "usr/second"
        dest.unlink()
        with self.assertRaises(ValueError):
            self.install()
        dest.symlink_to("first")
        with self.assertRaises(ValueError):
            self.install()
        dest.unlink()
        dest.write_text("old")
        (self.stage / "usr/second").chmod(0o777)
        with self.assertRaises(ValueError):
            self.install()
        self.assertFalse(self.backup.exists())


if __name__ == "__main__":
    unittest.main()
