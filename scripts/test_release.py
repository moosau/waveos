#!/usr/bin/env python3
"""Tests what decides whether a release may go out, with no VM and no network:

    python scripts/test_release.py

release.sh whole, in a repository made for it and thrown away, with stand-ins for ssh, GitHub,
the VM and VirtualBox: whatever is committed, edited or added while it runs, it publishes the
commit it built or nothing. boot-crashes.py on made-up journals, and which files risk calls
high. How a change to one of Ubuntu's packages goes on (build-patched.sh), and when a machine can
take a ready-built release, and what is kept when one is put back (updater/). release.sh runs this before every release,
and with it the tests in the test_*.py files beside this one.
"""
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent


def load(name):
    loader = importlib.machinery.SourceFileLoader(re.sub(r"\W", "_", name), str(HERE / name))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


def bash():
    # On Windows a plain "bash" can be another one, of a Linux system beside it.
    if os.name != "nt":
        return shutil.which("bash")
    root = Path(subprocess.run(["git", "--exec-path"], capture_output=True, text=True, check=True).stdout.strip())
    return str(next(p / "bin" / "bash.exe" for p in root.parents if (p / "bin" / "bash.exe").exists()))


# Each stand-in writes down that it was called; $MEDDLE is what someone else does meanwhile.
STANDINS = {
    "ssh": '''case "$*" in
    *boot_id*) [ -f "$SANDBOX/restarted" ] && echo new || echo old ;;
    *reboot*) touch "$SANDBOX/restarted" ;;
esac''',
    "scp": 'for last; do :; done; echo bundle > "$last"',
    "powershell.exe": 'case "$*" in *sync*) meddle sync ;; esac',
    "VBoxManage": """echo 'VMState="running"'""",
    "sleep": ":",
    "gh": '''echo "gh $*" >> "$SANDBOX/calls"
if [ "$2" = create ]; then
    meddle gh
    while [ $# -gt 0 ]; do case "$1" in v[0-9]*) tag=$1 ;; --target) target=$2; shift ;; esac; shift; done
    git -C "$SANDBOX/github.git" tag "$tag" "$target"
fi''',
}
MEDDLE = 'meddle() { if [ "$MEDDLE_WHEN" = "$1" ]; then (cd "$SANDBOX/repo" && eval "$MEDDLE_WHAT"); fi; }\n'
COMMIT = "echo later > later.txt && git add later.txt && git commit -q -m Later"
EDIT = "echo changed >> app/main.cpp"
NEW_FILE = "echo new > app/new.cpp"


