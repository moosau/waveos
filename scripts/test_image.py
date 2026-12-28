"""Tests what keeps private things out of the disc image (iso/), on a made-up copy of a system,
with no VM. test_release.py runs them."""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
LOOKED = "looked everywhere"


def bash():
    if os.name != "nt":
        return shutil.which("bash")
    root = Path(subprocess.run(["git", "--exec-path"], capture_output=True, text=True, check=True).stdout.strip())
    return str(next(p / "bin" / "bash.exe" for p in root.parents if (p / "bin" / "bash.exe").exists()))


class Copy(unittest.TestCase):
    """A made-up copy with nothing private in it. What dpkg brought is what is listed in "owned"."""

    def setUp(self):
        self.top = Path(tempfile.mkdtemp(prefix="waveos-image-test-"))
        self.addCleanup(shutil.rmtree, self.top, ignore_errors=True)
        self.root = self.top / "root"
        self.owned = ["etc/sudoers", "etc/sudoers.d/README"]
        self.write("etc/passwd", "root:x:0:0::/root:/bin/bash\nnobody:x:65534:65534::/:/bin/false\n")
        self.write("etc/shadow", "root:*:1::::::\nnobody:!:1::::::\n")
        for name in ("etc/group", "etc/gshadow"):
            self.write(name, "root:x:0:\n")
        self.write("etc/sudoers", "root ALL=(ALL:ALL) ALL\n")
        self.sudoers = hashlib.md5((self.root / "etc/sudoers").read_bytes()).hexdigest()
        self.write("etc/sudoers.d/README", "# NOPASSWD is in this comment\n")
        self.write("var/lib/dpkg/status", "Package: x\n")
        self.write("etc/machine-id", "")
        self.write("home/.directory", "")

    def write(self, name, text="x\n"):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")

    def bash(self, script, **more):
        """With stand-ins for what needs root: chroot answers only what dpkg brought."""
        bin_ = self.top / "bin"
        bin_.mkdir(exist_ok=True)
        (bin_ / "chroot").write_text('#!/bin/sh\nshift\ncase "$1 $2" in\n"dpkg -S") grep -qxF "${3#/}" "$OWNED" && echo "brought: ${3}" ;;\n"dpkg-query -W") printf "%s\\n" " /etc/sudoers.d/README 0" " /etc/sudoers SUDOERS" ;;\n*) echo "chroot $*" >&2; exit 9 ;;\nesac\n'.replace("SUDOERS", self.sudoers), newline="\n")
        (bin_ / "chroot").chmod(0o755)
        (self.top / "owned").write_text("\n".join(self.owned) + "\n", newline="\n")
        return subprocess.run([bash(), "-c", 'PATH="$PWD/bin:$PATH"; OWNED=$PWD/owned; export PATH OWNED\n' + script],
                              capture_output=True, text=True, encoding="utf-8", cwd=self.top, **more)

    def look(self, before="", change=None, accounts="mia"):
        if change is None:
            # The copy is made by whoever runs this, and its files carry their number. On a real
            # computer that number could be an account's; here the account's is made up (below).
            me = int(self.bash("id -u").stdout)
            change = lambda text: text.replace("-uid +999 -uid -60000", f"-uid +999 -uid -60000 ! -uid {me}")
        (self.top / "leftovers.sh").write_text(change((REPO / "distribution/iso/leftovers.sh").read_text(encoding="utf-8")), encoding="utf-8", newline="\n")
        return self.bash(f'{before}\nsh leftovers.sh "$PWD/root" "{REPO.as_posix()}" {accounts}')

    def found(self, **how):
        answer = self.look(**how)
        lines = answer.stdout.splitlines()
        self.assertEqual((answer.returncode, answer.stderr, lines[-1:]), (0, "", [LOOKED]), answer.stdout)
        return lines[:-1]


