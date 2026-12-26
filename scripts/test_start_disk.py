"""Tests the mending of the answer that says which disk the start-up program is written to
(system/start-disk), on made-up computers: nothing real is read, and what would write to a disk
is not there to be called. test_release.py runs them."""
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_ownership import bash

SCRIPT = Path(__file__).resolve().parent.parent / "system/start-disk/install.sh"
BUILDERS = "/disk/by-id/ata-VBOX_HARDDISK_VB7f790c00-864a0c71"
STANDINS = {
    # Answers and the flag of having been seen, a file each, as debconf-communicate says them.
    "debconf-communicate": """[ ! -e locked ] || { echo "config.dat is locked by another process" >&2; exit 1; }
while read -r command question rest; do
    name=answers/$(echo "$question" | tr / _)
    [ -e "$name" ] || { echo "10 $question doesn't exist"; continue; }
    case "$command" in
        GET) echo "0 $(cat "$name")" ;;
        SET) echo "$rest" > "$name"; echo "0 value set" ;;
        FSET) echo "${rest#seen }" > "$name.seen"; echo "0 ${rest#seen }" ;;
    esac
done""",
    "findmnt": "cat boot-is-on",
    "lsblk": 'case "$1" in *s*o*) cat under-boot ;; *) cat disks ;; esac',
    "readlink": 'cat "$2"',
    "timeout": 'shift; exec "$@"',
    **{name: "echo $0 >> called" for name in ("grub-install", "grub-mkconfig", "update-grub", "dpkg", "dpkg-reconfigure", "dd", "apt-get")},
}