class Release(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # A throw-away signing key, outside the repository each test makes: shipping signs
        # with the real key, whose private half is never in this repository.
        cls.key_dir = Path(tempfile.mkdtemp(prefix="waveos-release-key-"))
        cls.signing_key = cls.key_dir / "release-signing.key"
        subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048",
                        "-out", str(cls.signing_key)], check=True, capture_output=True)
        cls.signing_key.chmod(0o600)
        cls.addClassCleanup(shutil.rmtree, cls.key_dir, ignore_errors=True)

    def setUp(self):
        self.sandbox = Path(tempfile.mkdtemp(prefix="waveos-release-test-"))
        self.addCleanup(shutil.rmtree, self.sandbox, onerror=lambda f, p, e: (os.chmod(p, 0o700), f(p)))
        repo = self.repo = self.sandbox / "repo"
        for folder in (repo / "scripts", repo / "app", repo / "tests" / "visual", self.sandbox / "bin", self.sandbox / "temp"):
            folder.mkdir(parents=True)

        def write(path, text):
            path.write_text(text, encoding="utf-8", newline="\n")
            path.chmod(0o755)
        for name, does in STANDINS.items():
            write(self.sandbox / "bin" / name, "#!/bin/bash\n" + MEDDLE + does + "\n")
        if os.name != "nt":
            # The simulated Windows tools receive native paths on Linux.
            write(self.sandbox / "bin" / "cygpath", '#!/bin/bash\necho "$2"\n')
        real = (HERE / "release.sh").read_text(encoding="utf-8")
        real, changed = re.subn(r'^vbox=.*$', 'vbox="$SANDBOX/bin/VBoxManage"', real, flags=re.M)
        self.assertEqual(changed, 1)
        write(repo / "scripts" / "release.sh", real)
        shutil.copy(HERE / "release-guard.sh", repo / "scripts")
        for name in ("design-check.py", "readme-check.py", "test_release.py"):
            write(repo / "scripts" / name, "")
        write(repo / "scripts" / "risk", "import subprocess, os\n"
              "subprocess.run([os.environ['BASH_HERE'], '-c', os.environ['MEDDLE_CODE'] + 'meddle risk'], check=True)\n")
        write(repo / "tests" / "visual" / "run.sh", "#!/bin/bash\n" + MEDDLE + "meddle tests\n")
        write(repo / "app" / "main.cpp", "int main() {}\n")
        write(repo / "VERSION", "1.0.0\n")
        write(self.sandbox / "notes.txt", "Notes.\n")
        self.environment = {**os.environ, "SANDBOX": self.sandbox.as_posix(), "TEMP": str(self.sandbox / "temp"),
                            "BASH_HERE": bash(), "MEDDLE_CODE": MEDDLE, "MEDDLE_WHEN": "", "MEDDLE_WHAT": "",
                            "WAVEOS_RELEASE_SIGNING_KEY": self.signing_key.as_posix(),
                            "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}
        for name in ("GIT_AUTHOR", "GIT_COMMITTER"):
            self.environment |= {f"{name}_NAME": "Test", f"{name}_EMAIL": "test@example.org"}
        self.git("init", "-q", "-b", "main")
        self.git("init", "-q", "--bare", "-b", "main", str(self.sandbox / "github.git"))
        self.git("remote", "add", "origin", (self.sandbox / "github.git").as_posix())
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "First")
        self.git("push", "-q", "-u", "origin", "main")
        self.first = self.git("rev-parse", "HEAD")

    def git(self, *arguments, where=None):
        answer = subprocess.run(["git", "-C", str(where or self.repo), *arguments], capture_output=True, text=True, env=self.environment)
        self.assertEqual(answer.returncode, 0, answer.stderr)
        return answer.stdout.strip()

    def release(self, when="", what=""):
        # Nothing is run unless what it would reach the outside by is the stand-in.
        script = ('PATH="$(cd "$SANDBOX/bin" && pwd):$PATH"; for c in ssh scp gh powershell.exe sleep; do '
                  'case "$(command -v $c)" in */waveos-release-test-*/bin/$c) ;; *) echo "not the stand-in: $c"; exit 99 ;; esac; done; '
                  'cd "$SANDBOX/repo" && exec bash scripts/release.sh 1.1.0 "$SANDBOX/notes.txt"')
        answer = subprocess.run([bash(), "-c", script], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300,
                                env={**self.environment, "MEDDLE_WHEN": when, "MEDDLE_WHAT": what})
        self.assertNotEqual(answer.returncode, 99, answer.stdout)
        return answer.returncode, answer.stdout + answer.stderr

    def assert_nothing_published(self, said):
        github = self.sandbox / "github.git"
        self.assertEqual(self.git("rev-parse", "main", where=github), self.first, said)
        self.assertEqual(self.git("tag", where=github), "", said)
        self.assertFalse((self.sandbox / "calls").exists(), said)

    def test_undisturbed(self):
        code, said = self.release()
        self.assertEqual(code, 0, said)
        github = self.sandbox / "github.git"
        released = self.git("rev-parse", "main", where=github)
        self.assertEqual(self.git("rev-parse", "v1.1.0", where=github), released)
        self.assertEqual(self.git("rev-parse", released + "^"), self.first)
        self.assertEqual(self.git("show", released + ":VERSION"), "1.1.0")

    def test_disturbed(self):
        for when in ("risk", "sync", "tests"):
            for what in (COMMIT, EDIT, NEW_FILE):
                with self.subTest(when=when, what=what):
                    self.doCleanups()
                    self.setUp()
                    code, said = self.release(when, what)
                    self.assertNotEqual(code, 0, said)
                    self.assertIn("nothing was published", said)
                    self.assert_nothing_published(said)

    def test_untidy_at_the_start(self):
        (self.repo / "app" / "new.cpp").write_text("new")
        code, said = self.release()
        self.assertNotEqual(code, 0)
        self.assertIn("app/new.cpp", said)
        self.assert_nothing_published(said)
        self.assertEqual(self.git("rev-parse", "HEAD"), self.first)

    def test_a_commit_as_it_is_published(self):
        # Too late to stop it, and still the tag is on the commit that was built.
        code, said = self.release("gh", COMMIT + " && git push -q origin main")
        self.assertEqual(code, 0, said)
        tagged = self.git("rev-parse", "v1.1.0", where=self.sandbox / "github.git")
        self.assertEqual(self.git("rev-parse", tagged + "^"), self.first)
        self.assertEqual(self.git("log", "-1", "--format=%s", tagged), "1.1.0.")


