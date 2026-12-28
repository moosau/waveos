"""Tests the tester without the VM, on made-up data: python tests/use/test_run.py

What it reads (menus, calendar files, pictures, crash lists), how it carries tasks out
(goes on after a failure, sends no key to a window that is not its own, never says the
password), and that the tasks, the lists in expect/ and the apps' own menus agree.
"""

import argparse
import contextlib
import io
import itertools
import re
import subprocess
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import helper  # noqa: E402
import run  # noqa: E402

SECRET = "hunter2-not-to-be-seen"
QML = {"files": "files", "store": "store"}


class Pretend(run.Machine):
    """A VM of the imagination: one app at a time, whose window opens at once, whose menus
    have whatever is asked for, and whose files are as `files` says."""

    def __init__(self, answers=None):
        super().__init__(SECRET)
        self.answers, self.sent, self.chosen = answers or {}, [], []
        self.window, self.count, self.active_is_mine = None, 0, True

    def vm(self, command, argument=None):
        self.sent.append((command, argument))

    def picture(self, path):
        raise OSError

    def ask(self, what, *args):
        if what in self.answers:
            answer = self.answers[what]
            return answer(*args) if callable(answer) else answer
        if what == "launch":
            self.count += 1
            names = {command[0]: title for command, title in run.APPS.values()}
            title = next((Path(a).name for a in args[0][1:] if not a.startswith("-")), names.get(args[0][0]) or "Anything")
            self.window = {"id": f"w{self.count}", "pid": 1, "mine": True, "normal": True, "title": title, "active": self.active_is_mine,
                           "minimized": False, "class": "app", "entry": "app", "width": 500}
            return {"pid": self.count}
        if what == "windows":
            other = {"id": "user", "pid": 2, "mine": False, "normal": True, "title": "The user's letter", "active": not self.active_is_mine,
                     "minimized": False, "class": "x", "entry": "x", "width": 9}
            return [other] + ([self.window] if self.window else [])
        if what == "act" and args[1] == "close":
            self.window = None
            return True
        if what == "state":
            return {"running": self.window is not None, "code": 0, "errors": [], "log": ""}
        if what == "choose":
            self.chosen.append((args[0], args[1]))
            return args[1]
        if what == "run":
            return {"code": 0, "out": "", "err": ""}
        return {"read": {}, "listing": [], "query": [], "menus": [], "names": [], "died": [], "effects": [], "locked": False, "launchers": {},
                "call": [[]], "write": "", "keep": True, "fresh": True, "watch_copies": True, "start_keyring": True, "copied": ""}.get(what, True)


def options(**changed):
    return argparse.Namespace(**{"verbose": False, "clipboard": True, "soak": 0, "dry_run": False, **changed})


def carry_out(tasks, machine, **changed):
    said = io.StringIO()
    with mock.patch.dict(run.TASKS, tasks, clear=True), mock.patch.object(run.time, "sleep"), contextlib.redirect_stdout(said):
        results, died = run.run(machine, list(tasks), options(**changed))
    return results, died, said.getvalue()


