#!/usr/bin/env python3
"""Says which programs of WaveOS crashed since the computer started. Run as root in the VM,
by scripts/release.sh once its tests are done:

    sudo python3 scripts/boot-crashes.py <boot id>

Goes by the id each start of the computer has, never by the time: the tests set the clock
back. It reads what systemd-coredump wrote down of each crash (system/crash-reports has every
one kept), and, for a crash it missed, what systemd says of a service's end and what the
shell's keeper says of the shell's. A program told to quit, as a test does, is none of these:
only a signal a program brings on itself counts.

Exits 0 when nothing crashed, 1 when something of WaveOS's did (or the computer started again
by itself), 2 when it could not tell. Other programs that crashed are named, and do not count.

    --journal <file>    reads a file of journalctl's JSON in place of this computer's
"""
import argparse
import json
import re
import subprocess
import sys
import time
from pathlib import Path

COREDUMP = "fc2e22bc6ee647b6b90729ab34a250b1"
SERVICE_ENDED = "98e322203f7a4ed290d09fe03c09fe15"
KEEPER = "waveos-shell-keeper"
# WaveOS's own programs, the window manager and what X11 programs draw on, Plasma, the login and
# lock screens, what keeps the passwords, and Terminal.
OURS = re.compile(r"waveos|^(kwin|plasma|startplasma|sddm|kscreenlocker|ksmserver|ksplash|kded|krunner|"
                  r"org_kde_powerdevil|xdg-desktop-portal-kde|polkit-kde|kactivitymanager|"
                  r"Xwayland|ksecretd|kwalletd|gnome-keyring|systemsettings)|^(org\.kde\.)?konsole")
# What of WaveOS's other programs load: the controls (widgets/breeze), the alerts
# (widgets/kwidgetsaddons), and the plugins that have its name.
OUR_PARTS = re.compile(r"waveos|^(lib)?breeze(common)?\d*\.so|^libKF6WidgetsAddons\.so")
# Whose fault a crash is not by itself: what everything calls. A bad argument crashes there.
CARRIERS = re.compile(r"^(ld-linux|linux-vdso|n/a|lib(c|m|dl|pthread|stdc\+\+|gcc_s|asan|Qt[56]\w*|KF[56]\w*|glib-2\.0|gobject-2\.0|gio-2\.0"
                      r"|wayland-\w+|xcb\S*|X11|EGL\w*|GL\w*|gallium\S*|harfbuzz|freetype|fontconfig)[.-])")
# The signals of a program that went wrong itself. Not those others send to end one (HUP, INT,
# KILL, TERM), nor QUIT, which is a person's.
CRASHED = {4: "SIGILL", 5: "SIGTRAP", 6: "SIGABRT", 7: "SIGBUS", 8: "SIGFPE", 11: "SIGSEGV", 31: "SIGSYS"}

# The kernel has spoken by then, in microseconds since the computer started.
FIRST_WORDS = 30_000_000


class CannotTell(Exception):
    pass


def text(value):
    # The journal gives what is not plain text as a list of bytes.
    if isinstance(value, list):
        return bytes(b for b in value if isinstance(b, int)).decode("utf-8", "replace")
    return value or ""


def journal(boot):
    def ask(*what):
        answer = subprocess.run(["journalctl", "--quiet", "--no-pager", "--all", "-o", "json", *what],
                                capture_output=True, text=True, errors="replace")
        if answer.returncode:
            raise CannotTell(answer.stderr.strip() or "the journal could not be read")
        return answer.stdout.splitlines()

    here = f"_BOOT_ID={boot}"
    subprocess.run(["journalctl", "--sync"], check=False)
    if not ask("-n", "1", here):
        raise CannotTell("the journal has nothing of this start of the computer")
    # Each time the clock is set back the journal begins new files, and it keeps a hundred: after
    # some runs of the screenshots the first of this start are gone, and a crash with them. The
    # kernel's first words are there for as long as nothing of it is lost.
    since = [int(json.loads(line).get("__MONOTONIC_TIMESTAMP", 0)) for line in ask(here, "_TRANSPORT=kernel")]
    if not since or min(since) > FIRST_WORDS:
        raise CannotTell("the journal no longer has the beginning of this start of the computer; restart it and test again")
    return ask(here, f"MESSAGE_ID={COREDUMP}", "+", here, f"MESSAGE_ID={SERVICE_ENDED}",
               "+", here, f"SYSLOG_IDENTIFIER={KEEPER}")


def check_computer(boot):
    now = Path("/proc/sys/kernel/random/boot_id").read_text().strip().replace("-", "")
    if now != boot:
        print("the computer started again by itself during the tests")
        return False
    if "systemd-coredump" not in Path("/proc/sys/kernel/core_pattern").read_text():
        raise CannotTell("crashes are not kept here: systemd-coredump is not in place")
    # One being written down now is waited for, a minute at most.
    for _ in range(30):
        busy = subprocess.run(["systemctl", "list-units", "--no-legend", "--state=active,activating",
                               "systemd-coredump@*"], capture_output=True, text=True).stdout
        if not busy.strip():
            break
        time.sleep(2)
    return True


