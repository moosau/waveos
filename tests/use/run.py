"""Uses WaveOS in the VM as a person does, and checks what came of it. See README.md.

    python run.py                     everything
    python run.py notes calendar      some of the groups (an app each, or shell, or others)
    python run.py notes.write         one task
    python run.py --list              the groups and their tasks
    python run.py --dry-run [...]     says every step and touches nothing
    python run.py --soak 120 shell.overview    opens Overview over and over for 120 minutes

What an app should do is in expect/<app>.md; the tasks named there are carried out here,
each result being looked for in files, settings, menus and the list of windows. A task that
fails does not stop the others. Ends with 1 if anything failed, and with 2 if the VM could
not be used. The account's password, needed to log in and to unlock, is taken from
WAVEOS_VM_PASSWORD and is never printed or written down.
"""

import argparse
import base64
import datetime
import io
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import time
import wave
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
OUT = Path(tempfile.gettempdir()) / "waveos-use"
HIDDEN = getattr(subprocess, "CREATE_NO_WINDOW", 0)
VM_USER = os.environ.get("WAVEOS_VM_USER", "waveos")
VM_PORT = os.environ.get("WAVEOS_VM_PORT", "2222")
VM_KEY = os.environ.get("WAVEOS_SSH_KEY") or str(Path.home() / ".ssh" / "waveos_vm")
VM_KNOWN_HOSTS = os.environ.get("WAVEOS_SSH_KNOWN_HOSTS") or str(Path.home() / ".ssh/known_hosts_waveos")
SSH = ["ssh", "-i", VM_KEY, "-o", f"UserKnownHostsFile={VM_KNOWN_HOSTS}",
       "-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "-o", "ServerAliveInterval=10", "-o", "ServerAliveCountMax=3", "-p", VM_PORT,
       f"{VM_USER}@127.0.0.1"]
USER = VM_USER

# WaveOS's own apps: how each is started, and what its window is called (None: by what it shows).
APPS = {
    "activitymonitor": (["waveos-activitymonitor"], "Activity Monitor"),
    "calculator": (["waveos-calculator"], "Calculator"),
    "calendar": (["waveos-calendar"], "Calendar"),
    "clock": (["waveos-clock"], None),
    "console": (["waveos-console"], "Console"),
    "contacts": (["waveos-contacts"], "Contacts"),
    "dictionary": (["waveos-dictionary"], "Dictionary"),
    "diskutility": (["waveos-diskutility"], "Disk Utility"),
    "files": (["waveos-files", "Documents"], "Documents"),
    "fontbook": (["waveos-fontbook"], "Font Book"),
    "music": (["waveos-music"], "Music"),
    "notes": (["waveos-notes"], None),
    "passwords": (["waveos-passwords"], "Passwords"),
    "photos": (["waveos-photos"], "Photos"),
    "preview": (["waveos-preview", "Pictures/tall.png"], "tall.png"),
    "reminders": (["waveos-reminders"], "Reminders"),
    "settings": (["waveos-settings"], "Settings"),
    "stickies": (["waveos-stickies"], None),
    "store": (["waveos-store"], "Store"),
    "systeminformation": (["waveos-systeminformation"], None),
    "textedit": (["waveos-textedit"], None),
    "voicememos": (["waveos-voicememos"], "Voice Memos"),
    "weather": (["waveos-weather"], "Weather"),
}


class Failed(Exception):
    """What was expected did not come."""


class Skipped(Exception):
    """The VM is not as this task needs it."""


class Unusable(Exception):
    """The VM cannot be used at all."""


# ---------------------------------------------------------------- the VM

class Machine:
    """Its keys, its pointer, and the helper that runs inside it."""

    dry = False

    def __init__(self, password):
        self.password = password
        self.pipe = None

    def vm(self, command, argument=None):
        line = ["powershell.exe", "-NoProfile", "-WindowStyle", "Hidden", "-File", str(REPO / "scripts/vm.ps1"), command]
        # What was sent is never named in a complaint: it can be the password.
        try:
            code = subprocess.run(line + ([argument] if argument is not None else []), stdin=subprocess.DEVNULL, capture_output=True,
                                  timeout=120, creationflags=HIDDEN).returncode
        except subprocess.TimeoutExpired:
            code = None
        if code != 0:
            raise Unusable(f"scripts/vm.ps1 {command} {'failed' if code else 'did not end'}")

    def ssh(self, command, timeout=60, data=None):
        done = subprocess.run([*SSH, command], capture_output=True, timeout=timeout, input=data or b"", creationflags=HIDDEN)
        return done.returncode, done.stdout.decode("utf-8", "replace")

    def desktop_up(self):
        code, _ = self.ssh(f"loginctl list-sessions --no-legend | awk '$3 == \"{USER}\" && $4 == \"seat0\"' | grep -q . "
                           "&& pgrep -x plasmashell > /dev/null && pgrep -x waveos-shell > /dev/null")
        return code == 0

    def log_in(self):
        """As tests/visual/run.sh does it."""
        if self.desktop_up():
            return
        if not self.password:
            raise Unusable("the VM is not logged in, and WAVEOS_VM_PASSWORD is not set")
        for _ in range(60):
            if self.ssh("pgrep -f '^/usr/bin/sddm-greeter' > /dev/null")[0] == 0:
                break
            time.sleep(2)
        time.sleep(8)
        for _ in range(3):
            self.vm("click", "720x845")
            time.sleep(1)
            self.vm("type", self.password + "\n")
            for _ in range(24):
                if self.desktop_up():
                    time.sleep(8)
                    return
                time.sleep(5)
        raise Unusable("the desktop did not start")

    def begin(self):
        try:
            self.log_in()
        except subprocess.TimeoutExpired:
            raise Unusable("the VM does not answer")
        stamp = datetime.datetime.now().strftime("%m%d%H%M%S")
        code, place = self.ssh(f"cat > /tmp/waveos-use-{stamp}.py && echo /tmp/waveos-use-{stamp}.py", data=(HERE / "helper.py").read_bytes())
        if code != 0:
            raise Unusable("the helper could not be copied into the VM")
        self.helper_path = place.strip()
        self.pipe = subprocess.Popen([*SSH, f"python3 -u {self.helper_path} serve {stamp}; rm -f {self.helper_path}"], stdin=subprocess.PIPE,
                                     stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, creationflags=HIDDEN)
        try:
            self.ask("begin")
        except Failed as problem:
            raise Unusable(str(problem))
        if self.ask("locked"):
            self.unlock()

    def unlock(self):
        if not self.password:
            raise Unusable("the screen is locked, and WAVEOS_VM_PASSWORD is not set")
        self.vm("move", "700x450")
        self.vm("move", "720x450")
        time.sleep(2)
        self.vm("type", self.password + "\n")
        for _ in range(20):
            if not self.ask("locked"):
                time.sleep(1)
                return
            time.sleep(0.5)
        raise Unusable("the screen did not unlock")

    def ask(self, what, *args):
        try:
            self.pipe.stdin.write((json.dumps({"do": what, "args": args}) + "\n").encode())
            self.pipe.stdin.flush()
        except OSError:
            raise Unusable("the helper in the VM is gone")
        while True:
            line = self.pipe.stdout.readline()
            if not line:
                raise Unusable("the helper in the VM is gone")
            if line.startswith(b"@@"):
                answer = json.loads(line[2:])
                if "error" in answer:
                    raise Failed(answer["error"])
                return answer["ok"]

    def end(self):
        if self.pipe is None:
            return None
        try:
            left = self.ask("end")
            self.pipe.stdin.close()
            self.pipe.wait(20)
            return left
        except (Unusable, Failed, OSError, subprocess.TimeoutExpired):
            self.pipe.kill()
            return {"left": True}

    def picture(self, path):
        self.vm("shot")
        path.write_bytes((Path(tempfile.gettempdir()) / "waveos-shot.png").read_bytes())