BOOT = "0123456789abcdef0123456789abcdef"


def crash(program, *frames, signal=11, others=()):
    """A crash as systemd-coredump writes it down; frames are (function, library), the top first."""
    trace = lambda rows: "".join(f"#{i}  0x00007c7b33fea525 {f} ({lib} + 0x1ea525)\n" for i, (f, lib) in enumerate(rows))
    message = f"Process 7 ({program}) of user 1000 dumped core.\n\nModule libzstd.so.1 from deb libzstd-1.5\nStack trace of thread 7:\n" + trace(frames)
    if others:
        message += "\nStack trace of thread 8:\n" + trace(others)
    return json.dumps({"_BOOT_ID": BOOT, "MESSAGE_ID": "fc2e22bc6ee647b6b90729ab34a250b1", "MESSAGE": message + "ELF object binary architecture: AMD x86-64",
                       "COREDUMP_EXE": f"/usr/bin/{program}", "COREDUMP_SIGNAL": str(signal)})


class Crashes(unittest.TestCase):
    def judge(self, *lines):
        with tempfile.TemporaryDirectory() as folder:
            journal = Path(folder) / "journal"
            journal.write_text("\n".join(lines), encoding="utf-8")
            answer = subprocess.run([sys.executable, "-X", "utf8", str(HERE / "boot-crashes.py"), BOOT, "--journal", str(journal)],
                                    capture_output=True, text=True, encoding="utf-8")
        return answer.returncode, answer.stdout

    def test_ours(self):
        for program in ("waveos-calculator", "kwin_wayland", "plasmashell", "sddm-greeter-qt6", "ksecretd", "kwalletd6", "gnome-keyring-daemon", "Xwayland", "konsole", "systemsettings"):
            code, said = self.judge(crash(program, ("raise", "libc.so.6")))
            self.assertEqual((code, said), (1, f"{program} crashed: SIGSEGV\n"))

    def test_others(self):
        for program in ("firefox", "soffice.bin", "my-konsole-tool", "timeout"):
            code, said = self.judge(crash(program, ("raise", "libc.so.6"), ("f", program)))
            self.assertEqual(code, 0, said)
            self.assertIn("(not WaveOS's; it does not count)", said)
        self.assertEqual(self.judge()[0], 0)

    def test_our_parts_in_others(self):
        qt = ("_ZN7QWidget4fontEv", "libQt6Widgets.so.6")
        for library in ("breeze6.so", "libbreezecommon6.so.6", "libKF6WidgetsAddons.so.6", "libwaveosdesign.so", "/usr/lib/qt6/plugins/styles/breeze6.so"):
            code, said = self.judge(crash("okular", ("raise", "libc.so.6"), qt, ("draw", library), qt, ("main", "okular")))
            self.assertEqual(code, 1, said)
            self.assertIn("okular crashed: SIGSEGV in WaveOS's " + library.rsplit("/", 1)[-1], said)

    def test_our_parts_only_near(self):
        ours, own = ("draw", "breeze6.so"), ("paint", "okular")
        # The program's own code crashed, with our controls further down, or in another thread.
        self.assertEqual(self.judge(crash("okular", ("memcpy", "libc.so.6"), own, ours, own))[0], 0)
        self.assertEqual(self.judge(crash("okular", own, others=[ours]))[0], 0)
        self.assertEqual(self.judge(crash("okular", ("f", "libpoppler.so.140"), ours))[0], 0)
        self.assertEqual(self.judge(crash("okular"))[0], 0)

    def test_another_start_of_the_computer(self):
        self.assertEqual(self.judge(crash("waveos-calculator").replace(BOOT, "f" * 32))[0], 0)