class Leftovers(Copy):
    def test_nothing(self):
        self.assertEqual(self.found(), [])

    def one(self, name, text="x\n", said=None):
        with self.subTest(name=name):
            path = self.root / name
            before = path.read_bytes() if path.exists() else None
            self.write(name, text)
            self.assertIn(said or name, self.found())
            path.unlink() if before is None else path.write_bytes(before)

    def test_each_is_found(self):
        self.one("etc/passwd", "root:x:0:0:::\nmia:x:1000:1000:::\n", "etc/passwd: an account that logs in")
        self.one("etc/shadow", "root:$6$abc$def:1::::::\n", "etc/shadow: an account with a password, or with none asked")
        self.one("etc/shadow", "root::1::::::\n", "etc/shadow: an account with a password, or with none asked")
        for name in ("etc/shadow-", "etc/sudoers.d/mia", "root/.ssh/config", "var/lib/systemd/coredump/core.x", "etc/ssh/ssh_host_rsa_key",
                     "etc/machine-id", "var/lib/snapd/device/private-keys-v1/k", "etc/NetworkManager/system-connections/home",
                     "opt/x/authorized_keys", "var/x/.bash_history", "srv/id_rsa", "var/lib/plocate/plocate.db"):
            self.one(name)
        self.one("etc/group", "sudo:x:27:mia\n")
        self.one("etc/sudoers", "%sudo ALL=(ALL) NOPASSWD: ALL\n")

    def test_pictures_of_accounts(self):
        self.owned.append("usr/share/sddm/faces/.face.icon")
        self.write("usr/share/sddm/faces/.face.icon")
        self.assertEqual(self.found(), [])
        self.one("usr/share/sddm/faces/mia.face.icon")

    def test_sign_ins_printers_and_the_like(self):
        for name in ("var/lib/snapd/snapshots/1_x.zip", "var/cache/waveos/update/header", "etc/cups/printers.conf", "etc/cups/printers.conf.O", "etc/cups/ppd/Office.ppd",
                     "etc/cups/ssl/host.key", "etc/apt/auth.conf", "etc/apt/auth.conf.d/90ubuntu-advantage", "var/lib/ubuntu-advantage/private/machine-token.json",
                     "var/backups/shadow.bak", "srv/share/letter", "etc/sddm.conf.d/95-waveos-autologin.conf"):
            self.one(name)
        self.one("etc/iscsi/initiatorname.iscsi", "InitiatorName=iqn.2004-10.com.ubuntu:01:abc\n")
        self.write("etc/iscsi/initiatorname.iscsi", "GenerateName=yes\n")
        login = (REPO / "system/login/sddm/login.conf").read_text(encoding="utf-8")
        self.one("etc/sddm/login.conf", login + "\n[LoginScreen]\nmessage = Call Mia\n")
        self.write("etc/sddm/login.conf", login)
        clean = {"last-id": 2, "users": None, "device": {"brand": "generic", "model": "generic-classic"}}
        for secret in ({"users": [{"id": 1}]}, {"macaroon-key": "eA=="}, {"device": {"serial": "1"}}, {"device": {"key-id": "k"}}):
            self.one("var/lib/snapd/state.json", json.dumps({"data": {"auth": clean | secret}}))
        self.write("var/lib/snapd/state.json", json.dumps({"data": {"auth": clean}}))
        self.assertEqual(self.found(), [])
        self.write("var/lib/snapd/state.json", "{")
        self.failed(self.look())

    def test_the_stores_state_is_cleaned(self):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        script = text[text.index("import json, os, sys"):]
        path = self.root / "state.json"
        path.write_text(json.dumps({"data": {"auth": {"users": [1], "macaroon-key": "k", "device": {"brand": "b", "serial": "s", "key-id": "i", "session-macaroon": "m"}}, "snaps": {"a": 1}}}))
        subprocess.run([sys.executable, "-", str(path)], input=script[:script.index("\nEOF")], text=True, check=True)
        self.assertEqual(json.loads(path.read_text()), {"data": {"auth": {"device": {"brand": "b"}}, "snaps": {"a": 1}}})

    PLAIN = "# Let NetworkManager manage all devices\nnetwork:\n  version: 2\n  renderer: NetworkManager\n"
    PRIVATE = {
        "vpn": PLAIN + "  tunnels:\n    wg0:\n      mode: wireguard\n      key: SECRET\n",
        "wifi": PLAIN + "  wifis:\n    w: {access-points: {Home: {password: SECRET}}}\n",
        "modem": PLAIN + "  modems:\n    m: {pin: 1}\n",
        "passthrough": PLAIN + "  nm-devices:\n    NM-1:\n      networkmanager:\n        passthrough:\n          vpn.data: SECRET\n",
    }

    def test_networks(self):
        self.write("etc/netplan/01-network-manager-all.yaml", self.PLAIN)
        self.assertEqual(self.found(), [])
        for name, text in self.PRIVATE.items():
            self.one(f"etc/netplan/90-NM-{name}.yaml", text)
        self.one("etc/wireguard/wg0.conf")

    def test_networks_are_taken_out(self):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        loop = text[text.index('for plan in "$root"/etc/netplan/*.yaml'):]
        self.write("etc/netplan/01-network-manager-all.yaml", self.PLAIN)
        for name, plan in self.PRIVATE.items():
            self.write(f"etc/netplan/90-NM-{name}.yaml", plan)
        self.write("etc/netplan/00-installer-config.yaml", "network:\n  version: 2\n  ethernets: {}\n")
        answer = self.bash("set -eu; root=$PWD/root\n" + loop[:loop.index("\ndone\n") + 6])
        self.assertEqual((answer.returncode, answer.stderr), (0, ""))
        self.assertEqual([p.name for p in (self.root / "etc/netplan").iterdir()], ["01-network-manager-all.yaml"])

    def test_keys_by_what_is_in_them(self):
        for kind in ("PRIVATE KEY", "RSA PRIVATE KEY", "OPENSSH PRIVATE KEY", "ENCRYPTED PRIVATE KEY", "OpenVPN Static key V1"):
            self.one("opt/thing/plain-name", f"-----BEGIN {kind}-----\nSECRET\n")
        self.owned.append("etc/thing/example.pem")
        # In two pieces: this file is in the image too, where the look must not stop at it.
        self.write("etc/thing/example.pem", "-----BEGIN " + "PRIVATE KEY-----\n")
        self.write("etc/thing/cert.pem", "-----BEGIN CERTIFICATE-----\n")
        self.assertEqual(self.found(), [])

    def test_sddm_rule_requires_exact_contents(self):
        policy = "etc/polkit-1/rules.d/50-waveos-face.rules"
        ours = (REPO / "system/login/sddm/50-waveos-face.rules").read_text(encoding="utf-8")
        self.write(policy, ours)
        self.assertEqual(self.found(), [])
        self.one(policy, ours + "// modified\n")

    def test_who_may_do_what(self):
        ours = (REPO / "system/updater/50-waveos-update.rules").read_text(encoding="utf-8")
        self.write("etc/polkit-1/rules.d/50-waveos-update.rules", ours)
        self.owned.append("usr/share/polkit-1/rules.d/50-default.rules")
        self.write("usr/share/polkit-1/rules.d/50-default.rules")
        self.assertEqual(self.found(), [])
        self.one("etc/polkit-1/rules.d/50-waveos-update.rules", ours + "// and more\n")
        self.one("etc/polkit-1/rules.d/10-mine.rules")
        self.one("etc/sudoers", "Defaults !authenticate\nroot ALL=(ALL:ALL) ALL\n")

    def test_whose_files_they_are(self):
        # Numbers of accounts cannot be made up everywhere: whoever runs this has one of theirs here.
        name = "var/lib/waveos/bundles/1.0/source/install.sh"
        self.write(name)
        me = int(self.bash("id -u").stdout)
        if me == 0:
            # Root has no account's number; a copy's file has one, and root can give it one.
            os.chown(self.root / name, 4242, 4242)
            said = self.look().stdout
        else:
            said = self.look(change=lambda text: text.replace("-uid +999 -uid -60000", f"-uid +{me - 1} -uid -{me + 1}")).stdout
        self.assertIn(name, said)

    def test_the_kept_releases_are_made_roots(self):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        self.assertLess(text.index('chown -Rh root:root "$root/var/lib/waveos/bundles"'), text.index('sh "$here/leftovers.sh"'))

    def test_answers_that_name_a_disk(self):
        answers = "Name: grub-efi/install_devices\nTemplate: x\nValue: %s\nOwners: x\n"
        self.write("var/cache/debconf/config.dat", answers % "")
        self.assertEqual(self.found(), [])
        self.one("var/cache/debconf/config.dat", answers % "/dev/disk/by-id/ata-VBOX_HARDDISK-part1")

    def test_the_start_up_program_forgets_this_machines_disks_first(self):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        self.assertLess(text.index("\nforget_disks\n"), text.index("in_copy apt-get install -y $LIVE_PACKAGES"))
        self.assertGreater(text.rindex("\nforget_disks\n"), text.index("== the installer's step"))
        function = text[text.index("forget_disks() {"):]
        script = function[:function.index("\n}\n") + 3]
        ask = 'in_copy() { shift; cat; exit %d; }\n'
        answer = self.bash("set -eu\nin_copy() { cat; return 10; }\n" + script + "forget_disks")
        self.assertEqual(answer.returncode, 0, answer.stderr)
        self.assertIn("RESET grub-efi/install_devices\n", answer.stdout)
        self.assertIn("RESET grub-pc/install_devices\n", answer.stdout)
        self.assertNotEqual(self.bash("set -eu\nin_copy() { return 127; }\n" + script + "forget_disks").returncode, 0)

    def test_what_is_in_them_is_not_said(self):
        self.write("etc/shadow", "root:$6$SECRET:1::::::\n")
        self.write("root/.ssh/id_rsa", "SECRET\n")
        answer = self.look()
        self.assertNotIn("SECRET", answer.stdout + answer.stderr)

    def failed(self, answer):
        self.assertNotEqual(answer.returncode, 0, answer.stdout)
        self.assertNotIn(LOOKED, answer.stdout)

    def test_a_missing_file_is_no_clean_copy(self):
        for name in ("etc/passwd", "etc/shadow", "etc/sudoers", "var/lib/dpkg/status"):
            with self.subTest(name=name):
                kept = (self.root / name).read_bytes()
                (self.root / name).unlink()
                self.failed(self.look())
                (self.root / name).write_bytes(kept)

    def test_no_copy_at_all(self):
        shutil.rmtree(self.root)
        self.failed(self.look())

    def test_a_tool_that_fails(self):
        for tool in ("awk", "find", "grep"):
            with self.subTest(tool=tool):
                self.failed(self.look(before=f'printf "#!/bin/sh\\nexit 2\\n" > bin/{tool}; chmod 755 bin/{tool}'))
                (self.top / "bin" / tool).unlink()


