"""Regression tests for installation contracts. All package operations are simulated."""
import os
import re
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def bash():
    if os.name != "nt":
        return shutil.which("bash")
    root = Path(subprocess.check_output(["git", "--exec-path"], text=True).strip())
    return next(p / "bin/bash.exe" for p in root.parents if (p / "bin/bash.exe").is_file())


class Layout(unittest.TestCase):
    def test_component_registry(self):
        entries = [line.split() for line in (ROOT / "core/components.tsv").read_text().splitlines()]
        self.assertEqual(len(entries), len(dict(entries)))
        self.assertEqual({p.parent.name for p in (ROOT / "apps").glob("*/CMakeLists.txt")}, set(dict(entries)))
        for name, path in entries:
            self.assertEqual(path, f"apps/{name}")
            for filename in ("build.sh", "install.sh", "CMakeLists.txt"):
                self.assertTrue((ROOT / path / filename).is_file(), (name, filename))
        self.assertFalse(list((ROOT / "apps").rglob("WindowShadow.cpp")))
        for script in ("install.sh", "apply.sh"):
            for path in re.findall(r'\$repo/([a-zA-Z0-9./_-]+\.(?:sh|py))"', (ROOT / script).read_text(encoding="utf-8")):
                self.assertTrue((ROOT / path).is_file(), path)
        first_login = (ROOT / "system/first-login/install.sh").read_text(encoding="utf-8")
        for item in first_login.split('NEEDED="')[1].split('"')[0].split():
            self.assertTrue((ROOT / item).exists(), item)

    def test_stages(self):
        stages = subprocess.check_output([bash(), "install.sh", "--list-stages"], cwd=ROOT, text=True).splitlines()
        self.assertEqual(stages[5:-6], [row.split()[0] for row in (ROOT / "core/components.tsv").read_text().splitlines()])
        self.assertEqual(len(stages), len(set(stages)))

    def test_compatibility_entry_points(self):
        for entry, target in [("iso/build.sh", "distribution/iso/build.sh"),
                              ("updater/waveos-health", "system/updater/waveos-health")]:
            self.assertTrue((ROOT / target).is_file())
            self.assertIn(target, (ROOT / entry).read_text())

    def test_session_paths(self):
        staging = "tools/build/stage.sh"
        self.assertIn(staging, (ROOT / "distribution/debian/build.sh").read_text(encoding="utf-8"))
        for filename in ("packaging/install-dev.sh", staging,
                         "desktop/shell/install.sh", "desktop/shell/CMakeLists.txt"):
            text = (ROOT / filename).read_text(encoding="utf-8")
            targets = re.findall(r"core/session/[a-zA-Z0-9./_-]+", text)
            self.assertTrue(targets, filename)
            for path in targets:
                self.assertTrue((ROOT / path).exists(), path)

    def test_missing_manifest(self):
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            (folder / "source/core").mkdir(parents=True)
            (folder / "source/core/components.tsv").write_text("calculator\tapps/calculator\n", newline="\n")
            (folder / "build").mkdir()
            (folder / "build/install_manifest.txt").write_text("health")
            script = (ROOT / "system/updater/waveos-health").read_text(encoding="utf-8")
            (folder / "health").write_text(script, newline="\n", encoding="utf-8")
            result = subprocess.run([bash(), "-c", "dpkg() { return 0; }; source ./health build"],
                                    cwd=folder, capture_output=True, text=True)
            self.assertEqual(result.returncode, 1)
            self.assertIn("missing manifest: calculator", result.stdout)

    def test_health(self):
        script = (ROOT / "system/updater/waveos-health").read_text(encoding="utf-8")
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work)
            (folder / "health").write_text(script, newline="\n", encoding="utf-8")
            (folder / "present").touch()
            for manifest, expected in [("present", 0), ("missing", 1), ("present\nmissing", 1),
                                       ("missing\npresent\n", 1), ("present\nmissing\npresent", 1)]:
                (folder / "install_manifest.txt").write_text(manifest, newline="\n")
                result = subprocess.run([bash(), "-c", "dpkg() { return 0; }; source ./health ."],
                                        cwd=folder, capture_output=True, text=True)
                self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
                if expected:
                    self.assertIn("missing: missing", result.stdout)


if __name__ == "__main__":
    unittest.main()