class Paper(Machine):
    """In place of the VM in a dry run: what would be done is said, and nothing is."""

    dry = True

    def __init__(self):
        super().__init__("")

    def begin(self):
        print("(dry run: the VM is not touched)")

    def end(self):
        return {"left": False}


# ---------------------------------------------------------------- a task's hands and eyes

class Task:
    def __init__(self, machine, name, options):
        self.machine, self.name, self.options = machine, name, options
        self.open, self.notes, self.unseen = [], [], []
        self.dry = machine.dry

    def say(self, text):
        if self.dry or self.options.verbose:
            print(f"      {text}")

    def ask(self, what, *args):
        return self.machine.ask(what, *args)

    def wait(self, seconds):
        if not self.dry:
            time.sleep(seconds)

    # A thing is waited for until it is true, so a long wait costs a fast computer nothing;
    # the VM, held to a part of the processor, needs it.
    def check(self, what, true, within=30):
        """Looks until it is so, or time is up."""
        self.say(f"check: {what}")
        if self.dry:
            return
        until, problem = time.time() + within, None
        while True:
            try:
                if true():
                    return
                problem = None
            except (Failed, KeyError, IndexError, TypeError, ValueError, AttributeError) as error:
                problem = error
            if time.time() > until:
                raise Failed(f"{what}: not so after {within} s" + (f" ({problem})" if problem else ""))
            time.sleep(0.4)

    def see(self, app, words, within=20, exactly=False, by_eye=""):
        """That words are to be read in the app's windows, by what a screen reader is told; with
        `exactly`, as all of a text, not a part of one. Fails when they are not. Only where an
        app cannot tell a screen reader of them may a task give `by_eye`, with why: then what is
        not found is left for someone to look at, and the task passes in part."""
        if not by_eye:
            self.check(f"{app.name} shows '{words}'", lambda: app.shows(words, exactly), within)
            return
        self.say(f"check: {app.name} shows '{words}', or look yourself")
        until = time.time() + within
        while not self.dry:
            if app.shows(words, exactly):
                return
            if time.time() > until:
                self.unseen.append(words)
                self.notes.append(f"look yourself whether {app.name} shows '{words}': {by_eye}")
                return
            time.sleep(0.4)

    def need_clipboard(self):
        """Copies go in the user's clipboard and its history, so only when that was asked for."""
        self.need("--clipboard, since it leaves a copy in the clipboard's history", lambda: self.options.clipboard)
        self.need("the clipboard can be read", lambda: self.ask("watch_copies"))

    def need(self, what, true):
        """What the VM must have for the task to mean anything."""
        self.say(f"needs: {what}")
        if not self.dry and not true():
            raise Skipped(what)

    # ---- files in the tester's own home -------------------------------------------------

    def write(self, path, data):
        self.say(f"make {path}")
        if not self.dry:
            self.ask("write", path, base64.b64encode(data if isinstance(data, bytes) else data.encode()).decode())

    def read(self, pattern):
        return {path: base64.b64decode(data) for path, data in self.ask("read", pattern).items()}

    def text(self, pattern):
        """All the files the pattern names, as one text."""
        return "\n".join(data.decode("utf-8", "replace") for data in self.read(pattern).values())

    def listing(self, path):
        return self.ask("listing", path) or []

    def rows(self, pattern, sql):
        return self.ask("query", pattern, sql) or []

    # ---- apps and windows ------------------------------------------------------------------

    def start(self, app, *args, env=None):
        command, title = APPS[app]
        return self.start_command([command[0], *(args or command[1:])], title if not args else None, app, env)

    def start_command(self, command, title, name, env=None, within=40):
        self.say(f"open {name}: {' '.join(command)}")
        window = App(self, name, title)
        if not self.dry:
            before = {w["id"] for w in self.windows()}
            window.pid = self.ask("launch", command, env or {})["pid"]
            self.open.append(window)
            self.check(f"{name} has a window", lambda: window.find(before), within)
            self.wait(1.5)
        return window

    def windows(self):
        return self.ask("windows")

    def keep(self, path):
        self.say(f"remember {path}, to put it back at the end")
        if not self.dry:
            self.ask("keep", path)

    def keys(self, combination):
        """Keys for the desktop itself."""
        self.say(f"press {combination}")
        if not self.dry:
            self.machine.vm("keys", combination)
            time.sleep(0.6)

    def close_everything(self):
        for app in self.open:
            try:
                app.finish()
            except (Failed, Unusable) as problem:
                self.notes.append(str(problem))
        self.open = []