class Stops(Copy):
    """What iso/build.sh makes of what leftovers.sh says."""

    def judge(self, said):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        part = text[text.index("# Looks, and goes on only"):text.index('echo "== packing the system"')]
        (self.top / "iso").mkdir(exist_ok=True)
        (self.top / "iso/leftovers.sh").write_text(said, newline="\n")
        return self.bash('set -eu; here=$PWD/iso; root=$PWD/root; accounts=mia\n' + part + '\necho packed')

    def test_goes_on(self):
        answer = self.judge(f"echo '{LOOKED}'")
        self.assertEqual((answer.returncode, answer.stdout), (0, "packed\n"), answer.stderr)

    def test_stops(self):
        for said in ("exit 0", "exit 1", f"echo etc/shadow-; echo '{LOOKED}'", f"echo '{LOOKED}'; exit 1", "echo etc/shadow-", f"echo '{LOOKED}'; echo x", "kill -9 $$"):
            with self.subTest(said=said):
                answer = self.judge(said)
                self.assertNotEqual(answer.returncode, 0)
                self.assertNotIn("packed\n", answer.stdout)
                self.assertIn("not packed", answer.stderr)


class SharedKey(Copy):
    """The key every computer installed from an image up to 0.9.87 has: replaced once, by an update."""

    def update(self, key, make="echo new > \"$SSL/private/ssl-cert-snakeoil.key\"; echo new > \"$SSL/certs/ssl-cert-snakeoil.pem\""):
        ssl = self.top / "ssl"
        shutil.rmtree(ssl, ignore_errors=True)
        for name, text in (("private/ssl-cert-snakeoil.key", key), ("certs/ssl-cert-snakeoil.pem", "old")):
            (ssl / name).parent.mkdir(parents=True, exist_ok=True)
            if text is not None:
                (ssl / name).write_text(text, newline="\n")
        known = hashlib.sha256(b"the image's").hexdigest()
        script = (REPO / "system/own-key/install.sh").read_text(encoding="utf-8")
        self.assertRegex(script, r'IMAGES="[0-9a-f]{64} [0-9a-f]{64}"')
        script = re.sub(r'IMAGES="[^"]*"', f'IMAGES="{"0" * 64} {known}"', script).replace("/etc/ssl", "$SSL").replace("/usr/sbin/make-ssl-cert", "$PWD/make")
        (self.top / "install.sh").write_text(script, newline="\n")
        (self.top / "make").write_text(f"#!/bin/sh\n{make}\n", newline="\n")
        (self.top / "make").chmod(0o755)
        answer = self.bash("export SSL=$PWD/ssl; sh ./install.sh")
        self.assertEqual(answer.returncode, 0, answer.stderr)
        path = ssl / "private/ssl-cert-snakeoil.key"
        return path.read_text().strip() if path.exists() else None

    def test_the_images_own_is_replaced(self):
        self.assertEqual(self.update("the image's"), "new")

    def test_any_other_is_left(self):
        self.assertEqual(self.update("mine"), "mine")
        self.assertIsNone(self.update(None))

    def test_one_that_could_not_be_made_is_made_at_the_next_start(self):
        # Which ssl-cert.service does when there is none.
        self.assertIsNone(self.update("the image's", make="exit 1"))

    def test_an_image_has_none(self):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        self.assertNotIn("generate-default-snakeoil", text)
        self.assertLess(text.index('rm -f "$root/etc/ssl/private/ssl-cert-snakeoil.key"'), text.index('sh "$here/leftovers.sh"'))