class Reading(unittest.TestCase):
    def test_desktop_environment_uses_the_session_bus_owner(self):
        env = mock.mock_open(read_data=b"WAYLAND_DISPLAY=wayland-0\0")
        with mock.patch("builtins.open", env), mock.patch.object(subprocess, "run") as call:
            call.return_value = subprocess.CompletedProcess([], 0, stdout="u 2048\n")
            self.assertEqual(helper.Helper.environment_of("org.kde.plasmashell"),
                             {"WAYLAND_DISPLAY": "wayland-0"})
            self.assertIn("GetConnectionUnixProcessID", call.call_args.args[0])
            env.assert_called_once_with("/proc/2048/environ", "rb")
            call.return_value = subprocess.CompletedProcess([], 1, stdout="")
            with self.assertRaises(RuntimeError):
                helper.Helper.environment_of("org.kde.plasmashell")


    MENU = (0, {}, [(1, {"label": "_File"}, [(2, {"label": "New _Folder"}, []), (3, {"type": "separator"}, []),
                                             (4, {"label": "Go to Folder…", "enabled": False}, []), (5, {"label": "Hidden", "visible": False}, []),
                                             (6, {"label": "Sort By"}, [(7, {"label": "Name", "toggle-state": 1}, [])])]),
                    (8, {"label": "_Edit"}, [(9, {"label": "Undo Move of “a__b”"}, [])])])

    def test_menus(self):
        entries = helper.flatten_menu(self.MENU)
        self.assertEqual([e["id"] for e in entries], [1, 2, 4, 6, 7, 8, 9])
        self.assertEqual(helper.find_entry(entries, ["File", "New Folder"])["id"], 2)
        self.assertFalse(helper.find_entry(entries, ["File", "Go to Folder"])["enabled"])
        self.assertTrue(helper.find_entry(entries, ["File", "Sort By", "Name"])["checked"])
        self.assertEqual(helper.find_entry(entries, ["Edit", "/^Undo/"])["path"][1], "Undo Move of “a_b”")
        self.assertIsNone(helper.find_entry(entries, ["File", "Undo"]))

    def test_calendar_files(self):
        text = ("BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:1\r\nSUMMARY;LANGUAGE=en:Dentist at\r\n  noon\r\nEND:VEVENT\r\n"
                "BEGIN:VTODO\r\nSUMMARY:Water the plants\r\nEND:VTODO\r\nBEGIN:VEVENT\r\nUID:2\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n")
        self.assertEqual(run.ics_titles(text), ["Dentist at noon", ""])
        self.assertEqual(run.ics_titles(text, "VTODO"), ["Water the plants"])
        self.assertEqual(run.ics_titles(""), [])

    def test_pictures_and_sound(self):
        self.assertEqual(run.png_size(run.png(300, 200)), (300, 200))
        with self.assertRaises(ValueError):
            run.png_size(b"\xff\xd8\xff")
        from PIL import Image
        self.assertEqual(Image.open(io.BytesIO(run.png(30, 20))).convert("RGB").size, (30, 20))
        self.assertEqual(set(run.silence(1)[44:]), {0})

    def test_crashes(self):
        rows = '[{"time": 2000000000, "pid": 7, "sig": 11, "exe": "/usr/bin/waveos-calculator"}, {"time": 5000000, "pid": 3, "sig": 6, "exe": "/usr/bin/old"}]'
        self.assertEqual(helper.crash_lines(rows, 100), [{"program": "waveos-calculator", "signal": 11, "pid": 7}])
        self.assertEqual(helper.crash_lines("No coredumps found.", 0), [])

    def test_interface_errors(self):
        log = "qrc:/Main.qml:12: TypeError: Cannot read property 'x' of null\nplain talk\nqrc:/Main.qml:12: TypeError: Cannot read property 'x' of null\n"
        self.assertEqual(len(helper.qml_errors(log)), 1)

    def test_commands(self):
        self.assertEqual(run.split_exec('konsole --name "a b" %U'), ["konsole", "--name", "a b"])

    def test_the_dock(self):
        from PIL import Image
        pictures = run.REPO / "tests/visual/reference"
        with Image.open(pictures / "desktop.png") as before, Image.open(pictures / "dock-minimized.png") as after:
            x, y = run.picture_in_dock(before, after)
            self.assertIsNone(run.picture_in_dock(before, before))
        # Settings is the third app in the default Dock, with Downloads and Trash past the
        # divider; its minimized picture sits around x 812, centered vertically at 860.
        self.assertTrue(798 < x < 830 and 842 < y < 876, (x, y))

    def test_only_its_own_folder(self):
        h = helper.Helper("1")
        h.root, h.home = "/home/a/waveos-use-1", "/home/a/waveos-use-1/home"
        with mock.patch.object(helper.os, "path", __import__("posixpath")), mock.patch.object(helper.os, "sep", "/"):
            self.assertEqual(h.inside("Documents/x"), "/home/a/waveos-use-1/home/Documents/x")
            for outside in ("/home/a/Documents/x", "../../Documents/x", "../../waveos-use-12/x"):
                with self.assertRaises(RuntimeError):
                    h.inside(outside)