class App:
    def __init__(self, task, name, title):
        self.task, self.name, self.title = task, name, title
        self.pid, self.window = None, None

    def find(self, before):
        for w in reversed(self.task.windows()):
            if w["mine"] and w["normal"] and w["id"] not in before and (self.title is None or w["title"].startswith(self.title)):
                self.window = w["id"]
                return True
        state = self.task.ask("state", self.pid)
        if not state["running"] and state["code"]:
            raise Failed(f"{self.name} ended by itself ({state['code']}): {state['log'][-300:]}")
        return False

    def look(self):
        """Its windows now, the frontmost last."""
        return [w for w in self.task.windows() if w["mine"] and w["normal"]]

    def mine(self):
        return next((w for w in self.look() if w["id"] == self.window), None)

    def front(self):
        """Before every key: they must not go to a window that is not the tester's."""
        for _ in range(4):
            active = next((w for w in self.task.windows() if w["active"]), None)
            if active and active["mine"]:
                return
            self.task.ask("act", self.window, "activate")
            time.sleep(0.6)
        raise Failed(f"{self.name} did not come to the front")

    def keys(self, combination):
        self.task.say(f"press {combination}")
        if not self.task.dry:
            self.front()
            self.task.machine.vm("keys", combination)
            time.sleep(0.5)

    def type(self, text):
        self.task.say(f"type {text!r}")
        if not self.task.dry:
            self.front()
            self.task.machine.vm("type", text)
            time.sleep(0.7)

    def type_password(self, right=True):
        self.task.say("type the account's password" if right else "type a wrong password")
        if not self.task.dry:
            self.front()
            self.task.machine.vm("type", (self.task.machine.password if right else "not the password") + "\n")
            time.sleep(1.5)

    def choose(self, *path):
        self.task.say(f"choose {' > '.join(path)}")
        if not self.task.dry:
            self.front()
            self.task.ask("choose", self.pid, list(path))
            time.sleep(0.7)

    def entry(self, *path):
        entry = find_entry(self.task.ask("menus", self.pid), list(path))
        if entry is None:
            raise Failed(f"there is no menu entry {' > '.join(path)}")
        return entry

    def ticked(self, *path):
        return self.entry(*path)["checked"]

    def enabled(self, *path):
        return self.entry(*path)["enabled"]

    def shows(self, words, exactly=False):
        """Whether the words can be read in its windows, by what a screen reader is told."""
        texts = [n["name"] for n in self.task.ask("names", self.pid)]
        return any(t.strip() == words if exactly else words.lower() in t.lower() for t in texts)

    def close(self):
        """With its window's red button, and it must go."""
        self.task.say(f"close {self.name}")
        if self.task.dry:
            return
        self.task.ask("act", self.window, "close")
        self.task.check(f"{self.name}'s window is gone", lambda: self.mine() is None)
        self.task.check(f"{self.name} has ended", lambda: not self.task.ask("state", self.pid)["running"], 12)
        code = self.task.ask("state", self.pid)["code"]
        if code not in (0, None):
            raise Failed(f"{self.name} ended with {code}")
        self.finish()

    def finish(self):
        """What it said while it ran; a window still there is the helper's to close."""
        if self not in self.task.open:
            return
        state = self.task.ask("state", self.pid)
        for line in state["errors"]:
            self.task.notes.append(f"{self.name} said: {line}")
        self.task.open.remove(self)
        if state["running"] and self.window:
            self.task.ask("run", ["kill", str(self.pid)])
            time.sleep(1)


from helper import find_entry  # noqa: E402  (beside this file; the same rules on both sides)


# ---------------------------------------------------------------- things made for the tests