class StartDisk(unittest.TestCase):
    def computer(self, answer, disks, boot=("sda",), uefi=False, by_id=True):
        """disks: a name each, with what its first sector holds; boot: the disks /boot is on."""
        self.top = Path(tempfile.mkdtemp(prefix="waveos-disk-test-"))
        self.addCleanup(shutil.rmtree, self.top, ignore_errors=True)
        for folder in ("bin", "answers", "dev/disk/by-id"):
            (self.top / folder).mkdir(parents=True)
        for name, does in STANDINS.items():
            self.write(f"bin/{name}", f"#!/bin/sh\n{does}\n")
            (self.top / "bin" / name).chmod(0o755)
        self.dev = subprocess.run([bash(), "-c", "pwd"], cwd=self.top, capture_output=True, text=True).stdout.strip() + "/dev"
        self.write("answers/grub-pc_install_devices", answer.replace("/dev/", self.dev + "/") + "\n")
        self.write("answers/grub-pc_install_devices_empty", "\n")
        for name, sector in disks.items():
            self.write(f"dev/{name}", sector)
            if by_id:
                self.write(f"dev/disk/by-id/ata-{name}-serial", f"{self.dev}/{name}")
                self.write(f"dev/disk/by-id/wwn-{name}", f"{self.dev}/{name}")
                self.write(f"dev/disk/by-id/ata-{name}-serial-part1", f"{self.dev}/{name}1")
        self.write("disks", "".join(f"{name} disk 64000000000\n" for name in disks) + "sr0 rom 1073741824\nloop0 loop 4096\nsdz disk 0\n")
        self.write("boot-is-on", f"{self.dev}/{boot[0]}2\n" if boot else "")
        self.write("under-boot", f"{(boot or ['x'])[0]}2 part\n" + "".join(f"{name} disk\n" for name in boot))
        if uefi:
            (self.top / "efi").mkdir()

    def write(self, name, text):
        (self.top / name).write_text(text, encoding="utf-8", newline="\n")

    def mend(self):
        before = {p.name: p.read_bytes() for p in (self.top / "dev").iterdir() if p.is_file()}
        text = SCRIPT.read_text(encoding="utf-8").replace("/sys/firmware/efi", "$PWD/efi").replace("/dev/", "$DEV/").replace(">$DEV/null", ">/dev/null").replace("> $DEV/null", "> /dev/null")
        self.write("install.sh", text)
        answer = subprocess.run([bash(), "-c", f'PATH="$PWD/bin:$PATH"; DEV="{self.dev}"; export PATH DEV; sh ./install.sh'],
                                cwd=self.top, capture_output=True, text=True, encoding="utf-8")
        # Whatever happens: the update goes on, no disk is written to, and nothing that would is run.
        self.assertEqual(answer.returncode, 0, answer.stderr)
        self.assertEqual({p.name: p.read_bytes() for p in (self.top / "dev").iterdir() if p.is_file()}, before)
        self.assertFalse((self.top / "called").exists())
        self.said = answer.stdout + answer.stderr
        return self.answer("grub-pc_install_devices")

    def answer(self, name):
        path = self.top / "answers" / name
        return path.read_text().strip().replace(self.dev + "/", "/dev/") if path.exists() else None

    OURS = "/dev" + BUILDERS
    GRUB = "\x63\x90 GRUB \x00Geom\x00Hard Disk"

    def test_uefi(self):
        self.computer(self.OURS, {"sda": "x"}, uefi=True)
        self.assertEqual(self.mend(), "")
        self.assertEqual(self.answer("grub-pc_install_devices_empty"), "true")
        self.assertEqual((self.answer("grub-pc_install_devices.seen"), self.answer("grub-pc_install_devices_empty.seen")), ("true", "true"))
        # Once is enough.
        self.assertEqual((self.mend(), self.said), ("", ""))

    def test_old_bios(self):
        self.computer(self.OURS, {"sda": self.GRUB, "sdb": "x"})
        self.assertEqual(self.mend(), "/dev/disk/by-id/ata-sda-serial")
        self.assertEqual(self.answer("grub-pc_install_devices.seen"), "true")
        self.assertEqual(self.answer("grub-pc_install_devices_empty"), "")

    def test_not_certain(self):
        for name, how in {"two with it": dict(disks={"sda": self.GRUB, "sdb": self.GRUB}), "none with it": dict(disks={"sda": "x"}),
                          "on the other": dict(disks={"sda": "x", "sdb": self.GRUB}), "boot on two": dict(disks={"sda": self.GRUB, "sdb": "x"}, boot=("sda", "sdb")),
                          "no lasting name": dict(disks={"sda": self.GRUB}, by_id=False), "boot not found": dict(disks={"sda": self.GRUB}, boot=())}.items():
            with self.subTest(name=name):
                self.computer(self.OURS, **how)
                self.assertEqual(self.mend(), self.OURS)
                self.assertIn("left as it is", self.said)

    def test_a_disk_that_cannot_be_read(self):
        self.computer(self.OURS, {"sda": self.GRUB, "sdb": "x"})
        (self.top / "dev/sdb").unlink()
        self.assertEqual(self.mend(), self.OURS)
        self.assertIn("left as it is", self.said)

    def test_the_build_machine_itself(self):
        for uefi in (False, True):
            self.computer(self.OURS, {"sda": self.GRUB}, uefi=uefi)
            self.write("dev" + BUILDERS, f"{self.dev}/sda")
            self.assertEqual((self.mend(), self.said), (self.OURS, ""))

    def test_any_other_answer_is_left(self):
        for answer in ("", "/dev/sda", "/dev/disk/by-id/ata-VBOX_HARDDISK_VB7f790c00-864a0c72", self.OURS + "-part1", self.OURS + ", /dev/sdb"):
            for uefi in (False, True):
                with self.subTest(answer=answer, uefi=uefi):
                    self.computer(answer, {"sda": self.GRUB}, uefi=uefi)
                    self.assertEqual((self.mend(), self.said), (answer, ""))

    def test_nothing_to_ask(self):
        self.computer(self.OURS, {"sda": self.GRUB})
        (self.top / "answers/grub-pc_install_devices").unlink()
        self.assertEqual((self.mend(), self.said), (None, ""))
        self.computer(self.OURS, {"sda": self.GRUB})
        self.write("locked", "")
        self.assertEqual(self.mend(), self.OURS)

    def test_an_answer_that_is_not_taken(self):
        self.computer(self.OURS, {"sda": "x"}, uefi=True)
        (self.top / "answers/grub-pc_install_devices_empty").unlink()
        self.assertEqual(self.mend(), self.OURS)
        self.assertIn("left as it is", self.said)

    def test_an_update_does_it(self):
        self.assertIn('sh "$repo/system/start-disk/install.sh" || true', (SCRIPT.parents[2] / "install.sh").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