class Risk(unittest.TestCase):
    def rate(self, path, text):
        changes = type("Changes", (), {"lines": {path: text.splitlines()}, "functions": {path: text.splitlines()}})
        return load("risk").risk_of(changes, path)[0]

    def test_by_place(self):
        for path in ("desktop/apply-layout.sh", "desktop/layout.js", "apps/settings/src/Prefs.cpp",
                     "apps/diskutility/src/Disks.cpp", "apps/passwords/src/Keyring.cpp",
                     "system/updater/waveos-update", "distribution/iso/build.sh", "framework/updates/Updates.cpp",
                     "core/components.tsv", "compositor/glass/glass.cpp", "system/login/sddm/build.sh", "store/src/Snapd.cpp", "store/src/Store.h", "settings/src/Prefs.cpp", "setup/src/Access.cpp",
                     "gtk/firefox/user.js", "widgets/kcoreaddons/unmap-once.patch", "scripts/release-guard.sh", "scripts/install-patched.sh", "scripts/boot-crashes.py", "scripts/risk", "login/a.cpp"):
            self.assertEqual(self.rate(path, "x"), "high", path)

    def test_by_what_it_does(self):
        for line in ("kwriteconfig6 --file kwinrc --key a b", "gsettings set org.gnome a b", "apt-get -y install foo", "snap refresh", "dpkg_install a.deb", "usermod -aG x y", "systemctl --user enable a"):
            self.assertEqual(self.rate("shell/new-helper", line), "high", line)

    def test_the_rest(self):
        for path, text in (("weather/src/Sky.cpp", "int sky() { return 1; }"), ("settings/src/WindowShadow.cpp", "x"), ("store/src/WindowShadow.h", "x"), ("calculator/qml/engine.js", "x"),
                           ("music/src/Player.cpp", "a snapshot, adapted; update(); installEventFilter(x)")):
            self.assertEqual(self.rate(path, text), "middle", path)