class CarryingOut(unittest.TestCase):
    def test_goes_on_after_a_failure(self):
        def fails(t):
            t.check("the sky is green", lambda: False, 0)

        def needs(t):
            t.need("a printer", lambda: False)

        def passes(t):
            t.start("calculator").close()
        results, _, said = carry_out({"a.fails": fails, "b.needs": needs, "c.passes": passes}, Pretend())
        self.assertEqual([r["outcome"] for r in results], ["FAILED", "skipped", "passed"])
        self.assertIn("the sky is green", said)

    def test_what_died_is_noted(self):
        machine = Pretend({"died": [{"program": "waveos-calculator", "signal": 11, "pid": 7}]})
        results, died, said = carry_out({"a.x": lambda t: None, "a.y": lambda t: None}, machine)
        self.assertEqual(len(died), 1)
        self.assertEqual([len(r["notes"]) for r in results], [1, 0])
        self.assertIn("waveos-calculator died", said)

    def test_no_key_goes_to_the_users_window(self):
        machine = Pretend()
        machine.active_is_mine = False
        results, _, _ = carry_out({"a.types": lambda t: t.start("calculator").type("mine")}, machine)
        self.assertEqual(results[0]["outcome"], "FAILED")
        self.assertEqual([s for s in machine.sent if s[0] in ("type", "keys")], [])

    def test_logout_preserves_results_and_stops_input(self):
        machine = Pretend()
        def missing(*args):
            raise run.Failed("NameHasNoOwner")
        def logout(t):
            machine.answers["call"] = missing
            raise run.Failed("window gone")
        tasks = {"a.done": lambda t: None, "b.logout": logout, "c.input": lambda t: self.fail()}
        results, _, _ = carry_out(tasks, machine)
        self.assertEqual([row["task"] for row in results], ["a.done", "b.logout", "shell.alive"])
        self.assertIn("NameHasNoOwner", results[-1]["why"])

    def test_a_desktop_that_started_again_is_a_failure(self):
        answers = iter([10, 11, 12, 10, 11, 99])

        def owner(*args):
            self.assertEqual(args[3], "GetConnectionUnixProcessID")
            self.assertTrue(args[-1])
            return [next(answers)]

        machine = Pretend({"call": owner})
        results, _, _ = carry_out({"a.x": lambda t: None}, machine)
        self.assertEqual(results[-1]["task"], "shell.alive")

    def test_a_vm_that_is_gone_ends_the_run_with_what_was_found(self):
        def gone(*_):
            raise run.Unusable("the helper in the VM is gone")
        results, _, _ = carry_out({"a.x": lambda t: None, "b.x": lambda t: gone(), "c.x": lambda t: None}, Pretend())
        self.assertEqual([(r["task"], r["outcome"]) for r in results], [("a.x", "passed"), ("b.x", "FAILED")])

    def outcome(self, task, *names):
        """How a task ends when the app's windows have these texts; time flies in it."""
        machine = Pretend({"names": [{"role": "label", "name": name, "box": None} for name in names]})
        with mock.patch.object(run.time, "time", side_effect=itertools.count(step=3)):
            results, _, said = carry_out({"a.sees": task}, machine)
        return results[0]["outcome"], said

    def test_a_wrong_answer_fails(self):
        task = run.TASKS["calculator.sum"]
        self.assertEqual(self.outcome(task, "Calculator", "12×3+6", "42")[0], "passed")
        for shown in (["43"], ["142"], ["42.5"], ["12×3+6"], []):
            self.assertEqual(self.outcome(task, "Calculator", *shown)[0], "FAILED", shown)

    def test_words_that_are_not_there_fail(self):
        task = lambda t: t.see(t.start("calculator"), "Groceries")
        self.assertEqual(self.outcome(task, "My groceries for Friday")[0], "passed")
        self.assertEqual(self.outcome(task, "Something else")[0], "FAILED")
        self.assertEqual(self.outcome(task)[0], "FAILED")

    def test_only_a_task_that_says_why_leaves_words_for_the_eye(self):
        task = lambda t: t.see(t.start("calculator"), "Groceries", by_eye="it is a picture")
        self.assertEqual(self.outcome(task, "Groceries")[0], "passed")
        outcome, said = self.outcome(task, "Something else")
        self.assertEqual(outcome, "in part")
        self.assertIn("look yourself whether calculator shows 'Groceries': it is a picture", said)

    def test_the_password_is_never_said(self):
        locked = iter([True, True] + [False] * 9)
        with mock.patch.object(run.Task, "check", lambda self, what, true, within=8: self.say(what)):
            _, _, said = carry_out({n: run.TASKS[n] for n in ("passwords.lock-and-unlock", "passwords.save", "shell.lock")}, 
                                   Pretend({"locked": lambda: next(locked)}), verbose=True)
        self.assertIn("type the account's password", said)
        self.assertNotIn(SECRET, said)
        machine = run.Machine(SECRET)
        for trouble in ({"side_effect": subprocess.TimeoutExpired(["x", SECRET], 1)}, {"return_value": mock.Mock(returncode=1)}):
            with mock.patch.object(run.subprocess, "run", **trouble), self.assertRaises(run.Unusable) as raised:
                machine.vm("type", SECRET)
            self.assertNotIn(SECRET, str(raised.exception))