def our_part(message):
    """The part of WaveOS's in which another program crashed, or None. The first trace is of the
    thread that crashed; past what everything calls, its topmost frame is where the fault was."""
    trace = re.search(r"Stack trace of thread \d+:\n(.*?)(?=\n\s*\n|\n\s*Stack trace of thread|\Z)", message, re.S)
    for frame in re.finditer(r"^\s*#\d+\s+0x[0-9a-f]+\s+.*\((\S+)(?: \+ 0x[0-9a-f]+)?\)\s*$", trace.group(1) if trace else "", re.M):
        library = frame.group(1).rsplit("/", 1)[-1]
        if OUR_PARTS.search(library):
            return library
        if not CARRIERS.search(library):
            return None
    return None


def crashes(lines, boot):
    """[(program, signal)] of the crashes kept, and of ends that only a crash explains."""
    kept, ends = [], []
    for line in lines:
        if not line.strip():
            continue
        try:
            entry = json.loads(line)
        except ValueError:
            raise CannotTell("the journal's answer could not be read")
        if text(entry.get("_BOOT_ID")).replace("-", "") != boot:
            continue
        said = text(entry.get("MESSAGE"))
        if entry.get("MESSAGE_ID") == COREDUMP:
            program = text(entry.get("COREDUMP_EXE")).removesuffix(" (deleted)").rsplit("/", 1)[-1]
            program = program or text(entry.get("COREDUMP_COMM")) or "a program"
            # A script is its interpreter's crash, so it goes by the script's name.
            script = re.search(r"/(waveos-[\w-]+)", text(entry.get("COREDUMP_CMDLINE")))
            if script and re.match(r"python|sh$|bash$|dash$", program):
                program = script.group(1)
            number = text(entry.get("COREDUMP_SIGNAL"))
            signal = text(entry.get("COREDUMP_SIGNAL_NAME")) or (
                CRASHED.get(int(number), "signal " + number) if number.isdigit() else "a signal")
            part = None if OURS.search(program) else our_part(said)
            kept.append((program, signal + (f" in WaveOS's {part}" if part else "")))
        elif entry.get("MESSAGE_ID") == SERVICE_ENDED:
            status = text(entry.get("EXIT_STATUS"))
            number = int(status) if status.isdigit() else 0
            if text(entry.get("EXIT_CODE")) in ("killed", "dumped") and number in CRASHED:
                unit = text(entry.get("USER_UNIT")) or text(entry.get("UNIT"))
                unit = unit.encode().decode("unicode_escape") if "\\x" in unit else unit
                ends.append((re.sub(r"^(plasma-(?=plasmashell|kwin|ksplash)|app-)|(@.*)?\.service$", "", unit),
                             CRASHED[number]))
        elif KEEPER in said:
            status = re.search(r"the shell stopped \(status (\d+)\)", said)
            if status and int(status.group(1)) - 128 in CRASHED:
                ends.append(("waveos-shell", CRASHED[int(status.group(1)) - 128]))
            elif re.search(r"stopped \d+ times in a row", said):
                ends.append(("waveos-shell", "would not start"))
    # An end the crashes kept tell of already is not told twice.
    known = {program for program, _ in kept}
    for program, signal in ends:
        if signal == "would not start" or not any(k in program or program in k for k in known):
            kept.append((program, signal))
    return kept


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("boot")
    parser.add_argument("--journal", metavar="FILE")
    options = parser.parse_args()
    boot = options.boot.strip().replace("-", "").lower()
    if not re.fullmatch(r"[0-9a-f]{32}", boot):
        raise CannotTell(f"not a boot id: {options.boot}")
    if options.journal:
        lines = Path(options.journal).read_text(encoding="utf-8").splitlines()
    elif check_computer(boot):
        lines = journal(boot)
    else:
        return 1
    counts = {}
    for crash in crashes(lines, boot):
        counts[crash] = counts.get(crash, 0) + 1
    ours = 0
    for (program, signal), times in sorted(counts.items()):
        mine = bool(OURS.search(program)) or " in WaveOS's " in signal
        ours += mine
        print(f"{program} crashed: {signal}" + (f", {times} times" if times > 1 else "")
              + ("" if mine else " (not WaveOS's; it does not count)"))
    if not ours:
        print("nothing of WaveOS's crashed since the computer started")
    return 1 if ours else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (CannotTell, OSError) as problem:
        print(f"could not tell what crashed: {problem}", file=sys.stderr)
        sys.exit(2)