@unittest.skipUnless(os.name == "posix", "image builder runs on Linux")
class ImageInputs(Copy):
    def test_lock_detects_repository_tool_and_time_drift(self):
        root = self.root
        self.write("var/lib/apt/lists/archive_InRelease")
        self.write("var/lib/apt/lists/archive_Packages.lz4")
        self.write("etc/apt/sources.list.d/ubuntu.sources")
        tools = self.top / "tools"
        tools.mkdir()
        for name in ("mksquashfs", "rsync"):
            (tools / name).write_text("tool")
            (tools / name).chmod(0o755)
        script = REPO / "distribution/iso/inputs.sh"

        def capture(epoch="1234567890"):
            env = dict(os.environ, SOURCE_DATE_EPOCH=epoch, PATH=f"{tools}:/usr/bin:/bin")
            return subprocess.run(["sh", str(script), str(root)], env=env, capture_output=True)

        first = capture()
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(first.stdout, capture().stdout)
        self.assertNotEqual(first.stdout, capture("1234567891").stdout)
        self.assertNotEqual(capture("-1").returncode, 0)
        for path in [tools / "rsync", root / "etc/apt/sources.list.d/ubuntu.sources",
                     root / "var/lib/apt/lists/archive_Packages.lz4", root / "var/lib/dpkg/status"]:
            original = path.read_bytes()
            path.write_bytes(b"changed")
            self.assertNotEqual(first.stdout, capture().stdout)
            path.write_bytes(original)
        (root / "var/lib/apt/lists/archive_InRelease").unlink()
        self.assertNotEqual(capture().returncode, 0)


