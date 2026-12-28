"""Tests that root never runs what another account can write to (updater/waveos-own-releases, and
the updater and install.sh that ask it), on made-up folders. test_release.py runs them.

Who may write where cannot be made up on Windows, so there root is whoever runs this, and
"another" a number nobody has; what goes by the write bits is tried where they mean something.
"""
import os
import re
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = (HERE.parent / "system/updater" / "waveos-own-releases").read_text(encoding="utf-8")


def bash():
    if os.name != "nt":
        return shutil.which("bash")
    root = Path(subprocess.run(["git", "--exec-path"], capture_output=True, text=True, check=True).stdout.strip())
    return str(next(p / "bin" / "bash.exe" for p in root.parents if (p / "bin" / "bash.exe").exists()))


class Ownership(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="waveos-own-test-"))
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)
        # What is made here stands for what only root can change: not group-writable because of
        # the umask whoever runs this has (0002 on Ubuntu).
        was = os.umask(0o022)
        self.addCleanup(os.umask, was)
        self.me = self.sh("id -u")[1].strip()
        for name in ("complete", "source/install.sh", "build/app/app.deb"):
            self.write(f"bundles/1.0/{name}", name)

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")

    def sh(self, script):
        answer = subprocess.run([bash(), "-c", script], capture_output=True, text=True, encoding="utf-8", cwd=self.root)
        return answer.returncode, answer.stdout, answer.stderr

    def tool(self, arguments, root=None, change=lambda text: text):
        """The tool, with root being whoever runs this (all is root's), or a number nobody has."""
        root = self.me if root is None else root
        text = change(re.sub(r"-uid 0\b", f"-uid {root}", TOOL).replace("chown root:root", "true").replace("chown -Rh root:root", "true"))
        self.write("tool", text)
        return self.sh(f"sh ./tool {arguments}")

    def test_roots_own_is_left_alone(self):
        before = (self.root / "bundles/1.0").stat().st_ino
        code, said, wrong = self.tool('"$PWD/bundles"')
        self.assertEqual((code, said, wrong), (0, "", ""))
        self.assertEqual((self.root / "bundles/1.0").stat().st_ino, before)

    # As it is on a computer: another's before, root's in the new folder.
    ANOTHERS = staticmethod(lambda text: text.replace('others=$(foreign "$release") && [ -z "$others" ] && continue', ""))

    def test_anothers_is_copied_and_kept(self):
        before = (self.root / "bundles/1.0/source/install.sh").stat().st_ino
        code, said, wrong = self.tool('"$PWD/bundles"', change=self.ANOTHERS)
        self.assertEqual((code, wrong), (0, ""), said)
        self.assertNotIn("not gone back to", said)
        self.assertNotEqual((self.root / "bundles/1.0/source/install.sh").stat().st_ino, before)
        self.assertEqual(sorted(p.relative_to(self.root / "bundles").as_posix() for p in (self.root / "bundles").rglob("*") if p.is_file()),
                         ["1.0/build/app/app.deb", "1.0/complete", "1.0/source/install.sh"])

    def test_one_changed_later_is_not_gone_back_to(self):
        time.sleep(1.1)
        self.write("bundles/1.0/source/install.sh", "something else")
        # Set back, as someone hiding it would.
        os.utime(self.root / "bundles/1.0/source/install.sh", (1, 1))
        code, said, _ = self.tool('"$PWD/bundles"', change=lambda t: self.ANOTHERS(t).replace("SETTLED=21600", "SETTLED=0"))
        self.assertEqual(code, 0, said)
        self.assertIn("was changed after it was put there", said)
        self.assertFalse((self.root / "bundles/1.0/complete").exists())

    def test_one_that_cannot_be_copied_is_not_gone_back_to(self):
        for broken in ('mktemp() { return 1; }\n', 'tar() { return 2; }\n', 'tar() { case "$*" in *-cf*) command tar "$@"; return 2 ;; *) command tar "$@" ;; esac; }\n'):
            with self.subTest(broken=broken):
                self.write("bundles/1.0/complete", "")
                code, said, _ = self.tool('"$PWD/bundles"', change=lambda t: self.ANOTHERS(t).replace("set -u\n", "set -u\n" + broken))
                self.assertEqual(code, 1)
                self.assertIn("could not be made root's own", said)
                self.assertFalse((self.root / "bundles/1.0/complete").exists())
                self.assertEqual([p.name for p in (self.root / "bundles").iterdir()], ["1.0"])

    def test_a_pipe_is_not_opened_nor_copied(self):
        if not hasattr(os, "mkfifo"):
            self.skipTest("pipes of this kind are made on Linux, not on Windows")
        os.mkfifo(self.root / "bundles/1.0/source/pipe")
        # Nothing ever writes to it: an open would hold for ever.
        code, said, wrong = self.tool('"$PWD/bundles"', change=self.ANOTHERS)
        self.assertEqual((code, wrong), (0, ""), said)
        self.assertFalse((self.root / "bundles/1.0/source/pipe").exists())
        self.assertEqual((self.root / "bundles/1.0/source/install.sh").read_text(), "source/install.sh")

    def test_what_a_cut_off_own_left_is_put_back(self):
        # Power lost between the two moves: the new copy is whole, the release is not there.
        cut = self.root / "bundles/.own.1.0.abc123"
        (cut / "release/source").mkdir(parents=True)
        (cut / "release/complete").write_text("")
        (self.root / "bundles/1.0").rename(cut / "before")
        code, said, wrong = self.tool('"$PWD/bundles"')
        self.assertEqual((code, wrong), (0, ""), said)
        self.assertTrue((self.root / "bundles/1.0/complete").exists())
        self.assertEqual([p.name for p in (self.root / "bundles").iterdir() if p.name.startswith(".own")], [])
        # And lost before the new copy was there at all: the old one comes back as it was.
        self.sh("rm -rf bundles/.own.*")
        self.write("bundles/1.0/source/install.sh", "as it was")
        cut = self.root / "bundles/.own.1.0.def456"
        cut.mkdir()
        (self.root / "bundles/1.0").rename(cut / "before")
        code, said, wrong = self.tool('"$PWD/bundles"')
        self.assertEqual((code, wrong), (0, ""), said)
        self.assertTrue((self.root / "bundles/1.0/source/install.sh").exists())

    def test_the_one_running_is_not_touched(self):
        code, said, _ = self.tool('"$PWD/bundles" "$PWD/bundles/1.0"', root=4242424)
        self.assertEqual((code, said), (0, ""))

    def test_check(self):
        up_to_here = lambda t: t.replace('foreign_above "$release" /)', 'foreign_above "$release" "$(readlink -f bundles)")')
        self.assertEqual(self.tool("--check bundles/1.0", change=up_to_here)[:2], (0, ""))
        self.assertEqual(self.tool("--check bundles/1.0", root=4242424, change=up_to_here)[0], 1)
        self.assertEqual(self.tool("--check bundles/2.0", change=up_to_here)[0], 1)
        # A search that could not be made is no answer.
        code, said, _ = self.tool("--check bundles/1.0", change=lambda t: up_to_here(t).replace("set -u\n", "set -u\nfind() { return 1; }\n"))
        self.assertEqual(code, 1)
        self.assertIn("could not be found out", said)

    def test_check_looks_above(self):
        above = lambda t: t.replace('others=$(foreign "$release")', "others=")
        code, said, _ = self.tool("--check bundles/1.0", root=4242424, change=above)
        self.assertEqual(code, 1)
        self.assertIn("not only root can change", said)

    def test_what_others_may_write_to(self):
        def tried(mode, where="bundles/1.0/source/install.sh"):
            self.sh(f"chmod {mode} {where}")
            return self.tool("--check bundles/1.0", change=lambda t: t.replace('foreign_above "$release" /)', 'foreign_above "$release" "$(readlink -f bundles)")').replace("! -gid 0", "! -gid 4242424"))[0]
        self.sh("chmod 666 bundles/1.0/complete")
        if self.sh("find bundles/1.0/complete -perm -0002")[1] == "":
            self.skipTest("write bits mean nothing on this disk")
        self.sh("chmod 644 bundles/1.0/complete")
        self.assertEqual(tried(644), 0)
        self.assertEqual(tried(646), 1)
        self.assertEqual(tried(664), 1)
        self.sh("chmod 644 bundles/1.0/source/install.sh")
        self.assertEqual(tried(777, "bundles"), 1)

    def link(self, target, name):
        """A link in the kept release, or no test where links cannot be made."""
        path = self.root / name
        if path.exists() or path.is_symlink():
            path.unlink()
        try:
            os.symlink(target, path)
        except OSError as wrong:
            self.skipTest(f"links cannot be made here: {wrong}")
        return path

    def test_a_link_is_not_taken_for_roots(self):
        up_to_here = lambda t: t.replace('foreign_above "$release" /)', 'foreign_above "$release" "$(readlink -f bundles)")')
        self.write("outside.sh", "whoever writes this, root runs")
        for what, target in (("escaping", "../../../outside.sh"), ("absolute", (self.root / "outside.sh").as_posix()),
                             ("inside", "install.sh")):
            with self.subTest(what=what):
                link = self.link(target, "bundles/1.0/source/install.sh")
                code, said, _ = self.tool("--check bundles/1.0", change=up_to_here)
                self.assertEqual(code, 1)
                self.assertIn("is a link", said)
                self.assertEqual(self.tool('"$PWD/bundles"')[0], 1)
                self.assertFalse((self.root / "bundles/1.0/complete").exists())
                link.unlink()
                self.write("bundles/1.0/complete", "complete")
                self.write("bundles/1.0/source/install.sh", "source/install.sh")

    def test_a_link_inside_another_folder_is_refused(self):
        # A link to a file within the release is not allowed either: what root runs must have
        # no way of being changed by another account.
        up_to_here = lambda t: t.replace('foreign_above "$release" /)', 'foreign_above "$release" "$(readlink -f bundles)")')
        self.link("install.sh", "bundles/1.0/source/alias.sh")
        code, said, _ = self.tool("--check bundles/1.0", change=up_to_here)
        self.assertEqual(code, 1)
        self.assertIn("is a link", said)
        code, said, _ = self.tool('"$PWD/bundles"', change=self.ANOTHERS)
        self.assertEqual(code, 1)
        self.assertIn("could not be made root's own", said)
        self.assertFalse((self.root / "bundles/1.0/complete").exists())
        self.assertEqual((self.root / "bundles/1.0/source/alias.sh").is_symlink(), True)

    def test_packages_built_by_another(self):
        self.write("built/app/app.deb", "")
        self.assertEqual(self.tool('--built "$PWD/built"')[:2], (0, ""))
        self.assertTrue((self.root / "built/app/app.deb").exists())
        self.assertEqual(self.tool('--built "$PWD/built"', root=4242424)[0], 0)
        self.assertFalse((self.root / "built/app").exists())


