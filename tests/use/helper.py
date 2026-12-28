"""The part of run.py that is inside the VM. run.py copies it there and starts it over ssh;
it answers one question a line, in JSON, until its input ends, and then takes away all it
made. It is not meant to be started by hand.

The apps are tested in an account state of their own: a home folder made here
(~/waveos-use-<stamp>), with its own settings, documents, music, pictures and trash, and a
session bus of their own, on which their own Evolution Data Server and accessibility
service start. So a test writes neither to the user's files nor to their calendars, and a
copy of an app the user has open is not the one that answers. What belongs to the desktop
itself (windows, Overview, Search, the lock screen) is asked of the real session.
"""

import glob
import json
import os
import re
import shutil
import signal
import sqlite3
import subprocess
import sys
import threading
import time

MARK = "WAVEOS_USE_TEST"
NAME = "org.waveos.UseTest"
MENU = "com.canonical.dbusmenu"

BUS_CONFIG = """<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
 "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig>
  <type>session</type>
  <listen>unix:path={socket}</listen>
  <auth>EXTERNAL</auth>
  <servicedir>{services}</servicedir>
  <policy context="default">
    <allow send_destination="*" eavesdrop="true"/>
    <allow eavesdrop="true"/>
    <allow own="*"/>
  </policy>
</busconfig>
"""

# The services the apps' own bus may start: what Calendar, Contacts and Reminders keep their
# data with, the settings store it reads, and the accessibility service.
SERVICES = ("org.gnome.evolution.dataserver.*", "ca.desrt.dconf.service", "org.a11y.*")

WINDOWS_SCRIPT = """
const found = [];
const list = workspace.stackingOrder || workspace.windowList();
for (const w of list) {
    if (w.desktopWindow || w.dock)
        continue;
    const cls = String(w.resourceClass || "");
    if (cls === "waveos-shell" || cls === "plasmashell")
        continue;
    const g = w.frameGeometry;
    found.push({id: String(w.internalId), pid: w.pid, title: String(w.caption), "class": cls,
                entry: String(w.desktopFileName || ""), minimized: w.minimized, active: w === workspace.activeWindow,
                normal: !!(w.normalWindow || w.dialog), x: Math.round(g.x), y: Math.round(g.y), width: Math.round(g.width), height: Math.round(g.height)});
}
callDBus("%s", "/", "%s", "Report", "%s", JSON.stringify(found));
"""

ACT_SCRIPT = """
for (const w of workspace.windowList()) {
    if (String(w.internalId) === %s) {
        %s
    }
}
callDBus("%s", "/", "%s", "Report", "%s", "done");
"""


# ------------------------------------------------- what needs no VM (tested on the host too)

def plain_label(label):
    """A menu's label as it is read: "_File" is File, "__" an underscore."""
    return re.sub(r"_(.)", r"\1", label or "").replace("...", "…").strip()


def flatten_menu(node, path=()):
    """A menu's tree (id, properties, children) as a list of its entries, each with the
    names that lead to it."""
    ident, properties, children = node
    out = []
    for child in children:
        child_id, p, below = child
        if p.get("type") == "separator" or p.get("visible", True) is False:
            continue
        where = path + (plain_label(p.get("label", "")),)
        out.append({"id": child_id, "path": list(where), "enabled": bool(p.get("enabled", True)),
                    "checked": p.get("toggle-state", -1) == 1, "submenu": bool(below) or p.get("children-display") == "submenu"})
        out += flatten_menu(child, where)
    return out


def find_entry(entries, wanted):
    """The entry the names lead to. A name between slashes is a pattern, for the entries
    whose words change (/^Undo/)."""
    def same(name, want):
        if len(want) > 2 and want[0] == want[-1] == "/":
            return re.search(want[1:-1], name) is not None
        return name.rstrip("…") == want.rstrip("…")
    for entry in entries:
        path = entry["path"]
        if len(path) == len(wanted) and all(same(a, b) for a, b in zip(path, wanted)):
            return entry
    return None


def crash_lines(text, since):
    """coredumpctl's JSON list as (program, signal) of each that died since then."""
    try:
        rows = json.loads(text or "[]")
    except ValueError:
        return []
    return [{"program": os.path.basename(str(r.get("exe") or r.get("COREDUMP_EXE") or "?")), "signal": r.get("sig"), "pid": r.get("pid")}
            for r in rows if (r.get("time") or 0) / 1e6 >= since]