class RiskBaseline(unittest.TestCase):
    def repo(self):
        where = Path(tempfile.mkdtemp(prefix="waveos-risk-baseline-"))
        self.addCleanup(shutil.rmtree, where, ignore_errors=True)
        (where / "scripts").mkdir(parents=True)
        shutil.copy(HERE / "risk", where / "scripts" / "risk")
        env = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1",
               "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.org",
               "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.org"}
        self.git(where, env, "init", "-q", "-b", "main")
        return where, env

    def git(self, where, env, *arguments):
        answer = subprocess.run(["git", "-C", str(where), *arguments], capture_output=True, text=True, env=env)
        self.assertEqual(answer.returncode, 0, answer.stderr)
        return answer.stdout.strip()

    def risk(self, where, env):
        return subprocess.run([sys.executable, str(where / "scripts" / "risk")], capture_output=True, text=True, env=env)

    def test_first_release_counts_the_whole_tree(self):
        where, env = self.repo()
        (where / "system").mkdir()
        (where / "system" / "thing.sh").write_text("#!/bin/sh\n", encoding="utf-8")
        self.git(where, env, "add", "-A")
        self.git(where, env, "commit", "-q", "-m", "First")
        answer = self.risk(where, env)
        self.assertEqual(answer.returncode, 3, answer.stdout + answer.stderr)
        self.assertIn("system/thing.sh", answer.stdout)
        self.assertIn("4b825dc642cb6eb9a060e54bf8d69288fbee4904", answer.stdout)

    def test_a_release_tag_measures_from_that_tag(self):
        where, env = self.repo()
        (where / "system").mkdir()
        (where / "system" / "old.sh").write_text("#!/bin/sh\n", encoding="utf-8")
        self.git(where, env, "add", "-A")
        self.git(where, env, "commit", "-q", "-m", "First")
        self.git(where, env, "tag", "v1.0.0")
        (where / "notes.txt").write_text("later\n", encoding="utf-8")
        self.git(where, env, "add", "-A")
        self.git(where, env, "commit", "-q", "-m", "Later")
        answer = self.risk(where, env)
        self.assertEqual(answer.returncode, 0, answer.stdout + answer.stderr)
        self.assertIn("1 files changed", answer.stdout)
        self.assertNotIn("system/old.sh", answer.stdout)

    def test_a_shallow_clone_is_refused(self):
        where, env = self.repo()
        (where / "notes.txt").write_text("hello\n", encoding="utf-8")
        self.git(where, env, "add", "-A")
        self.git(where, env, "commit", "-q", "-m", "First")
        shallow = Path(tempfile.mkdtemp(prefix="waveos-risk-shallow-"))
        self.addCleanup(shutil.rmtree, shallow, ignore_errors=True)
        clone = subprocess.run(["git", "clone", "-q", "--depth", "1", where.as_uri(), str(shallow / "repo")],
                               capture_output=True, text=True, env=env)
        self.assertEqual(clone.returncode, 0, clone.stderr)
        answer = self.risk(shallow / "repo", env)
        self.assertEqual(answer.returncode, 2, answer.stdout + answer.stderr)
        self.assertIn("shallow", answer.stderr)


def piece(path, first, last):
    """The lines of a script from one that starts so to the next that is so."""
    lines = (HERE.parent / path).read_text(encoding="utf-8").splitlines()
    start = next(i for i, line in enumerate(lines) if line.startswith(first))
    return "\n".join(lines[start:next(i for i in range(start, len(lines)) if lines[i] == last) + 1])