class WhoAsks(unittest.TestCase):
    """That it is asked, and before anything of a release is run."""

    def read(self, name):
        return (HERE.parent / name).read_text(encoding="utf-8")

    def test_installing_owns_first(self):
        text = self.read("install.sh")
        self.assertLess(text.index("updater/waveos-own-releases"), text.index("for stage in "))

    def run_piece(self, tool, call):
        text = self.read("system/updater/waveos-update")
        function = text[text.index("install_release() {"):]
        function = function[:function.index("\n}\n") + 3]
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "old" / "source"
            source.mkdir(parents=True)
            (source / "install.sh").write_text('STAGES="a b"\necho ran > ../../ran\n', newline="\n")
            (Path(folder) / "tool").write_text(tool, newline="\n")
            script = f'own_releases="sh $PWD/tool"; log=$PWD/log; : > log\ncounted() {{ :; }}\nsay() {{ :; }}\nnote() {{ echo "$*" >> "$log"; }}\nsleep() {{ :; }}\n{function}\n{call}'
            answer = subprocess.run([bash(), "-c", script], cwd=folder, capture_output=True, text=True)
            return answer.returncode, (Path(folder) / "ran").exists(), (Path(folder) / "log").read_text(), answer.stderr

    def test_the_updater_refuses(self):
        code, ran, log, _ = self.run_piece('echo "not only root can change x"; exit 1\n', 'install_release "$PWD/old" built')
        self.assertEqual((code != 0, ran), (True, False), log)
        self.assertIn("not only root can change x", log)
        code, ran, _, wrong = self.run_piece("exit 0\n", 'install_release "$PWD/old" built')
        self.assertEqual((code, ran, wrong), (0, True, ""))

    def test_a_bundle_is_made_roots(self):
        text = self.read("scripts/release-build.sh")
        self.assertLess(text.index('chown -Rh root:root "$place"'), text.index('tar -C "$bundles" -cf -'))


if __name__ == "__main__":
    unittest.main()