def qml_errors(text):
    """The lines an app wrote that say its interface went wrong."""
    wrong = re.compile(r"(TypeError|ReferenceError|RangeError|SyntaxError|is not a type|Cannot (assign|read)|Binding loop|Unable to assign)")
    return sorted({line.strip()[:300] for line in text.splitlines() if wrong.search(line)})


# ------------------------------------------------- the session

class Helper:
    def __init__(self, stamp):
        self.stamp = stamp
        self.started = time.time()
        self.root = os.path.join(os.path.expanduser("~"), f"waveos-use-{stamp}")
        self.apps = {}
        self.kept = []
        self.bus_process = None
        self.report = None
        self.copies = []
        self.watcher = None

    # ---- starting and ending ------------------------------------------------------------

    def begin(self):
        try:
            import gi
            gi.require_version("Gio", "2.0")
            from gi.repository import Gio, GLib
        except (ImportError, ValueError) as problem:
            raise RuntimeError(f"the VM has no python3-gi, which the tester speaks to the session with ({problem})")
        self.Gio, self.GLib = Gio, GLib
        self.session_env = self.environment_of("org.kde.plasmashell")
        os.environ.update({k: v for k, v in self.session_env.items() if k in ("DBUS_SESSION_BUS_ADDRESS", "XDG_RUNTIME_DIR", "WAYLAND_DISPLAY", "DISPLAY")})
        self.real = self.connect(self.session_env["DBUS_SESSION_BUS_ADDRESS"])
        node = Gio.DBusNodeInfo.new_for_xml(
            f'<node><interface name="{NAME}"><method name="Report"><arg type="s" direction="in"/><arg type="s" direction="in"/></method></interface></node>')
        self.real.register_object("/", node.interfaces[0], self.on_report, None, None)
        self.own_name(self.real, NAME)
        self.make_home()
        self.start_bus()
        return {"root": self.root, "home": self.home}

    @staticmethod
    def environment_of(service):
        # An isolated visual test can own an older plasmashell process.
        # Follow the logged-in session's bus, independent of pid order.
        result = subprocess.run(["busctl", "--user", "call", "org.freedesktop.DBus",
                                 "/org/freedesktop/DBus", "org.freedesktop.DBus",
                                 "GetConnectionUnixProcessID", "s", service],
                                capture_output=True, text=True, timeout=10)
        fields = result.stdout.split()
        if result.returncode or len(fields) != 2 or fields[0] != "u" or not fields[1].isdigit():
            raise RuntimeError(f"{service} is not running on the desktop bus")
        with open(f"/proc/{fields[1]}/environ", "rb") as f:
            pairs = [p.split("=", 1) for p in f.read().decode("utf-8", "replace").split("\0") if "=" in p]
        return dict(pairs)

    def connect(self, address):
        flags = self.Gio.DBusConnectionFlags
        return self.Gio.DBusConnection.new_for_address_sync(
            address, flags.AUTHENTICATION_CLIENT | flags.MESSAGE_BUS_CONNECTION, None, None)

    def own_name(self, bus, name):
        self.ask(bus, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName", "(su)", name, 4)

    def ask(self, bus, service, path, interface, method, signature=None, *values, timeout=8000):
        arguments = self.GLib.Variant(signature, values) if signature else None
        reply = bus.call_sync(service, path, interface, method, arguments, None, self.Gio.DBusCallFlags.NONE, timeout, None)
        return reply.unpack() if reply else ()

    def make_home(self):
        if os.path.exists(self.root):
            raise RuntimeError(f"{self.root} is there already")
        self.home = os.path.join(self.root, "home")
        folders = {"DESKTOP": "Desktop", "DOWNLOAD": "Downloads", "DOCUMENTS": "Documents", "MUSIC": "Music",
                   "PICTURES": "Pictures", "VIDEOS": "Movies", "PUBLICSHARE": "Public", "TEMPLATES": "Templates"}
        for name in (*folders.values(), ".config", ".cache", ".local/share", ".local/state"):
            os.makedirs(os.path.join(self.home, name))
        real = os.path.join(os.path.expanduser("~"), ".config")
        # The look and nothing else is taken from the user's settings.
        for name in ("kdeglobals", "kdedefaults", "kcmfonts", "fontconfig"):
            source, target = os.path.join(real, name), os.path.join(self.home, ".config", name)
            if os.path.isdir(source):
                shutil.copytree(source, target)
            elif os.path.exists(source):
                shutil.copy(source, target)
        with open(os.path.join(self.home, ".config/user-dirs.dirs"), "w") as f:
            f.writelines(f'XDG_{key}_DIR="$HOME/{name}"\n' for key, name in folders.items())
        # Clock sets its alarms and timers with the account's own service manager, which has
        # one place for them all: here it only thinks it does, and what it asked is written down.
        stubs = os.path.join(self.root, "bin")
        os.makedirs(stubs)
        for name in ("systemctl", "systemd-run"):
            with open(os.path.join(stubs, name), "w") as f:
                f.write(f'#!/bin/sh\necho "{name} $*" >> "{self.root}/asked-of-systemd"\n')
            os.chmod(os.path.join(stubs, name), 0o755)
        env = dict(self.session_env)
        for name in ("DESKTOP_STARTUP_ID", "XDG_ACTIVATION_TOKEN", "INVOCATION_ID", "JOURNAL_STREAM", "NOTIFY_SOCKET"):
            env.pop(name, None)
        env.update({"HOME": self.home, "XDG_CONFIG_HOME": f"{self.home}/.config", "XDG_CACHE_HOME": f"{self.home}/.cache",
                    "XDG_DATA_HOME": f"{self.home}/.local/share", "XDG_STATE_HOME": f"{self.home}/.local/state",
                    "DBUS_SESSION_BUS_ADDRESS": f"unix:path={self.root}/bus", "PATH": f"{stubs}:{env.get('PATH', '/usr/bin:/bin')}",
                    "QT_LINUX_ACCESSIBILITY_ALWAYS_ON": "1", MARK: self.stamp})
        self.env = env

    def start_bus(self):
        services = os.path.join(self.root, "services")
        os.makedirs(services)
        for pattern in SERVICES:
            for source in glob.glob(f"/usr/share/dbus-1/services/{pattern}"):
                # Started by this bus itself, not by the account's service manager.
                with open(source) as f, open(os.path.join(services, os.path.basename(source)), "w") as out:
                    out.writelines(line for line in f if not line.startswith("SystemdService="))
        config = os.path.join(self.root, "bus.conf")
        with open(config, "w") as f:
            f.write(BUS_CONFIG.format(socket=f"{self.root}/bus", services=services))
        self.bus_process = subprocess.Popen(["dbus-daemon", f"--config-file={config}", "--nofork"], env=self.env, stdin=subprocess.DEVNULL,
                                            stdout=subprocess.DEVNULL, stderr=open(os.path.join(self.root, "bus.log"), "w"), start_new_session=True)
        for _ in range(50):
            if os.path.exists(f"{self.root}/bus"):
                break
            time.sleep(0.1)
        self.own = self.connect(f"unix:path={self.root}/bus")
        # While these names are held, apps hand their menus out over the bus, as they do to
        # the bar along the top of the screen.
        self.own_name(self.own, "org.kde.kappmenuview")
        self.own_name(self.own, "com.canonical.AppMenu.Registrar")

    def watch_copies(self):
        """The text of every copy from now on. WaveOS's watcher is alone on a display: a
        second one ends the shell's (shell/clipboard). It knows the other by a file in the
        session's own folder, so this one is given another folder and the display by its path."""
        program = "/usr/libexec/waveos-clipboard"
        display = os.path.join(self.session_env["XDG_RUNTIME_DIR"], self.session_env.get("WAYLAND_DISPLAY", "wayland-0"))
        if not os.path.exists(program):
            return False
        if self.watcher is None:
            env = {**self.env, "XDG_RUNTIME_DIR": self.root, "WAYLAND_DISPLAY": display}
            self.watcher = subprocess.Popen([program, "watch"], env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                            stderr=subprocess.DEVNULL, start_new_session=True)
            threading.Thread(target=self.listen, daemon=True).start()
            time.sleep(1)
        self.copies.clear()
        return self.watcher.poll() is None

    def listen(self):
        held = b""
        while True:
            piece = os.read(self.watcher.stdout.fileno(), 65536)
            if not piece:
                return
            held += piece
            *whole, held = held.split(b"\x1e")
            self.copies += [w.decode("utf-8", "replace") for w in whole]

    def start_keyring(self):
        """A keyring of the tester's own, with a password of its own, for Passwords."""
        control = os.path.join(self.root, "keyring")
        os.makedirs(control, mode=0o700, exist_ok=True)
        process = subprocess.Popen(["gnome-keyring-daemon", "--foreground", "--unlock", "--components=secrets", f"--control-directory={control}"],
                                   env=self.env, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        process.stdin.write(b"only for the test")
        process.stdin.close()
        time.sleep(2)
        return process.poll() is None

    def fresh(self):
        """The tester's home as it was at first, but for the calendars and contacts, which
        their service has open. Each task starts from it."""
        for name in ("Desktop", "Documents", "Downloads", "Music", "Pictures", "Movies", ".local/share/waveos", ".local/share/Trash", ".config/waveos"):
            path = os.path.join(self.home, name)
            shutil.rmtree(path, ignore_errors=True)
            if not name.startswith("."):
                os.makedirs(path)
        return True

    def end(self):
        for path, data in reversed(self.kept):
            try:
                if data is None:
                    if os.path.exists(path):
                        os.remove(path)
                else:
                    with open(path, "wb") as f:
                        f.write(data)
            except OSError:
                pass
        for sig in (signal.SIGTERM, signal.SIGKILL):
            for pid in self.marked():
                try:
                    os.kill(pid, sig)
                except OSError:
                    pass
            time.sleep(1.5)
        # Only what was made here goes, by its own name.
        if os.path.basename(self.root) == f"waveos-use-{self.stamp}":
            shutil.rmtree(self.root, ignore_errors=True)
        return {"left": os.path.exists(self.root)}

    def marked(self):
        """The programs started by this run, by the mark in their environment."""
        out, mark = [], f"{MARK}={self.stamp}".encode()
        for path in glob.glob("/proc/[0-9]*/environ"):
            try:
                with open(path, "rb") as f:
                    if mark in f.read().split(b"\0"):
                        out.append(int(path.split("/")[2]))
            except OSError:
                pass
        return [p for p in out if p != os.getpid()]

    # ---- programs and windows --------------------------------------------------------------

    def launch(self, command, env=None):
        log = os.path.join(self.root, f"log-{len(self.apps)}-{os.path.basename(command[0])}")
        process = subprocess.Popen(command, env={**self.env, **(env or {})}, cwd=self.home, stdin=subprocess.DEVNULL,
                                   stdout=open(log, "w"), stderr=subprocess.STDOUT, start_new_session=True)
        self.apps[process.pid] = (process, log)
        return {"pid": process.pid}

    def state(self, pid):
        process, log = self.apps[pid]
        code = process.poll()
        with open(log, errors="replace") as f:
            text = f.read()
        return {"running": code is None, "code": code, "errors": qml_errors(text), "log": text[-1500:]}

    def on_report(self, connection, sender, path, interface, method, parameters, invocation, *_):
        ticket, text = parameters.unpack()
        self.report = (ticket, text)
        invocation.return_value(None)

    def kwin(self, script):
        name = f"waveos-use-{self.stamp}"
        path = os.path.join(self.root, "kwin.js")
        with open(path, "w") as f:
            f.write(script)
        where = ("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting")
        self.ask(self.real, *where, "loadScript", "(ss)", path, name)
        self.ask(self.real, *where, "start")
        return lambda: self.ask(self.real, *where, "unloadScript", "(s)", name)

    def told(self, script, *given):
        """What a script answers, which ends in a call of Report. It is taken away only then:
        a busy window manager has not read it yet when it says it has started it."""
        ticket = str(time.time())
        self.report = None
        unload = self.kwin(script % (*given, NAME, NAME, ticket))
        context, until = self.GLib.MainContext.default(), time.time() + 20
        while (self.report is None or self.report[0] != ticket) and time.time() < until:
            if not context.iteration(False):
                time.sleep(0.02)
        unload()
        if self.report is None:
            raise RuntimeError("the window manager did not answer")
        return self.report[1]

    def windows(self):
        """Every window, the frontmost last, each with whether this run started its app."""
        found = json.loads(self.told(WINDOWS_SCRIPT))
        marked = set(self.marked())
        return [{**w, "mine": w["pid"] in marked} for w in found]

    def act(self, window, what):
        """activate, close, restore: what a click on the window, its button or the Dock does."""
        lines = {"activate": "w.minimized = false; workspace.activeWindow = w;", "close": "w.closeWindow();", "restore": "w.minimized = false;"}
        self.told(ACT_SCRIPT, json.dumps(window), lines[what])
        return True

    def place(self, window, x, y, width, height):
        self.told(ACT_SCRIPT, json.dumps(window), f"w.frameGeometry = {{x: {int(x)}, y: {int(y)}, width: {int(width)}, height: {int(height)}}};")
        return True

    # ---- menus, services and accessibility names ------------------------------------------------

    def connections(self, pid):
        """The names on the apps' bus that belong to the program, or to one it started."""
        out = []
        for name in self.ask(self.own, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ListNames")[0]:
            if name.startswith(":"):
                try:
                    owner = self.ask(self.own, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                                     "GetConnectionUnixProcessID", "(s)", name)[0]
                except self.GLib.Error:
                    continue
                if owner == pid:
                    out.append(name)
        return out

    def menu_places(self, pid):
        places = []
        for name in self.connections(pid):
            try:
                xml = self.ask(self.own, name, "/MenuBar", "org.freedesktop.DBus.Introspectable", "Introspect")[0]
            except self.GLib.Error:
                continue
            places += [(name, f"/MenuBar/{n}") for n in re.findall(r'<node name="(\d+)"', xml)]
        return places

    def menus(self, pid):
        """Every entry of the program's menus. With several windows open there are several
        menu bars; the one made last is its front window's as long as no other is clicked."""
        out = []
        for name, path in self.menu_places(pid):
            try:
                # Some menus are filled only when about to be shown.
                _, tree = self.ask(self.own, name, path, MENU, "GetLayout", "(iias)", 0, -1, [])
                for child in tree[2]:
                    self.ask(self.own, name, path, MENU, "AboutToShow", "(i)", child[0])
                _, tree = self.ask(self.own, name, path, MENU, "GetLayout", "(iias)", 0, -1, [])
            except self.GLib.Error:
                continue
            entries = flatten_menu(tree)
            if entries:
                out = [{**e, "service": name, "object": path} for e in entries]
        return out

    def choose(self, pid, wanted):
        entries = self.menus(pid)
        entry = find_entry(entries, wanted)
        if entry is None:
            near = [" > ".join(e["path"]) for e in entries if e["path"][0] == wanted[0]]
            raise RuntimeError(f"no menu entry {' > '.join(wanted)}; that menu has: {', '.join(near) or 'nothing'}")
        if not entry["enabled"]:
            raise RuntimeError(f"{' > '.join(entry['path'])} is grey")
        self.ask(self.own, entry["service"], entry["object"], MENU, "Event", "(isvu)", entry["id"], "clicked", self.GLib.Variant("i", 0), 0)
        return entry["path"]

    def call(self, service, path, interface, method, signature=None, values=(), session=False):
        reply = self.ask(self.real if session else self.own, service, path, interface, method, signature, *values)
        return json.loads(json.dumps(reply, default=str))

    def names(self, pid):
        """What a screen reader would find in the program's windows: role, words and place; and
        what is written in a field, but for a password's."""
        address = self.ask(self.own, "org.a11y.Bus", "/org/a11y/bus", "org.a11y.Bus", "GetAddress")[0]
        bus = self.connect(address)
        node, out = "org.a11y.atspi.Accessible", []

        def prop(at, name):
            return self.ask(bus, at[0], at[1], "org.freedesktop.DBus.Properties", "Get", "(ss)", node, name)[0]

        def walk(at, depth):
            if depth > 40 or len(out) > 4000:
                return
            try:
                name = prop(at, "Name")
                role = self.ask(bus, *at, node, "GetRoleName")[0]
                box = self.ask(bus, *at, "org.a11y.atspi.Component", "GetExtents", "(u)", 1)[0] if name else None
                if name:
                    out.append({"role": role, "name": name, "box": box})
                if role in ("text", "entry", "document text"):
                    written = self.ask(bus, *at, "org.a11y.atspi.Text", "GetText", "(ii)", 0, -1)[0]
                    if written:
                        out.append({"role": role, "name": written, "box": box})
                for child in self.ask(bus, *at, node, "GetChildren")[0]:
                    walk(child, depth + 1)
            except self.GLib.Error:
                return
        top = ("org.a11y.atspi.Registry", "/org/a11y/atspi/accessible/root")
        for app in self.ask(bus, *top, node, "GetChildren")[0]:
            owner = self.ask(bus, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "GetConnectionUnixProcessID", "(s)", app[0])[0]
            if owner == pid:
                walk(app, 0)
        return out

    # ---- results ------------------------------------------------------------------------------

    def inside(self, path):
        path = os.path.normpath(os.path.join(self.home, path))
        if not path.startswith(self.root + os.sep):
            raise RuntimeError(f"{path} is not the tester's to touch")
        return path

    def write(self, path, data):
        import base64
        path = self.inside(path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(base64.b64decode(data))
        return path

    def read(self, pattern):
        """The files the pattern names in the tester's home, with what is in them (base64)."""
        import base64
        out = {}
        for path in glob.glob(self.inside(pattern), recursive=True, include_hidden=True):
            if os.path.isfile(path) and os.path.getsize(path) < 4_000_000:
                with open(path, "rb") as f:
                    out[os.path.relpath(path, self.home)] = base64.b64encode(f.read()).decode()
        return out

    def listing(self, path):
        path = self.inside(path)
        return sorted(os.listdir(path)) if os.path.isdir(path) else None

    def query(self, pattern, sql):
        for path in glob.glob(self.inside(pattern), recursive=True, include_hidden=True):
            db = sqlite3.connect(f"file:{path}?mode=ro", uri=True, timeout=3)
            try:
                return [[v if not isinstance(v, bytes) else v.decode("utf-8", "replace") for v in row] for row in db.execute(sql)]
            finally:
                db.close()
        return None

    def copied(self):
        return self.copies[-1] if self.copies else None

    def keep(self, path):
        """A file of the user's that the desktop itself writes while it is tested (what was
        opened last, say): as it was, it is put back at the end."""
        path = os.path.join(os.path.expanduser("~"), path)
        data = None
        if os.path.exists(path):
            with open(path, "rb") as f:
                data = f.read()
        self.kept.append((path, data))
        return data is not None

    def run(self, command):
        """A question to the system: its answer and how it ended."""
        done = subprocess.run(command, capture_output=True, text=True, env={**os.environ, **self.session_env}, timeout=60)
        return {"code": done.returncode, "out": done.stdout[-20000:], "err": done.stderr[-2000:]}

    def effects(self):
        """The effects of the window manager on the screen now."""
        return self.ask(self.real, "org.kde.KWin", "/Effects", "org.freedesktop.DBus.Properties", "Get", "(ss)", "org.kde.kwin.Effects", "activeEffects")[0]

    def locked(self):
        return self.ask(self.real, "org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "GetActive")[0]

    def died(self):
        done = subprocess.run(["coredumpctl", "list", "--json=short", "--no-pager", f"--since=@{int(self.started)}"], capture_output=True, text=True)
        return crash_lines(done.stdout, self.started)

    def launchers(self):
        """The programs the user sees among all apps: name, launcher entry and command."""
        out = {}
        for folder in ("/usr/share/applications", "/usr/local/share/applications", "/var/lib/snapd/desktop/applications"):
            for path in glob.glob(f"{folder}/*.desktop"):
                entry, section = {}, None
                with open(path, errors="replace") as f:
                    for line in f:
                        line = line.strip()
                        if line.startswith("["):
                            section = line
                        elif section == "[Desktop Entry]" and "=" in line:
                            key, value = line.split("=", 1)
                            entry.setdefault(key.strip(), value.strip())
                if entry.get("Type") == "Application" and entry.get("Exec") and entry.get("NoDisplay") != "true" and entry.get("Hidden") != "true" \
                        and entry.get("Terminal") != "true" and not ("OnlyShowIn" in entry and "KDE" not in entry["OnlyShowIn"]) \
                        and "KDE" not in entry.get("NotShowIn", ""):
                    out.setdefault(os.path.basename(path)[:-8], {"name": entry.get("Name", ""), "exec": entry["Exec"]})
        return out


def serve():
    helper = Helper(sys.argv[2])
    allowed = {"begin", "launch", "state", "windows", "act", "place", "menus", "choose", "call", "names", "write", "read", "listing",
               "query", "copied", "watch_copies", "start_keyring", "fresh", "keep", "run", "effects", "locked", "died", "launchers"}
    try:
        for line in sys.stdin:
            request = json.loads(line)
            if request["do"] == "end":
                break
            try:
                if request["do"] not in allowed:
                    raise RuntimeError(f"unknown: {request['do']}")
                answer = {"ok": getattr(helper, request["do"])(*request.get("args", []))}
            except Exception as problem:        # told to run.py, which goes on
                answer = {"error": f"{type(problem).__name__}: {problem}"}
            print("@@" + json.dumps(answer), flush=True)
    finally:
        left = helper.end() if hasattr(helper, "home") else {}
        print("@@" + json.dumps({"ok": left}), flush=True)


if __name__ == "__main__" and len(sys.argv) == 3 and sys.argv[1] == "serve":
    serve()