class UbuntusPackages(unittest.TestCase):
    def shell(self, script, where=None):
        answer = subprocess.run([bash(), "-c", script], capture_output=True, text=True, encoding="utf-8", cwd=where)
        return answer.returncode, answer.stdout, answer.stderr

    BEFORE = "one\ntwo\n{\n    f();\n    g();\n}\nfive\n"
    PATCH = "From: KDE\nSubject: once\n\n--- a/x.h\n+++ b/x.h\n@@ -1,7 +1,6 @@\n one\n two\n {\n-    f();\n     g();\n }\n five\n"

    def go_on(self, source):
        with tempfile.TemporaryDirectory() as folder:
            for name, text in (("x.h", source), ("our.patch", self.PATCH)):
                (Path(folder) / name).write_text(text, newline="\n")
            code, said, wrong = self.shell("source_package=kf6-test\n" + piece("scripts/build-patched.sh", "apply() {", "}") + "\napply our.patch", folder)
            return code, said + wrong, (Path(folder) / "x.h").read_text()

    def test_a_change_goes_on(self):
        code, _, after = self.go_on(self.BEFORE)
        self.assertEqual((code, after), (0, self.BEFORE.replace("    f();\n", "")))

    def test_a_change_that_is_there_already(self):
        there = self.BEFORE.replace("    f();\n", "")
        code, said, after = self.go_on(there)
        self.assertEqual((code, after), (0, there))
        self.assertIn("has our.patch already", said)

    def test_a_change_that_does_not_fit(self):
        other = self.BEFORE.replace("f();", "h();")
        code, said, after = self.go_on(other)
        self.assertEqual((code, after), (1, other))
        self.assertIn("does not go onto", said)

    def differing(self, have, wanted, brings):
        """Whether a bundle built against `wanted` of a package fits a machine that has `have`."""
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "build" / "kcoreaddons").mkdir(parents=True)
            (Path(folder) / "build" / "compat").write_text(f"libtest6 {wanted}\n", newline="\n")
            if brings:
                (Path(folder) / "build" / "kcoreaddons" / "libtest6.deb").write_text("")
            standins = f"""place=.; dpkg-deb() {{ echo libtest6; }}; dpkg-query() {{ printf %s '{have}'; }}
                dpkg() {{ [ "$2" != "$4" ] && [ "$(printf '%s\\n' "$2" "$4" | sort -V | head -n 1)" = "$2" ]; }}
                """
            _, said, wrong = self.shell(standins + piece("system/updater/waveos-update", "    brings=", "    }") + "\ndiffering", folder)
            self.assertEqual(wrong, "")
            return said.strip()

    def test_what_a_bundle_asks_for(self):
        _, said, _ = self.shell(piece("scripts/release-build.sh", "to_run() {", 'to_run() { grep -vE \'^$|-(dev|doc|dbgsym)$\' | sort -u; }')
                                + "\nprintf '%s\\n' libtest6-dev libtest6 '' libdevice qml6-test libtest-doc libtest6 libtest6-dbgsym | to_run")
        self.assertEqual(said.split(), ["libdevice", "libtest6", "qml6-test"])

    def test_a_library_is_brought_up_with_its_own(self):
        # A line a package: its source, its version, its name.
        machine = "test 1.1 libtest6\ntest 1.1 libtest6-dev\ntest 1.0 libtest-old\nother 1.1 libother\nours 1.1+waveos1 libours\nnewer 3 libnewer\n"
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "build").mkdir()
            (Path(folder) / "build" / "compat").write_text("libtest6 1.2\nlibours 1.2\nlibnewer 2\nlibmissing 5\nlibother 1.1\n", newline="\n")
            (Path(folder) / "machine").write_text(machine, newline="\n")
            standins = """place=.; dpkg-deb() { :; }
                dpkg() { [ "$2" != "$4" ] && [ "$(printf '%s\\n' "$2" "$4" | sort -V | head -n 1)" = "$2" ]; }
                dpkg-query() {
                    case "$2" in
                        *Status*) sed 's/^/installed /' machine ;;
                        *source*) awk -v p="$3" '$3 == p { printf "%s", $1 }' machine ;;
                        *) awk -v p="$3" '$3 == p { printf "%s", $2 }' machine ;;
                    esac
                }
                """
            _, said, wrong = self.shell(standins + piece("system/updater/waveos-update", "    brings=", "    }") + "\n"
                                        + piece("system/updater/waveos-update", "    to_bring_up() {", "    }") + "\nto_bring_up", folder)
        self.assertEqual(wrong, "")
        self.assertEqual(said.split(), ["libmissing=5", "libtest6-dev=1.2", "libtest6=1.2"])

    def test_a_bundle_fits(self):
        for have in ("6.24.0-0ubuntu1.1", "6.24.0-0ubuntu1.1+waveos1"):
            self.assertEqual(self.differing(have, "6.24.0-0ubuntu1.1", True), "")
            self.assertEqual(self.differing(have, "6.24.0-0ubuntu1.1", False), "")
        # Ours of before is held, and the bundle brings the one of now.
        self.assertEqual(self.differing("6.24.0-0ubuntu1.1+waveos1", "6.24.0-0ubuntu1.2", True), "")

    def test_a_bundle_does_not_fit(self):
        old, new = "6.24.0-0ubuntu1.1", "6.24.0-0ubuntu1.2"
        self.assertTrue(self.differing(old, new, True))                    # Ubuntu's own, older: apt brings it up first
        self.assertTrue(self.differing(old + "+waveos1", new, False))      # ours, and the bundle brings none
        for have in (new, new + "+waveos1"):                               # never back from a newer one
            self.assertTrue(self.differing(have, old, True))
        self.assertTrue(self.differing("", new, True))