class Agreeing(unittest.TestCase):
    """The tasks with their lists, and with the apps."""

    def test_registry_coverage(self):
        registry = (run.REPO / "core/components.tsv").read_text().splitlines()
        expected = {line.split()[0] for line in registry}
        self.assertEqual(expected, set(run.APPS))
        for name in expected:
            self.assertEqual(run.APPS[name][0][0], "waveos-" + name)
            self.assertIn(name + ".open", run.TASKS)

    def test_every_task_can_be_carried_out(self):
        """Each task all the way through, its checks looked at once and taken as so: a name
        spelt wrong in one of them would end it."""
        def look(self, what, true, within=8):
            try:
                true()
            except (run.Failed, KeyError, IndexError, TypeError, ValueError):
                pass
        for name, function in run.TASKS.items():
            if name in ("shell.minimize", "shell.overview"):
                continue        # they take pictures, and wait
            with self.subTest(name), mock.patch.object(run.Task, "check", look), mock.patch.object(run.Task, "need", look), \
                    mock.patch.object(run.time, "sleep"):
                function(run.Task(Pretend(), name, options()))

    def test_menu_entries_are_the_apps_own(self):
        class Listening(run.Paper):
            dry = True
        wanted = set()

        def choose(window, *path):
            wanted.add((window.name, path))
        with mock.patch.object(run.App, "choose", choose), contextlib.redirect_stdout(io.StringIO()):
            for name, function in run.TASKS.items():
                function(run.Task(Listening(), name, options()))
        self.assertGreater(len(wanted), 50)
        for app, path in sorted(wanted):
            text = (run.REPO / "apps" / QML.get(app, app) / "qml/AppMenuBar.qml").read_text(encoding="utf-8")
            if app == "settings" and path[0] == "View":
                text += (run.REPO / "apps/settings/qml/Main.qml").read_text(encoding="utf-8")
            for label in path:
                pattern = label[2:-1] if label.startswith("/^") else re.escape(label)
                self.assertRegex(text, rf'"{pattern}', f"{app}: {' > '.join(path)}")

    def test_lists_name_the_tasks(self):
        named = set()
        for path in (run.HERE / "expect").glob("*.md"):
            text = path.read_text(encoding="utf-8")
            here = set(re.findall(r"^- `([a-z-]+\.[a-z-]+)`", text, re.M))
            self.assertTrue(here, path.name)
            self.assertEqual({t.split(".")[0] for t in here}, {path.stem}, path.name)
            self.assertIn("## By hand", text, path.name)
            named |= here
        self.assertEqual(named, set(run.TASKS))


if __name__ == "__main__":
    unittest.main()