class WorkFolder(Copy):
    """That the build starts from nothing, and takes nothing away that is not its own."""

    def build(self, script, mounts=""):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        functions = text[text.index("# Whether nothing is mounted in"):text.index("# Its own folder, empty")]
        start = text[text.index("# Its own folder, empty"):text.index("# The copy needs the kernel's own")]
        (self.top / "mounts").write_text("".join(f"30 1 0:5 / {m} rw - x x rw\n" for m in mounts.split()), newline="\n")
        return self.bash(f"set -eu; work=$PWD/work\n{functions}\nMOUNTS=$PWD/mounts\nstart() {{\n{start}\n}}\n{script}")

    def test_a_new_one(self):
        answer = self.build("start; ls -A work")
        self.assertEqual((answer.returncode, answer.stdout), (0, ".waveos-iso\n"), answer.stderr)

    def test_one_of_an_earlier_build_is_emptied(self):
        answer = self.build("mkdir -p work/root/etc; touch work/.waveos-iso work/root/etc/shadow-; start; ls -A work")
        self.assertEqual((answer.returncode, answer.stdout), (0, ".waveos-iso\n"), answer.stderr)

    def test_someone_elses_is_left(self):
        answer = self.build("mkdir work; touch work/letter; (start) && echo went on; ls -A work")
        self.assertEqual(answer.stdout, "letter\n")

    def test_nothing_is_removed_while_something_is_mounted(self):
        here = self.bash("pwd -P").stdout.strip()
        make = "mkdir -p work/root/dev; touch work/.waveos-iso work/root/dev/disk; "
        for where in (f"{here}/work/root/dev", f"{here}/work"):
            answer = self.build(make + "(start) && echo went on; ls work/root/dev", mounts=where)
            self.assertEqual(answer.stdout, "disk\n", answer.stderr)
        # One beside it, whose name only begins the same, is not in it.
        self.assertEqual(self.build(make + "start; ls -A work", mounts=f"{here}/work-other").stdout, ".waveos-iso\n")
        # Where what is mounted cannot be told, nothing is removed either.
        answer = self.build(make + "MOUNTS=$PWD/none; (start) && echo went on; ls work/root/dev")
        self.assertEqual(answer.stdout, "disk\n")

    def test_every_removal_stays_on_its_disk(self):
        text = (REPO / "distribution/iso/build.sh").read_text(encoding="utf-8")
        for line in text.splitlines():
            if "rm -rf" in line and ('"$layer"' in line or '"$work"' in line or line.rstrip().endswith('"$root"')):
                self.fail(line)


if __name__ == "__main__":
    unittest.main()