class GoingBack(unittest.TestCase):
    """What waveos-update does when it puts the release before back, on a made-up computer."""

    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="waveos-back-test-"))
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)

    def write(self, path, text=""):
        path = self.root / path
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")
        path.chmod(0o755)

    def run_in(self, script):
        answer = subprocess.run([bash(), "-c", script], capture_output=True, text=True, encoding="utf-8", cwd=self.root)
        self.assertEqual(answer.stderr, "")
        return answer.returncode, answer.stdout

    def dpkg(self, installed, files, command="-i"):
        """dpkg as a release put back calls it. A package's file is named <package>_<version>."""
        self.write("bin/dpkg", '#!/bin/sh\nif [ "$1" = --compare-versions ]; then\n'
                   '[ "$2" != "$4" ] && [ "$(printf "%s\\n" "$2" "$4" | sort -V | tail -n 1)" = "$2" ]\nelse echo "dpkg $*"; fi\n')
        self.write("bin/dpkg-deb", '#!/bin/sh\nname=${2%.deb}\ncase "$3" in Package) echo "${name%%_*}" ;; Version) echo "${name#*_}" ;; esac\n')
        self.write("bin/dpkg-query", "#!/bin/sh\ncase \"$3\" in\n" + "".join(f"{p}) printf %s '{v}' ;;\n" for p, v in installed.items()) + "*) exit 1 ;;\nesac\n")
        code, said = self.run_in('PATH="$PWD/bin:$PATH"\n' + piece("system/updater/waveos-update", 'exactly="', 'exactly="sddm libkscreenlocker6 kde-config-screenlocker"') + "\n"
                                 + piece("system/updater/waveos-update", "keep_newer() {", "}") + f'\nkeep_newer "$PWD/keep"\nPATH="$PWD/keep:$PATH" dpkg {command} {" ".join(files)}')
        self.assertEqual(code, 0)
        return said, (self.root / "keep" / "kept").read_text().split()

    def test_older_packages_do_not_replace_newer(self):
        said, kept = self.dpkg({"libbreeze": "6.6.7+waveos1", "breeze": "6.6.7+waveos1"}, ["libbreeze_6.6.5+waveos1.deb", "breeze_6.6.5+waveos1.deb"])
        self.assertNotIn("dpkg -i", said)
        self.assertEqual(kept, ["libbreeze", "breeze"])

    def test_as_new_or_older_ones_are_put_back(self):
        for have in ("6.6.5+waveos1", "6.6.4+waveos1"):
            said, kept = self.dpkg({"breeze": have}, ["breeze_6.6.5+waveos1.deb"])
            self.assertEqual((said, kept), ("dpkg -i breeze_6.6.5+waveos1.deb\n", []))

    def test_the_login_and_lock_screens_are_the_releases_own(self):
        for files in (["sddm_0.21.deb"], ["libkscreenlocker6_6.6.5.deb", "kde-config-screenlocker_6.6.5.deb"]):
            said, kept = self.dpkg({f.split("_")[0]: "99" for f in files}, files)
            self.assertEqual((said, kept), ("dpkg -i " + " ".join(files) + "\n", []))

    def test_all_else_goes_to_dpkg(self):
        self.assertEqual(self.dpkg({}, ["x"], "--audit")[0], "dpkg --audit x\n")

    def unmet(self, said, code):
        self.write("bin/apt-get", "#!/bin/sh\ncat <<'SAID'\n" + said + f"\nSAID\nexit {code}\n")
        code, said = self.run_in('PATH="$PWD/bin:$PATH"\n' + piece("system/updater/waveos-update", "unmet() {", "}") + "\nunmet")
        return said.splitlines() if code == 0 else "could not be checked"

    def test_what_packages_lack_is_told(self):
        self.assertEqual(self.unmet("Reading package lists...", 0), [])
        self.assertEqual(self.unmet("""Reading package lists...
You might want to run 'apt --fix-broken install' to correct these.
The following packages have unmet dependencies:
 plasma-workspace : Depends: libkscreenlocker6 (>= 4:6.6.7) but 6.6.5+waveos1 is installed
                    Depends: other (= 2) but 1 is installed
 kwin-common : PreDepends: thing""", 100),
                         ["kwin-common PreDepends: thing", "plasma-workspace Depends: libkscreenlocker6 (>= 4:6.6.7) but 6.6.5+waveos1 is installed",
                          "plasma-workspace Depends: other (= 2) but 1 is installed"])
        for said in ("", "E: Could not get lock /var/lib/dpkg/lock-frontend"):
            self.assertEqual(self.unmet(said, 100), "could not be checked")

    def whole(self, problems, kept):
        self.write("old/source/updater/waveos-health", "".join(f"echo '{p}'\n" for p in problems) + f"exit {int(bool(problems))}\n")
        self.write("kept", "".join(k + "\n" for k in kept))
        return self.run_in("log=log\n" + piece("system/updater/waveos-update", "whole_but_kept() {", "}") + "\nwhole_but_kept old kept")[0] == 0

    def test_silent_health_failure_is_not_recovery(self):
        self.write("old/source/updater/waveos-health", "exit 1\n")
        self.write("kept")
        script = piece("system/updater/waveos-update", "whole_but_kept() {", "}")
        self.assertNotEqual(self.run_in("log=log\n" + script + "\nwhole_but_kept old kept")[0], 0)

    @unittest.skipIf(os.name == "nt", "requires Unix symlinks")
    def test_failed_install_restores_previous_release(self):
        # The new bundle uses the registry. The one it falls back to predates it.
        self.write("old/complete")
        self.write("old/source/install.sh", 'STAGES="one two"\necho A > "$state"\n')
        self.write("old/source/updater/waveos-health", 'grep -qx A "$state"\n')
        self.write("new/source/core/components.tsv", "calculator\tapps/calculator\n")
        self.write("new/source/install.sh", 'if [ "$1" = --list-stages ]; then echo calculator; exit; fi\necho B > "$state"\nexit 1\n')
        self.write("owner", "exit 0\n")
        (self.root / "previous").symlink_to("old", target_is_directory=True)
        updater = "system/updater/waveos-update"
        functions = "\n".join(piece(updater, name + "() {", "}") for name in
                              ("install_release", "whole_but_kept", "put_back"))
        code, _ = self.run_in(functions + r"""
set -eu
export state="$PWD/state"
before=$PWD/previous
current=$PWD/current
work=$PWD/work
log=$PWD/log
own_releases="sh $PWD/owner"
note() { :; }
say() { :; }
counted() { :; }
sleep() { command sleep 0.01; }
unmet() { :; }
keep_newer() { mkdir -p "$1"; : > "$1/kept"; }
if install_release "$PWD/new" built; then exit 1; fi
grep -qx B "$state"
put_back
grep -qx A "$state"
[ "$(readlink -f "$current")" = "$PWD/old" ]
[ ! -L "$before" ]
""")
        self.assertEqual(code, 0)

    def test_whole_but_for_what_was_kept(self):
        newer = "breeze is at 6.6.7+waveos1 , not 6.6.5+waveos1"
        self.assertTrue(self.whole([], []))
        self.assertTrue(self.whole([newer], ["breeze"]))
        self.assertFalse(self.whole([newer], []))
        self.assertFalse(self.whole([newer, "missing: /usr/bin/waveos-shell"], ["breeze"]))


def load_tests(loader, tests, pattern):
    """The tests in files of their own beside this one, too."""
    for path in sorted(HERE.glob("test_*.py")):
        if path.name != "test_release.py":
            tests.addTests(loader.loadTestsFromModule(load(path.name)))
    return tests


if __name__ == "__main__":
    unittest.main()
