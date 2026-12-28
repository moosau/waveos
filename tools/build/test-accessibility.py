"""Inspect real Qt controls over AT-SPI on a disposable X display and session bus."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time


def main():
    if sys.argv[1:] != ["--private"]:
        if set(sys.argv[1:]) - {"--scaled", "--rtl"}:
            raise SystemExit("usage: test-accessibility.py [--scaled] [--rtl]")
        with tempfile.TemporaryDirectory() as temporary:
            env = dict(PATH="/usr/bin:/bin", LANG="C.UTF-8", HOME=temporary,
                       XDG_RUNTIME_DIR=temporary, QT_QPA_PLATFORM="xcb",
                       WAVE_TEST_RTL="1" if "--rtl" in sys.argv else "0",
                       QT_SCALE_FACTOR="1.25" if "--scaled" in sys.argv else "1",
                       QT_LINUX_ACCESSIBILITY_ALWAYS_ON="1", QT_QUICK_BACKEND="software",
                       DBUS_SYSTEM_BUS_ADDRESS=f"unix:path={temporary}/no-system-bus")
            subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 1600x1000x24 -nolisten tcp",
                            "dbus-run-session", "--", sys.executable, __file__, "--private"],
                           check=True, env=env, timeout=100)
        return
    import gi
    gi.require_version("Atspi", "2.0")
    from gi.repository import Atspi
    import cairo
    home = Path.home()
    if home != Path(os.environ["XDG_RUNTIME_DIR"]) or (home / "Documents").exists():
        raise RuntimeError("Tests require an isolated temporary home")
    folder = home / "Documents"
    folder.mkdir()
    (home / "Pictures").mkdir()
    destination = "Destination - " + "مجموعة الصور " * 6 + ".txt"
    album = "Urlaubsfotografien und Familienerinnerungen " + "مجموعة الصور " * 5
    (home / "Pictures" / album).mkdir()
    (home / "Pictures" / album / destination).touch()
    sample = folder / "Sample.pdf"
    with cairo.PDFSurface(str(sample), 360, 480) as surface:
        pen = cairo.Context(surface)
        pen.set_font_size(18)
        for title in ("Opening page", "Final page"):
            pen.move_to(30, 80)
            pen.show_text(title)
            pen.show_page()
    Atspi.init()
    desktop = Atspi.get_desktop(0)

    def nodes(obj, depth=0):
        if depth > 20:
            return
        yield obj
        for i in range(obj.get_child_count()):
            child = obj.get_child_at_index(i)
            if child:
                yield from nodes(child, depth + 1)

    def find(predicate):
        until = time.monotonic() + 12
        while time.monotonic() < until:
            desktop.clear_cache()
            for obj in nodes(desktop):
                obj.clear_cache()
                if predicate(obj):
                    return obj
            time.sleep(0.2)
        raise AssertionError([(item.get_role_name(), item.get_name()) for item in nodes(desktop) if item.get_name()][:65])

    def press(name):
        item = find(lambda obj: obj.get_name() == name and obj.get_action_iface())
        actions = [item.get_action_name(i).lower() for i in range(item.get_n_actions())]
        print(name, item.get_role_name(), actions, flush=True)
        if "press" not in actions or not item.do_action(actions.index("press")):
            raise AssertionError(f"No working press action in {actions}")
        time.sleep(0.6)

    def keys(*sequence):
        subprocess.run(["xdotool", "key", "--delay", "110", *sequence], check=True)
        time.sleep(0.5)

    def focus(pid):
        windows = subprocess.check_output(["xdotool", "search", "--onlyvisible", "--pid", str(pid)]).split()
        subprocess.run(["xdotool", "windowfocus", "--sync", windows[0]], check=True)

    for app in ("files", "preview"):
        direction = ["-reverse"] if os.environ["WAVE_TEST_RTL"] == "1" else []
        process = subprocess.Popen(["/usr/bin/waveos-" + app, *direction, folder if app == "files" else sample])
        try:
            if app == "files":
                find(lambda obj: obj.get_name() == sample.name and obj.get_role() == Atspi.Role.LIST_ITEM)
                focus(process.pid)
                keys("Home")
                find(lambda obj: obj.get_name() == sample.name and obj.get_state_set().contains(Atspi.StateType.SELECTED))
                keys("F2")
                find(lambda obj: obj.get_name() == "Rename Sample.pdf"
                     and obj.get_state_set().contains(Atspi.StateType.EDITABLE))
                keys("r", "e", "n", "a", "m", "e", "d", "Return")
                sample = folder / "renamed.pdf"
                find(lambda obj: obj.get_name() == sample.name and obj.get_role() == Atspi.Role.LIST_ITEM)
                if not sample.is_file():
                    raise AssertionError("Rename failed")
                print("Keyboard rename verified", flush=True)
                for mode in ("List", "Columns", "Gallery", "Icons"):
                    press(mode)
                    find(lambda obj: obj.get_name() == mode and obj.get_state_set().contains(Atspi.StateType.CHECKED))
                    find(lambda obj: obj.get_name() == sample.name and obj.get_role() == Atspi.Role.LIST_ITEM)
                keys("ctrl+t")
                find(lambda obj: obj.get_role() == Atspi.Role.PAGE_TAB and obj.get_name() == "Documents")
                keys("ctrl+w")
                find(lambda obj: obj.get_name() == sample.name and obj.get_role() == Atspi.Role.LIST_ITEM)
                print("Keyboard tab restoration verified", flush=True)
                keys("ctrl+k")
                find(lambda obj: obj.get_name() == "Server address")
                find(lambda obj: obj.get_name() == "Browse" and obj.get_action_iface())
                keys("Escape")
                keys("ctrl+shift+g")
                find(lambda obj: obj.get_name() == "Folder path")
                keys("period", "period", "slash", "p", "i", "c")
                find(lambda obj: obj.get_name() == str(home / "Pictures"))
                keys("Down", "Return")
                find(lambda obj: obj.get_name() == album)
                print("Destination sheets and keyboard completion verified", flush=True)
                press("Pictures")
            else:
                find(lambda obj: "page 1 of 2" in obj.get_name().lower())
                focus(process.pid)
                press("Page 2")
            if app == "preview":
                find(lambda obj: "page 2 of 2" in obj.get_name().lower())
                keys("ctrl+d", "ctrl+alt+5", "ctrl+alt+Up")
                find(lambda obj: "page 1 of 2" in obj.get_name().lower())
                press("Bookmark, page 2")
                find(lambda obj: "page 2 of 2" in obj.get_name().lower())
                keys("ctrl+alt+2", "ctrl+alt+6")
                find(lambda obj: obj.get_name() == "Page 1" and obj.get_role() == Atspi.Role.LIST_ITEM)
                keys("Home", "Return")
                find(lambda obj: "page 1 of 2" in obj.get_name().lower())
                print("Keyboard contact sheet verified", flush=True)
                keys("ctrl+f", "p", "a", "g", "e")
                find(lambda obj: obj.get_name() == "2 matches")
                find(lambda obj: obj.get_name() == "Found on 2 pages")
                press("Page Order")
                press("Search Rank")
                result = find(lambda obj: obj.get_name().startswith("Page 2,") and obj.get_action_iface())
                press(result.get_name())
                find(lambda obj: "page 2 of 2" in obj.get_name().lower())
                keys("ctrl+shift+g")
                find(lambda obj: "page 1 of 2" in obj.get_name().lower())
                keys("ctrl+g")
                find(lambda obj: "page 2 of 2" in obj.get_name().lower())
                press("Previous match")
                find(lambda obj: "page 1 of 2" in obj.get_name().lower())
                press("Next match")
                find(lambda obj: "page 2 of 2" in obj.get_name().lower())
                press("Done")
                find(lambda obj: obj.get_name() == "Page 2" and obj.get_action_iface())
                print("Page summaries, match controls, Done and both Find shortcuts verified", flush=True)
            else:
                find(lambda obj: obj.get_name() == album and obj.get_role() == Atspi.Role.LIST_ITEM)
                keys("Home", "ctrl+o")
                find(lambda obj: obj.get_name() == destination)
                print("Long multilingual folder opened", flush=True)
            print(app, "activation verified")
        finally:
            process.terminate()
            process.wait(timeout=5)


if __name__ == "__main__":
    main()
