"""Tests the account half of forget-mos (system/forget-mos/account.sh): what an account kept
from MOS moves to WaveOS's names, and a link the account made is never followed out of its
home. It runs as the account itself, so nothing there belongs to root; test_release.py runs
these too.
"""
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ACCOUNT = HERE.parent / "system" / "forget-mos" / "account.sh"
INSTALL = HERE.parent / "system" / "forget-mos" / "install.sh"


def bash():
    if os.name != "nt":
        return shutil.which("bash")
    root = Path(subprocess.run(["git", "--exec-path"], capture_output=True, text=True, check=True).stdout.strip())
    return str(next(p / "bin" / "bash.exe" for p in root.parents if (p / "bin" / "bash.exe").exists()))


class Account(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="waveos-forget-mos-test-"))
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)
        self.tool = self.root / "account.sh"
        self.tool.write_text(ACCOUNT.read_text(encoding="utf-8"), encoding="utf-8", newline="\n")

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")
        return path

    def read(self, name):
        return (self.root / name).read_text(encoding="utf-8")

    def run_account(self):
        # account.sh is given the home as the account would see it; on Windows a path of
        # Git Bash's own, relative to the made-up home.
        env = dict(os.environ)
        if os.name == "nt":
            # Git Bash copies on "ln -s" unless told to make a link of the system's own.
            env["MSYS"] = "winsymlinks:nativestrict"
        return subprocess.run([bash(), process_script(self.tool), "home"], cwd=self.root, env=env,
                              capture_output=True, text=True, encoding="utf-8")

    def test_old_names_move_to_waveos(self):
        self.write("home/.config/mos/mos-appstore.conf", "path=/usr/share/mos/x\napp=org.mos.Store\n")
        self.write("home/.local/share/mos/data.txt", "kept")
        self.write("home/.config/kdeglobals", "[General]\nColorScheme=MOSDark\nTheme=MOS-dark\n")
        self.write("home/.config/kwinrc", "[General]\nlibrary=org.mos.decoration\ntheme=MOS\n")
        self.write("home/.local/share/applications/store.desktop", "[Desktop Entry]\nIcon=mos-app-store\nExec=mos-store\n")
        self.write("home/.local/share/konsole/MOSDark.profile", "ColorScheme=MOSDark\n")
        self.write("home/.config/gtk-3.0/mos.css", "button {}\n")
        self.write("home/.config/gtk-3.0/gtk.css", "@import 'mos.css';\nwindow {}\n")
        self.write("home/.mozilla/firefox/p1/chrome/mos-buttons/close.svg", "<svg/>")

        done = self.run_account()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.read("home/.config/waveos/waveos-appstore.conf"), "path=/usr/share/waveos/x\napp=org.waveos.Store\n")
        self.assertTrue((self.root / "home/.local/share/waveos/data.txt").exists())
        self.assertIn("ColorScheme=WaveOSDark", self.read("home/.config/kdeglobals"))
        self.assertIn("library=org.waveos.decoration", self.read("home/.config/kwinrc"))
        self.assertIn("Icon=waveos-app-store", self.read("home/.local/share/applications/store.desktop"))
        self.assertIn("Exec=waveos-store", self.read("home/.local/share/applications/store.desktop"))
        self.assertIn("ColorScheme=WaveOSDark", self.read("home/.local/share/konsole/WaveOSDark.profile"))
        self.assertFalse((self.root / "home/.local/share/konsole/MOSDark.profile").exists())
        self.assertFalse((self.root / "home/.config/gtk-3.0/mos.css").exists())
        self.assertNotIn("mos.css", self.read("home/.config/gtk-3.0/gtk.css"))
        self.assertIn("window {}", self.read("home/.config/gtk-3.0/gtk.css"))
        self.assertFalse((self.root / "home/.mozilla/firefox/p1/chrome/mos-buttons").exists())
        # Left behind as links for the session that is still running.
        links = subprocess.run([bash(), "-c", "[ -L home/.config/mos ] && [ -L home/.local/share/mos ]"],
                               cwd=self.root, capture_output=True, text=True)
        self.assertEqual(links.returncode, 0, links.stderr)

        # Running it again changes nothing.
        before = {p.relative_to(self.root).as_posix(): p.read_bytes() for p in (self.root / "home").rglob("*") if p.is_file() and not p.is_symlink()}
        again = self.run_account()
        self.assertEqual(again.returncode, 0, again.stderr)
        after = {p.relative_to(self.root).as_posix(): p.read_bytes() for p in (self.root / "home").rglob("*") if p.is_file() and not p.is_symlink()}
        self.assertEqual(before, after)

    def test_link_out_of_home_is_not_followed(self):
        if not hasattr(os, "symlink"):
            self.skipTest("links cannot be made here")
        # What the audit did: the account made its WaveOS folder a link to /etc and put
        # a profile script in its MOS folder; root's old copy ran through the link.
        self.write("home/.config/mos/profile.d/evil.sh", "echo owned > /tmp/should-not-exist\n")
        (self.root / "outside/etc").mkdir(parents=True)
        try:
            os.symlink("../../outside/etc", self.root / "home/.config/waveos")
        except OSError as wrong:
            self.skipTest(f"links cannot be made here: {wrong}")
        done = self.run_account()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(list((self.root / "outside/etc").rglob("*")), [])
        self.assertTrue((self.root / "home/.config/mos/profile.d/evil.sh").exists())

    def test_symlinked_folders_and_files_stay_untouched(self):
        if not hasattr(os, "symlink"):
            self.skipTest("links cannot be made here")
        self.write("outside/etc/nsswitch.conf", "passwd: files org.mos.Foo\n")
        self.write("outside/victim", "ColorScheme=MOSDark\n")
        self.write("outside/gtk/mos.css", "button {}\n")
        self.write("home/.config/mos/keep.txt", "x")
        (self.root / "home/.config").mkdir(parents=True, exist_ok=True)
        (self.root / "home/.config/gtk-3.0").mkdir(parents=True, exist_ok=True)
        try:
            os.symlink("../../outside/etc", self.root / "home/.config/waveos")
            os.symlink("../../outside/victim", self.root / "home/.config/kdeglobals")
            os.symlink("../../outside/gtk", self.root / "home/.config/gtk-3.0/linked")
            os.symlink("../../outside/gtk", self.root / "home/.config/gtk-4.0")
        except OSError as wrong:
            self.skipTest(f"links cannot be made here: {wrong}")
        done = self.run_account()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.read("outside/etc/nsswitch.conf"), "passwd: files org.mos.Foo\n")
        self.assertEqual(self.read("outside/victim"), "ColorScheme=MOSDark\n")
        self.assertTrue((self.root / "outside/gtk/mos.css").exists())

    def test_install_runs_it_as_the_account(self):
        text = INSTALL.read_text(encoding="utf-8")
        self.assertIn('runuser -u "$user" -- sh -s "$home" < "$here/account.sh"', text)
        self.assertNotIn('sh "$here/account.sh" "$home" "$uid" "$gid"', text)


def process_script(path):
    """The script's path as the shell that runs it sees it (Git Bash takes a Windows path)."""
    return str(path).replace("\\", "/")


if __name__ == "__main__":
    unittest.main()