def png(width, height, colour=(40, 120, 200)):
    row = b"\0" + bytes(colour) * (width // 2) + bytes((240, 200, 60)) * (width - width // 2)
    piece = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return (b"\x89PNG\r\n\x1a\n" + piece(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + piece(b"IDAT", zlib.compress(row * height)) + piece(b"IEND", b""))


def png_size(data):
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    return struct.unpack(">II", data[16:24])


def silence(seconds):
    """A song with nothing to hear: the VM's sound is the user's computer's."""
    out = io.BytesIO()
    with wave.open(out, "wb") as song:
        song.setnchannels(2)
        song.setsampwidth(2)
        song.setframerate(44100)
        song.writeframes(b"\0" * 4 * 44100 * seconds)
    return out.getvalue()


def ics_titles(text, kind="VEVENT"):
    """The titles of a calendar file's events (or its to-dos), folded lines put together."""
    text = re.sub(r"\r?\n[ \t]", "", text)
    titles = []
    for block in re.findall(rf"BEGIN:{kind}\r?\n(.*?)END:{kind}", text, re.S):
        found = re.search(r"^SUMMARY[^:\n]*:(.*?)\r?$", block, re.M)
        titles.append(found.group(1) if found else "")
    return titles


def picture_in_dock(before, after, tile=50):
    """Where the Dock shows the window just minimized: before the Trash, which is last. The
    Dock grew on both sides, so the last column that changed is its new end; from there back
    are its rim, the Trash and half the picture (shell/qml/Dock.qml). Both are PIL images."""
    from PIL import ImageChops
    width, height = after.size
    unit = tile / 50
    top = int(height - 6 - round(tile + 18 * unit))
    band = (0, top, width, height - 8)
    changed = ImageChops.difference(before.convert("RGB").crop(band), after.convert("RGB").crop(band)).convert("L").point(lambda v: 255 if v > 14 else 0)
    box = changed.getbbox()
    if box is None:
        return None
    across = box[2] - 9.5 * unit - tile - round(3 * unit) - tile / 2
    return round(across), round(height - 6 - (tile + 18 * unit) / 2)


# ---------------------------------------------------------------- the tasks

TASKS = {}


def task(name):
    def keep(function):
        TASKS[name] = function
        return function
    return keep


def opens(app):
    def run(t):
        if app == "preview":
            t.write("Pictures/tall.png", png(200, 300))
        window = t.start(app)
        # Stickies is an X11 program, whose menus are found by its window in the desktop's own
        # list, which the tester's private bus is not part of.
        if app != "stickies":
            t.check("its menus are in the menu bar", lambda: len(t.ask("menus", window.pid)) > 5)
        window.close()
    return run


for _app in APPS:
    TASKS[f"{_app}.open"] = opens(_app)


# ---- Files

def files_at(t, *names):
    """A folder with these files in it, and Files with the first of them chosen."""
    for name in names:
        t.write(f"Documents/desk/{name}", f"This is {name}.\n")
    return t.start_command(["waveos-files", "--select", f"Documents/desk/{names[0]}"], "desk", "files")


@task("files.rename")
def _(t):
    files = files_at(t, "draft.txt", "other.txt")
    files.choose("File", "Rename")
    files.type("final\n")
    t.check("the file has its new name on the disk", lambda: t.listing("Documents/desk") == ["final.txt", "other.txt"])
    t.check("what is in it is the same", lambda: t.text("Documents/desk/final.txt") == "This is draft.txt.\n")


@task("files.new-folder")
def _(t):
    files = files_at(t, "a.txt")
    files.choose("File", "New Folder")
    t.check("there is an untitled folder", lambda: "untitled folder" in t.listing("Documents/desk"))
    files.type("Plans\n")
    t.check("it takes the name typed", lambda: "Plans" in t.listing("Documents/desk") and "untitled folder" not in t.listing("Documents/desk"))


@task("files.duplicate")
def _(t):
    files = files_at(t, "a.txt")
    files.choose("File", "Duplicate")
    t.check("a copy is beside it", lambda: "a copy.txt" in t.listing("Documents/desk"))


@task("files.copy-paste")
def _(t):
    t.need_clipboard()
    files = files_at(t, "a.txt")
    t.write("Documents/desk/Box/inside.txt", "x")
    files.keys("ctrl+c")
    files.choose("Go", "Go to Folder")
    files.type("~/Documents/desk/Box\n")
    t.check("the window shows Box", lambda: files.mine()["title"] == "Box")
    files.choose("Edit", "/^Paste/")
    t.check("the copy is in Box, and the first still where it was", lambda: "a.txt" in t.listing("Documents/desk/Box") and "a.txt" in t.listing("Documents/desk"))


@task("files.trash")
def _(t):
    files = files_at(t, "old.txt", "stay.txt")
    files.choose("File", "Move to Trash")
    t.check("it has left the folder", lambda: t.listing("Documents/desk") == ["stay.txt"])
    t.check("it is in the Trash", lambda: "old.txt" in t.listing(".local/share/Trash/files"))
    files.choose("Edit", "/^Undo/")
    t.check("Undo brings it back", lambda: "old.txt" in t.listing("Documents/desk"))


@task("files.views")
def _(t):
    files = files_at(t, "a.txt")
    for name in ("as List", "as Columns", "as Gallery", "as Icons"):
        files.choose("View", name)
        t.check(f"{name} is ticked", lambda: files.ticked("View", name))


@task("files.new-window")
def _(t):
    files = files_at(t, "a.txt")
    files.keys("ctrl+n")
    t.check("there are two windows", lambda: len(files.look()) == 2)
    files.keys("ctrl+w")
    t.check("one is left", lambda: len(files.look()) == 1)


# ---- TextEdit

@task("textedit.save")
def _(t):
    t.write("Documents/letter.txt", "First line.\n")
    edit = t.start_command(["waveos-textedit", "Documents/letter.txt"], "letter", "textedit")
    edit.keys("ctrl+a")
    edit.type("Dear Anna, the second train is at noon.")
    t.check("the title says Edited", lambda: "Edited" in edit.mine()["title"])
    edit.keys("ctrl+s")
    t.check("the file has what was typed", lambda: t.text("Documents/letter.txt").strip() == "Dear Anna, the second train is at noon.")
    t.check("the title no longer says Edited", lambda: "Edited" not in edit.mine()["title"])
    edit.close()
    again = t.start_command(["waveos-textedit", "Documents/letter.txt"], "letter", "textedit")
    t.see(again, "the second train is at noon")


@task("textedit.ask-before-closing")
def _(t):
    t.write("Documents/keep.txt", "Kept.\n")
    edit = t.start_command(["waveos-textedit", "Documents/keep.txt"], "keep", "textedit")
    edit.type("Not saved. ")
    edit.keys("ctrl+w")
    t.wait(1)
    t.check("the window is still there, asking", lambda: edit.mine() is not None)
    t.check("the file is as it was", lambda: t.text("Documents/keep.txt") == "Kept.\n")


@task("textedit.undo")
def _(t):
    t.write("Documents/undo.txt", "")
    edit = t.start_command(["waveos-textedit", "Documents/undo.txt"], "undo", "textedit")
    edit.type("word")
    t.check("Undo can be chosen", lambda: edit.enabled("Edit", "Undo"))
    edit.choose("Edit", "Undo")
    t.check("Redo can be chosen", lambda: edit.enabled("Edit", "Redo"))


# ---- Notes

NOTES = ".local/share/waveos/waveos-notes/notes.sqlite"


@task("notes.write")
def _(t):
    notes = t.start("notes")
    notes.keys("ctrl+n")
    notes.type("Groceries\nmilk and bread #errands")
    t.check("the note is kept", lambda: any("milk and bread" in r[0] for r in t.rows(NOTES, "SELECT plain FROM notes WHERE deleted = 0")))
    t.check("its first line is its title", lambda: ["Groceries"] in t.rows(NOTES, "SELECT title FROM notes WHERE deleted = 0"))
    notes.close()
    notes = t.start("notes")
    t.check("it is there after Notes is opened again", lambda: any("milk and bread" in r[0] for r in t.rows(NOTES, "SELECT plain FROM notes WHERE deleted = 0")))


@task("notes.pin-and-delete")
def _(t):
    notes = t.start("notes")
    notes.keys("ctrl+n")
    notes.type("Pinned one")
    notes.choose("File", "Pin Note")
    t.check("it is pinned", lambda: t.rows(NOTES, "SELECT COUNT(*) FROM notes WHERE pinned = 1 AND plain LIKE 'Pinned one%'") == [[1]])
    notes.choose("File", "Delete")
    t.check("it is in Recently Deleted, not gone", lambda: t.rows(NOTES, "SELECT COUNT(*) FROM notes WHERE deleted > 0 AND plain LIKE 'Pinned one%'") == [[1]])


@task("notes.format")
def _(t):
    notes = t.start("notes")
    notes.keys("ctrl+n")
    notes.type("Shopping\n")
    notes.choose("Format", "Heading")
    t.check("Heading is ticked", lambda: notes.ticked("Format", "Heading"))
    notes.type("Fruit")
    t.check("the words are kept", lambda: any("Fruit" in r[0] for r in t.rows(NOTES, "SELECT plain FROM notes")))


# ---- Calendar, Contacts and Reminders (on the tester's own Evolution Data Server)

EVENTS = ".local/share/evolution/calendar/**/*.ics"
TODOS = ".local/share/evolution/tasks/**/*.ics"
CARDS = ".local/share/evolution/addressbook/**/contacts.db"


@task("calendar.add-event")
def _(t):
    calendar = t.start("calendar")
    calendar.keys("ctrl+n")
    t.check("a new event is in the calendar", lambda: "New Event" in ics_titles(t.text(EVENTS)), 15)
    calendar.type("Dentist at noon\n")
    t.check("it has the name typed", lambda: "Dentist at noon" in ics_titles(t.text(EVENTS)))
    calendar.close()
    calendar = t.start("calendar")
    t.wait(2)
    t.check("it is there after Calendar is opened again", lambda: "Dentist at noon" in ics_titles(t.text(EVENTS)))
    t.see(calendar, "Dentist at noon")


@task("calendar.views")
def _(t):
    calendar = t.start("calendar")
    for name in ("By Day", "By Week", "By Month", "By Year"):
        calendar.choose("View", name)
        t.check(f"{name} is ticked", lambda: calendar.ticked("View", name))
    calendar.choose("View", "Go to Today")


@task("calendar.new-calendar")
def _(t):
    calendar = t.start("calendar")
    t.wait(3)
    calendar.choose("File", "New Calendar")
    calendar.type("Holidays with Anna\n")
    t.check("the calendar is among the account's", lambda: "DisplayName=Holidays with Anna" in t.text(".config/evolution/sources/*.source"), 12)


@task("contacts.import")
def _(t):
    t.write("Documents/anna.vcf", "BEGIN:VCARD\r\nVERSION:3.0\r\nN:Lind;Anna;;;\r\nFN:Anna Lind\r\nTEL;TYPE=CELL:+46 70 000 00 00\r\nEND:VCARD\r\n")
    contacts = t.start_command(["waveos-contacts", "Documents/anna.vcf"], "Contacts", "contacts")
    found = lambda: any(b"Anna Lind" in data or b"anna lind" in data.lower() for data in t.read(CARDS + "*").values())
    t.check("the card is in the address book", found, 15)
    contacts.keys("enter")
    contacts.close()
    contacts = t.start("contacts")
    t.see(contacts, "Anna Lind")


@task("reminders.add")
def _(t):
    reminders = t.start("reminders")
    t.wait(3)
    reminders.keys("ctrl+n")
    reminders.type("Water the plants\n")
    t.check("the reminder is kept", lambda: "Water the plants" in ics_titles(t.text(TODOS), "VTODO"), 12)
    reminders.keys("esc")
    reminders.close()
    reminders = t.start("reminders")
    reminders.choose("View", "All")
    t.see(reminders, "Water the plants")


@task("reminders.new-list")
def _(t):
    reminders = t.start("reminders")
    t.wait(3)
    reminders.keys("ctrl+shift+n")
    reminders.type("Trip to Lund\n")
    t.check("the list is among the account's", lambda: "DisplayName=Trip to Lund" in t.text(".config/evolution/sources/*.source"), 12)


# ---- Stickies

@task("stickies.write")
def _(t):
    stickies = t.start("stickies")
    kept = lambda: json.loads(t.text(".local/share/waveos/waveos-stickies/stickies.json") or "[]")
    t.check("the first note says what Stickies is", lambda: "Welcome to Stickies" in kept()[0]["html"])
    stickies.keys("ctrl+n")
    t.wait(1)
    stickies.type("Call the bank")
    t.check("the new note is kept as it is typed", lambda: any("Call the bank" in n["html"] for n in kept()))
    stickies.keys("ctrl+2")
    t.check("it turns blue", lambda: any("Call the bank" in n["html"] and n["color"] == "blue" for n in kept()))
    stickies.close()
    stickies = t.start("stickies")
    t.check("both notes are open again", lambda: len(stickies.look()) == 2)


# ---- Clock (its alarms and timers are asked of a stand-in, and nothing rings)

@task("clock.timer")
def _(t):
    clock = t.start("clock")
    clock.choose("View", "Timers")
    t.check("the window is Timers", lambda: clock.mine()["title"].startswith("Timers"))
    clock.choose("File", "Start Timer")
    t.check("a timer of five minutes is kept", lambda: "300" in t.text(".local/share/waveos/waveos-clock/timers.json"))


@task("clock.pages")
def _(t):
    clock = t.start("clock")
    for name in ("Alarms", "Stopwatch", "Timers", "World Clock"):
        clock.choose("View", name)
        t.check(f"the window is {name}", lambda: clock.mine()["title"].startswith(name))
    clock.close()
    clock = t.start("clock")
    t.check("it opens again where it was left", lambda: clock.mine()["title"] == "World Clock")


# ---- Preview

@task("preview.rotate-and-save")
def _(t):
    t.write("Pictures/turn.png", png(300, 200))
    preview = t.start_command(["waveos-preview", "Pictures/turn.png"], "turn.png", "preview")
    preview.choose("Tools", "Rotate Right")
    t.check("Save can be chosen", lambda: preview.enabled("File", "Save"))
    preview.choose("File", "Save")
    t.check("the picture on the disk stands upright", lambda: png_size(t.read("Pictures/turn.png")["Pictures/turn.png"]) == (200, 300))


@task("preview.undo")
def _(t):
    t.write("Pictures/undo.png", png(300, 200))
    preview = t.start_command(["waveos-preview", "Pictures/undo.png"], "undo.png", "preview")
    preview.choose("Tools", "Rotate Left")
    preview.choose("Edit", "Undo")
    t.check("Redo can be chosen", lambda: preview.enabled("Edit", "Redo"))
    t.check("the picture on the disk was not touched", lambda: png_size(t.read("Pictures/undo.png")["Pictures/undo.png"]) == (300, 200))


# ---- Photos and Music

PHOTOS = ".local/share/waveos/waveos-photos/Photos.db"
MUSIC = ".local/share/waveos/waveos-music/Music.db"


@task("photos.favorite-and-album")
def _(t):
    t.write("Pictures/lake.png", png(640, 400))
    photos = t.start("photos")
    t.check("the picture is in the library", lambda: any(r[0].endswith("lake.png") for r in t.rows(PHOTOS, "SELECT path FROM media")), 20)
    photos.choose("Edit", "Select All")
    photos.choose("Image", "Favorite")
    t.check("it is a favorite", lambda: any(r[0].endswith("lake.png") for r in t.rows(PHOTOS, "SELECT path FROM state WHERE favourite = 1")))
    photos.choose("File", "New Album with Selection")
    photos.type("Summer\n")
    t.check("there is an album Summer", lambda: ["Summer"] in t.rows(PHOTOS, "SELECT name FROM albums"))
    t.check("the picture is in it", lambda: any(r[0].endswith("lake.png") for r in t.rows(PHOTOS, "SELECT path FROM album_items")))


PLAYER = ("org.mpris.MediaPlayer2.waveos-music", "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "Get", "(ss)",
          ["org.mpris.MediaPlayer2.Player", "PlaybackStatus"])


@task("music.play")
def _(t):
    t.write("Music/Quiet.wav", silence(60))
    music = t.start("music", "Music/Quiet.wav")
    playing = lambda: t.ask("call", *PLAYER)[0]
    t.check("the song plays", lambda: playing() == "Playing", 20)
    music.choose("Controls", "Pause")
    t.check("it is paused", lambda: playing() == "Paused")
    music.choose("Controls", "Play")
    t.check("it plays again", lambda: playing() == "Playing")


@task("music.playlist")
def _(t):
    t.write("Music/Quiet.wav", silence(5))
    music = t.start("music")
    music.choose("File", "New Playlist")
    music.type("Morning\n")
    t.check("there is a playlist Morning", lambda: ["Morning"] in t.rows(MUSIC, "SELECT name FROM playlists"))


# ---- Calculator, Dictionary, Passwords and the rest

@task("calculator.sum")
def _(t):
    calculator = t.start("calculator")
    calculator.choose("View", "Basic")
    calculator.type("12*3+6\n")
    t.see(calculator, "42", exactly=True)


@task("calculator.copy")
def _(t):
    t.need_clipboard()
    calculator = t.start("calculator")
    calculator.choose("View", "Basic")
    calculator.type("12*3+6\n")
    calculator.keys("ctrl+c")
    t.check("12 x 3 + 6 is 42", lambda: (t.ask("copied") or "").strip() == "42")


@task("calculator.kinds")
def _(t):
    calculator = t.start("calculator")
    wide = {}
    for name in ("Scientific", "Programmer", "Basic"):
        calculator.choose("View", name)
        t.check(f"{name} is ticked", lambda: calculator.ticked("View", name))
        if not t.dry:
            wide[name] = calculator.mine()["width"]
    t.check("Scientific's window is the wider", lambda: wide["Scientific"] > wide["Basic"])


@task("dictionary.look-up")
def _(t):
    dictionary = t.start("dictionary", "house")
    t.see(dictionary, "house", 15)
    for name in ("Thesaurus", "Wikipedia", "Dictionary"):
        dictionary.choose("Go", name)
    if not t.dry:
        t.ask("call", "org.waveos.Dictionary", "/", "org.waveos.Dictionary", "LookUp", "(s)", ["garden"])
    t.see(dictionary, "garden", 15)
    t.check("Back can be chosen", lambda: dictionary.enabled("Go", "Back"))


@task("passwords.lock-and-unlock")
def _(t):
    t.need("WAVEOS_VM_PASSWORD is set", lambda: t.machine.password)
    passwords = t.start("passwords")
    t.check("it is locked at first", lambda: not passwords.enabled("File", "New Password"))
    passwords.type_password(right=False)
    t.wait(2)
    t.check("a wrong password leaves it locked", lambda: not passwords.enabled("File", "New Password"))
    passwords.type_password()
    t.check("the account's password unlocks it", lambda: passwords.enabled("File", "New Password"))
    passwords.choose("File", "Lock Passwords")
    t.check("it is locked again", lambda: not passwords.enabled("File", "New Password"))


@task("passwords.save")
def _(t):
    t.need("WAVEOS_VM_PASSWORD is set", lambda: t.machine.password)
    t.need("a keyring of the tester's own", lambda: t.ask("start_keyring"))
    passwords = t.start("passwords")
    passwords.type_password()
    t.check("it is unlocked", lambda: passwords.enabled("File", "New Password"))
    passwords.keys("ctrl+n")
    t.wait(5)  # the sheet is up, and its first field takes the keys
    passwords.type("example.org")
    passwords.keys("tab")
    passwords.keys("tab")
    passwords.type("anna\n")
    # Found by its website and user name; the password itself is not read.
    find = ("org.freedesktop.secrets", "/org/freedesktop/secrets", "org.freedesktop.Secret.Service", "SearchItems", "(a{ss})",
            [{"website": "example.org", "username": "anna"}])
    t.check("the entry is in the keyring", lambda: len(sum(t.ask("call", *find), [])) == 1)


@task("activitymonitor.tabs")
def _(t):
    monitor = t.start("activitymonitor")
    for name in ("Memory", "Energy", "Disk", "Network", "CPU"):
        monitor.choose("View", name)
        t.check(f"{name} is ticked", lambda: monitor.ticked("View", name))


@task("console.stream")
def _(t):
    console = t.start("console")
    console.choose("Action", "Start Streaming")
    t.check("the menu offers Pause", lambda: console.enabled("Action", "Pause"))
    console.choose("Action", "Pause")
    t.check("the menu offers Start Streaming", lambda: console.enabled("Action", "Start Streaming"))


@task("diskutility.show")
def _(t):
    disks = t.start("diskutility")
    disks.choose("View", "Show All Devices")
    t.check("Show All Devices is ticked", lambda: disks.ticked("View", "Show All Devices"))
    disks.choose("View", "Show Only Volumes")
    t.check("Show Only Volumes is ticked", lambda: disks.ticked("View", "Show Only Volumes"))


@task("fontbook.views")
def _(t):
    fonts = t.start("fontbook")
    for name in ("as Samples", "as List", "as Grid"):
        fonts.choose("View", name)
        t.check(f"{name} is ticked", lambda: fonts.ticked("View", name))


@task("weather.units")
def _(t):
    weather = t.start("weather")
    for name in ("Celsius", "Fahrenheit"):
        weather.choose("View", name)
        t.check(f"{name} is ticked", lambda: weather.ticked("View", name))


@task("systeminformation.copy")
def _(t):
    t.need_clipboard()
    system = t.start("systeminformation")
    t.wait(3)
    system.choose("Edit", "Copy")
    t.check("the report is on the clipboard", lambda: "Memory" in (t.ask("copied") or ""), 12)


@task("settings.pages")
def _(t):
    settings = t.start("settings")
    for name in ("Wi-Fi", "Battery", "General", "Appearance", "Displays", "Wallpaper", "Notifications", "Sound", "Keyboard", "Mouse"):
        settings.choose("View", name)
        t.check(f"Settings is well at {name}", lambda: t.ask("state", settings.pid)["running"] and settings.mine() is not None)
    settings.choose("View", "Back")


@task("store.pages")
def _(t):
    store = t.start("store")
    for name in ("Categories", "Updates", "Discover"):
        store.choose("Go", name)
        t.wait(2)
        t.check(f"the Store is well at {name}", lambda: t.ask("state", store.pid)["running"] and store.mine() is not None)


# ---- the desktop itself

@task("shell.minimize")
def _(t):
    t.need("windows are minimized into a place of their own, the Dock at the bottom", lambda: all(
        t.ask("run", ["kreadconfig6", "--file", "waveosdockrc", "--group", "General", "--key", key, "--default", usual])["out"].strip() == usual
        for key, usual in (("minimizeToApplication", "false"), ("position", "bottom"), ("autoHide", "false"))))
    t.write("Documents/dock.txt", "In the Dock.\n")
    edit = t.start_command(["waveos-textedit", "Documents/dock.txt"], "dock", "textedit")
    shots = [OUT / "dock-before.png", OUT / "dock-after.png"]
    t.say("take a picture of the screen, to find the Dock by")
    if not t.dry:
        t.machine.vm("move", "720x500")
        time.sleep(1)
        t.machine.picture(shots[0])
    edit.keys("ctrl+m")
    t.check("the window is minimized", lambda: edit.mine()["minimized"])
    t.say("click its picture in the Dock, before the Trash")
    if not t.dry:
        time.sleep(1.5)
        t.machine.picture(shots[1])
        from PIL import Image
        size = t.ask("run", ["kreadconfig6", "--file", "waveosdockrc", "--group", "General", "--key", "iconSize", "--default", "50"])["out"].strip()
        with Image.open(shots[0]) as before, Image.open(shots[1]) as after:
            place = picture_in_dock(before, after, float(size))
        if place is None:
            raise Failed("the Dock did not change when the window was minimized")
        t.machine.vm("click", f"{place[0]}x{place[1]}")
    t.check("the window is back, and in front", lambda: not edit.mine()["minimized"] and edit.mine()["active"])


OVERVIEW = "waveos_overview"


@task("shell.overview")
def _(t):
    t.write("Documents/one.txt", "One.\n")
    t.start_command(["waveos-textedit", "Documents/one.txt"], "one", "textedit")
    shown = lambda: OVERVIEW in t.ask("effects")

    def once(key):
        t.keys(key)
        t.check(f"Overview is open ({key})", shown, 4)
        t.keys("esc" if key == "f3" else key)
        t.check("it is closed again", lambda: not shown(), 4)
    for key in ("f3", "ctrl+up"):
        once(key)
    # It once stopped opening some while after the login, when memory was cleared: so it is
    # opened again and again, with windows coming and going between.
    minutes = t.options.soak
    t.say(f"open and close it {'for %d minutes' % minutes if minutes else '15 times more'}, an app opened and closed between")
    if not t.dry:
        until, count = time.time() + 60 * minutes, 0
        while count < 15 or time.time() < until:
            if count % 5 == 0:
                t.start("calculator").close()
            once("f3")
            count += 1
            if minutes:
                time.sleep(20)
        t.notes.append(f"Overview opened {count + 2} times")


@task("shell.app-windows")
def _(t):
    t.write("Documents/two.txt", "Two.\n")
    t.start_command(["waveos-textedit", "Documents/two.txt"], "two", "textedit")
    t.keys("ctrl+down")
    t.check("the front app's windows are spread out", lambda: OVERVIEW in t.ask("effects"), 4)
    t.keys("ctrl+down")
    t.check("they go back", lambda: OVERVIEW not in t.ask("effects"), 4)


def opens_calculator(t, bring):
    """Brings Search up as `bring` does, types an app's name into it, and Return opens the app."""
    calculators = lambda: [w for w in t.windows() if w["class"] == "waveos-calculator" or w["entry"] == "org.waveos.Calculator"]
    t.need("no Calculator is open", lambda: not calculators())
    # This one is started by the desktop, so in the user's own account.
    t.keep(".config/waveos/waveos-calculator.conf")
    bring()
    t.say("type 'calculator' and Return into Search")
    if not t.dry:
        time.sleep(1)
        t.machine.vm("type", "calculator")
        time.sleep(2)
        t.machine.vm("keys", "enter")
    try:
        t.check("Search opened Calculator", calculators, 15)
    finally:
        t.say("close it")
        if not t.dry:
            for w in calculators():
                t.ask("act", w["id"], "close")
    t.check("it closed", lambda: not calculators())


@task("shell.search")
def _(t):
    opens_calculator(t, lambda: t.keys("super+space"))


@task("shell.type-on-desktop")
def _(t):
    t.need("no window is open", lambda: not [w for w in t.windows() if w["normal"] and not w["minimized"]])

    def click():
        t.say("click the bare desktop")
        if not t.dry:
            t.machine.vm("click", "720x600")
            time.sleep(0.6)
    opens_calculator(t, click)
    t.check("KDE's own launcher stayed away", lambda: t.ask("run", ["pgrep", "-x", "krunner"])["code"] != 0)


@task("shell.lock")
def _(t):
    t.need("WAVEOS_VM_PASSWORD is set", lambda: t.machine.password)
    t.say("lock the screen")
    if not t.dry:
        t.ask("call", "org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "Lock", None, [], True)
    try:
        t.check("the screen is locked", lambda: t.ask("locked"), 10)
        t.say("type a wrong password")
        if not t.dry:
            time.sleep(3)
            t.machine.vm("type", "wrong\n")
            time.sleep(4)
        t.check("it is still locked", lambda: t.ask("locked"))
    finally:
        t.say("type the account's password")
        if not t.dry and t.ask("locked"):
            t.machine.unlock()
    t.check("the desktop is back", lambda: not t.ask("locked"))


@task("shell.notifications")
def _(t):
    where = ("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications")
    t.say("ask who shows notifications")
    t.check("WaveOS's own shell answers", lambda: t.ask("call", *where, "GetServerInformation", None, [], True)[0] == "WaveOS")


# ---- every other program in the launcher

NOT_STARTED = re.compile(r"installer|calamares|waveos-(setup|live)|update-manager|software-properties|driver", re.I)


@task("others.open")
def _(t):
    """Everything the launcher shows that is not one of WaveOS's own."""
    own = {command[0] for command, _ in APPS.values()}
    t.say("list the programs the launcher shows, and open and close each that is not named above")
    if t.dry:
        return
    failed = []
    for entry, program in sorted(t.ask("launchers").items()):
        command = [part for part in split_exec(program["exec"]) if part]
        if not command or os.path.basename(command[0]) in own or NOT_STARTED.search(entry + " " + program["exec"]):
            continue
        if "firefox" in entry.lower():
            # A snap, which asks systemd on the session's bus to start it: the tester's own
            # bus has none, and on the desktop's it would open the person's own profile.
            t.unseen.append(program["name"])
            t.notes.append(f"open and close {program['name']} yourself: a snap does not start on the tester's bus")
            continue
        try:
            app = t.start_command(command, None, program["name"], within=60)
            t.ask("act", app.window, "close")
            t.check(f"{program['name']}'s window is gone", lambda: app.mine() is None, 60)
            app.finish()
        except Failed as problem:
            failed.append(f"{program['name']}: {problem}")
            t.close_everything()
    if failed:
        raise Failed("; ".join(failed))


def split_exec(line):
    """A launcher entry's command without its places for files (%U and the like)."""
    import shlex
    return [part for part in shlex.split(line) if not re.fullmatch(r"%[a-zA-Z]", part)]


# ---------------------------------------------------------------- running them

def chosen(names):
    """The tasks a list of groups and tasks names, in their order here."""
    if not names:
        return list(TASKS)
    unknown = [n for n in names if n not in TASKS and not any(t.startswith(n + ".") for t in TASKS)]
    if unknown:
        raise SystemExit(f"no such group or task: {', '.join(unknown)} (--list names them)")
    return [t for t in TASKS if t in names or t.split(".")[0] in names]


SHELL_PROGRAMS = ("kwin_wayland", "plasmashell", "waveos-shell")


def run(machine, names, options):
    results = []
    pids = lambda: machine.ask("run", ["pgrep", "-x", "|".join(SHELL_PROGRAMS)])["out"].split()
    before = [] if machine.dry else pids()
    died = []
    for name in names:
        t = Task(machine, name, options)
        print(f"{name}", flush=True)
        started = time.time()
        try:
            if not machine.dry:
                machine.ask("fresh")
            TASKS[name](t)
            outcome, why = ("in part", "the rest is for the eye") if t.unseen else ("passed", "")
        except Skipped as reason:
            outcome, why = "skipped", f"needs: {reason}"
        except Failed as problem:
            outcome, why = "FAILED", str(problem)
            try:
                machine.picture(OUT / f"{name}.png")
            except (Unusable, OSError):
                pass
        except (subprocess.TimeoutExpired, Unusable) as problem:
            why = str(problem) if isinstance(problem, Unusable) else "the VM took too long to answer"
            results.append({"task": name, "outcome": "FAILED", "why": why, "notes": t.notes, "seconds": round(time.time() - started, 1)})
            print(f"   FAILED: {why}\nThe VM can be used no longer; the tasks after this one were not tried.")
            return results, died
        try:
            t.close_everything()
            if not machine.dry:
                new = [d for d in machine.ask("died") if d not in died]
                died += new
                t.notes += [f"{d['program']} died (signal {d['signal']})" for d in new]
        except Failed as problem:
            t.notes.append(str(problem))
        results.append({"task": name, "outcome": outcome, "why": why, "notes": t.notes, "seconds": round(time.time() - started, 1)})
        if not machine.dry:
            print(f"   {outcome}{': ' + why if why else ''}")
        for note in t.notes:
            print(f"   note: {note}")
    if not machine.dry and pids() != before:
        results.append({"task": "shell.alive", "outcome": "FAILED", "why": f"one of {', '.join(SHELL_PROGRAMS)} is not the one that ran at the start", "notes": [], "seconds": 0})
        print("shell.alive\n   FAILED: a part of the desktop started again while it was used")
    return results, died


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("names", nargs="*", metavar="group or task")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--verbose", action="store_true", help="say every step")
    parser.add_argument("--clipboard", action="store_true", help="also the tasks that copy, which stay in the clipboard's history")
    parser.add_argument("--soak", type=int, default=0, metavar="MINUTES", help="how long shell.overview goes on")
    options = parser.parse_args()
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    names = chosen(options.names)
    if options.list:
        for name in names:
            print(name)
        return 0
    machine = Paper() if options.dry_run else Machine(os.environ.get("WAVEOS_VM_PASSWORD", ""))
    OUT.mkdir(parents=True, exist_ok=True)
    results, died = [], []
    try:
        machine.begin()
        results, died = run(machine, names, options)
    except Unusable as problem:
        print(f"the VM cannot be used: {problem}", file=sys.stderr)
        return 2
    finally:
        left = machine.end()
        if left and left.get("left"):
            print("the tester's folder (~/waveos-use-...) could not be taken away in the VM", file=sys.stderr)
    if options.dry_run:
        print(f"{len(names)} tasks")
        return 0
    failed = [r for r in results if r["outcome"] == "FAILED"]
    (OUT / "results.json").write_text(json.dumps({"taken": datetime.datetime.now().isoformat(timespec="seconds"), "results": results, "died": died}, indent=1), encoding="utf-8")
    count = lambda outcome: sum(r["outcome"] == outcome for r in results)
    print(f"\n{count('passed')} passed, {count('in part')} in part, {len(failed)} failed, {count('skipped')} skipped; {len(died)} programs died")
    for r in failed:
        print(f"  {r['task']}: {r['why']}")
    print(f"{OUT / 'results.json'}, and a picture of the screen for each that failed")
    return 1 if failed or died else 0


if __name__ == "__main__":
    sys.exit(main())
