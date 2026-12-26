"""Tests that desktop/forget-old-names.py moves an account's old settings to WaveOS's new
names and leaves everything else alone, on made-up home folders. test_release.py runs them.

The global shortcuts are tried with a stand-in for KDE's kreadconfig6/kwriteconfig6, which
make up the file's values in memory; the other files are written for real.
"""
import importlib.machinery
import importlib.util
import json
import os
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE.parent / "desktop" / "forget-old-names.py"


def section(text, name):
    lines = text.splitlines()
    try:
        head = next(i for i, line in enumerate(lines) if line.strip() == "[%s]" % name)
    except StopIteration:
        return None
    end = next((j for j in range(head + 1, len(lines))
                if lines[j].strip().startswith("[") and lines[j].strip().endswith("]")), len(lines))
    return [line for line in lines[head + 1:end] if line.strip()]


class Forgetting(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="waveos-forget-test-"))
        self.addCleanup(lambda: __import__("shutil").rmtree(self.root, ignore_errors=True))
        self.home = self.root / "home"
        self.config = self.home / ".config"
        self.data = self.home / ".local" / "share"
        self.cache = self.home / ".cache"
        for folder in (self.config, self.data, self.cache):
            folder.mkdir(parents=True)
        self.mod = self.load()

    def load(self):
        env = {"HOME": str(self.home), "XDG_CONFIG_HOME": str(self.config),
               "XDG_DATA_HOME": str(self.data), "XDG_CACHE_HOME": str(self.cache)}
        saved = {key: os.environ.get(key) for key in env}
        os.environ.update(env)
        try:
            loader = importlib.machinery.SourceFileLoader("forget_old_names_under_test", str(SCRIPT))
            spec = importlib.util.spec_from_loader(loader.name, loader)
            module = importlib.util.module_from_spec(spec)
            loader.exec_module(module)
            return module
        finally:
            for key, value in saved.items():
                if value is None:
                    os.environ.pop(key, None)
                else:
                    os.environ[key] = value

    def write(self, path, text):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")
        return path

    def cannot_symlink(self):
        try:
            (self.root / "probe-link").symlink_to(self.root, target_is_directory=True)
        except (OSError, NotImplementedError):
            self.skipTest("links cannot be made here")
        (self.root / "probe-link").unlink()

    # Global shortcuts, with KConfig's tools stood in for.

    def test_shortcuts_move_give_defaults_and_second_run_changes_nothing(self):
        absent = self.mod.ABSENT
        store = {
            ("kwin", "WaveOS Mission Control"): "Ctrl+Up,none,Overview from old",
            ("kwin", "WaveOS Mission Control (F3)"): "Ctrl+F3,none,Old F3",
            ("kwin", "WaveOS Overview (F3)"): "F3,none,Overview from F3",
            ("kwin", "WaveOS App Exposé"): "Ctrl+Down,none,Old app windows",
            ("kwin", "WaveOS App Windows"): "none,none,App Windows: the front app's windows",
            ("kwin", "WaveOS Spotlight"): "Meta+Space,none,Search",
            ("kwin", "WaveOS Spotlight (Alt)"): "Alt+Space,none,Search alt",
            ("kwin", "WaveOS Search (Alt)"): "none,none,Search from the key beside the space bar",
        }
        writes = []
        deletes = []

        def read(key):
            return store.get(("kwin", key), absent)

        def write(key, value):
            writes.append((key, value))
            store[("kwin", key)] = value

        def delete(key):
            deletes.append(key)
            store.pop(("kwin", key), None)

        self.mod.migrate_shortcuts(read, write, delete, available=True)
        self.assertEqual(store[("kwin", "WaveOS Overview")], "Ctrl+Up,none,Overview")
        self.assertEqual(store[("kwin", "WaveOS Overview (F3)")], "F3,none,Overview from F3")
        self.assertEqual(store[("kwin", "WaveOS App Windows")], "Ctrl+Down,none,App Windows: the front app's windows")
        self.assertEqual(store[("kwin", "WaveOS Search")], "Meta+Space,none,Search")
        self.assertEqual(store[("kwin", "WaveOS Search (Alt)")],
                         "Alt+Space,none,Search from the key beside the space bar")
        # Absent old and new: the new action gets its default.
        self.assertEqual(store[("kwin", "WaveOS Overview (key)")],
                         "Launch (C),none,Overview from the keyboard's own key")
        for old in ("WaveOS Mission Control", "WaveOS Mission Control (F3)", "WaveOS Mission Control (key)",
                    "WaveOS App Exposé", "WaveOS Spotlight", "WaveOS Spotlight (Alt)"):
            self.assertNotIn(("kwin", old), store)

        writes.clear()
        deletes.clear()
        before = dict(store)
        self.mod.migrate_shortcuts(read, write, delete, available=True)
        self.assertEqual(writes, [])
        self.assertEqual(deletes, [])
        self.assertEqual(store, before)

    def test_shortcuts_disabled_old_key_copies_disabled(self):
        absent = self.mod.ABSENT
        store = {("kwin", "WaveOS Spotlight"): "none,none,old"}
        self.mod.migrate_shortcuts(
            lambda key: store.get(("kwin", key), absent),
            lambda key, value: store.__setitem__(("kwin", key), value),
            lambda key: store.pop(("kwin", key), None), available=True)
        self.assertEqual(store[("kwin", "WaveOS Search")], "none,none,Search")
        self.assertNotIn(("kwin", "WaveOS Spotlight"), store)

    # The shell's own settings file.

    def test_shellrc_spotlight_group_and_menu_bar_key(self):
        path = self.write(self.config / "waveosshellrc",
                          "[General]\nTheme=waveos\n"
                          "[MenuBar]\nShowBackground=true\nSpotlight=false\nRecentItems=5\n"
                          "[Spotlight]\nSearchContents=false\nFileNames=false\n"
                          "[Other]\nX=1\n")
        self.mod.migrate_shell_settings()
        text = path.read_text(encoding="utf-8")
        self.assertNotIn("[Spotlight]", text)
        self.assertIn("SearchContents=false", section(text, "Search"))
        self.assertIn("FileNames=false", section(text, "Search"))
        menu = section(text, "MenuBar")
        self.assertIn("Search=false", menu)
        self.assertNotIn("Spotlight=false", menu)
        self.assertIn("ShowBackground=true", menu)
        self.assertIn("RecentItems=5", menu)
        self.assertEqual(section(text, "Other"), ["X=1"])
        self.mod.migrate_shell_settings()
        self.assertEqual(path.read_text(encoding="utf-8"), text)

    def test_shellrc_keeps_new_values_when_both_are_there(self):
        path = self.write(self.config / "waveosshellrc",
                          "[MenuBar]\nSpotlight=false\nSearch=true\n"
                          "[Search]\nSearchContents=true\n"
                          "[Spotlight]\nSearchContents=false\nHistoryCleared=2026-11-01\n")
        self.mod.migrate_shell_settings()
        text = path.read_text(encoding="utf-8")
        self.assertNotIn("[Spotlight]", text)
        menu = section(text, "MenuBar")
        self.assertIn("Search=true", menu)
        self.assertNotIn("Spotlight=false", menu)
        search = section(text, "Search")
        self.assertIn("SearchContents=true", search)
        self.assertIn("HistoryCleared=2026-11-01", search)

    # Control Center's layout.

    def test_control_center_mission_becomes_overview(self):
        path = self.write(self.config / "waveos" / "controlcenter.json",
                          json.dumps({"controls": ["network", "mission", "future", "battery"],
                                      "sizes": {"mission": "2x1", "network": "2x1", "future": "1x1"}}))
        self.mod.migrate_control_center()
        layout = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(layout["controls"], ["network", "overview", "future", "battery"])
        self.assertEqual(layout["sizes"], {"overview": "2x1", "network": "2x1", "future": "1x1"})
        once = path.read_text(encoding="utf-8")
        self.mod.migrate_control_center()
        self.assertEqual(path.read_text(encoding="utf-8"), once)

    def test_control_center_both_ids_keep_overview(self):
        path = self.write(self.config / "waveos" / "controlcenter.json",
                          json.dumps({"controls": ["mission", "overview", "network"],
                                      "sizes": {"mission": "1x1", "overview": "2x1"}}))
        self.mod.migrate_control_center()
        layout = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(layout["controls"], ["overview", "network"])
        self.assertEqual(layout["sizes"], {"overview": "2x1"})

    # Overview's hot corners.

    def test_hot_corners_move_to_the_new_effect_group(self):
        path = self.write(self.config / "kwinrc",
                          "[Plugins]\nwaveos_missioncontrolEnabled=true\n"
                          "[Effect-waveos_missioncontrol]\nBorderActivate=1,7\nTouchBorderActivate=3\n"
                          "[Other]\nA=b\n")
        self.mod.migrate_hot_corners()
        text = path.read_text(encoding="utf-8")
        self.assertNotIn("[Effect-waveos_missioncontrol]", text)
        group = section(text, "Effect-waveos_overview")
        self.assertIn("BorderActivate=1,7", group)
        self.assertIn("TouchBorderActivate=3", group)
        self.assertIn("waveos_missioncontrolEnabled=true", section(text, "Plugins"))
        self.assertEqual(section(text, "Other"), ["A=b"])
        self.mod.migrate_hot_corners()
        self.assertEqual(path.read_text(encoding="utf-8"), text)

    def test_hot_corners_keep_values_already_in_the_new_group(self):
        path = self.write(self.config / "kwinrc",
                          "[Effect-waveos_missioncontrol]\nBorderActivate=1,7\nTouchBorderActivate=3\n"
                          "[Effect-waveos_overview]\nBorderActivate=5\n")
        self.mod.migrate_hot_corners()
        text = path.read_text(encoding="utf-8")
        self.assertNotIn("[Effect-waveos_missioncontrol]", text)
        group = section(text, "Effect-waveos_overview")
        self.assertIn("BorderActivate=5", group)
        self.assertNotIn("BorderActivate=1,7", group)
        self.assertIn("TouchBorderActivate=3", group)

    def test_hot_corners_alone_touch_nothing_else(self):
        self.write(self.config / "kwinrc", "[Effect-waveos_missioncontrol]\nBorderActivate=1\n")
        shellrc = self.write(self.config / "waveosshellrc", "[Spotlight]\nSearchContents=false\n")
        before = shellrc.read_text(encoding="utf-8")
        self.assertEqual(self.mod.main(["--hot-corners"]), 0)
        self.assertIn("[Effect-waveos_overview]", (self.config / "kwinrc").read_text(encoding="utf-8"))
        self.assertEqual(shellrc.read_text(encoding="utf-8"), before)

    def test_layout_moves_corners_before_reconfiguring_the_window_manager(self):
        text = (HERE.parent / "desktop" / "apply-layout.sh").read_text(encoding="utf-8")
        self.assertLess(text.index("--hot-corners"), text.index("org.kde.KWin.reconfigure"))

    # The wallpaper.

    def test_dynamic_wallpaper_is_renamed_and_a_photo_called_tahoe_is_not(self):
        path = self.write(self.config / "waveos" / "wallpaper.json", json.dumps({
            "choice": {"kind": "dynamic", "name": "Tahoe",
                       "light": "/usr/share/waveos/wallpapers/Tahoe/6016x6016.jpg",
                       "dark": "/usr/share/waveos/wallpapers/Tahoe/6016x6016-dark.jpg"},
            "spaces": {"a": {"kind": "photo", "name": "Tahoe", "file": "/home/user/Pictures/Tahoe.jpg"}},
            "screenSaverMinutes": 7,
        }))
        self.mod.migrate_wallpaper()
        settings = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(settings["choice"]["name"], "Wave")
        self.assertIn("/usr/share/waveos/wallpapers/Wave/", settings["choice"]["light"])
        self.assertIn("/usr/share/waveos/wallpapers/Wave/", settings["choice"]["dark"])
        self.assertEqual(settings["spaces"]["a"]["name"], "Tahoe")
        self.assertEqual(settings["screenSaverMinutes"], 7)

    def test_photo_or_video_called_tahoe_is_left_untouched(self):
        for kind in ("photo", "video"):
            path = self.write(self.config / "waveos" / "wallpaper.json", json.dumps({
                "choice": {"kind": kind, "name": "Tahoe", "file": "/home/user/Pictures/Tahoe.jpg"},
                "screenSaverMinutes": 7,
            }))
            once = path.read_text(encoding="utf-8")
            before = path.stat().st_mtime_ns
            self.mod.migrate_wallpaper()
            self.assertEqual(path.read_text(encoding="utf-8"), once)
            self.assertEqual(path.stat().st_mtime_ns, before)

    def test_aerial_choice_and_its_files_go(self):
        wallpaper = json.dumps({
            "choice": {"kind": "aerial",
                       "file": "/usr/share/waveos/wallpapers/aerials/00BA71CD-2C54-415A-A68A-8358E677D750.mov",
                       "still": str(self.data / "waveos" / "wallpapers" / "stills"
                                    / "00BA71CD-2C54-415A-A68A-8358E677D750.jpg")},
            "screenSaverMinutes": 5,
        })
        path = self.write(self.config / "waveos" / "wallpaper.json", wallpaper)
        still = self.write(self.data / "waveos" / "wallpapers" / "stills"
                           / "00BA71CD-2C54-415A-A68A-8358E677D750.jpg", "still")
        playback = self.write(self.data / "waveos" / "wallpapers" / "playback"
                              / "00BA71CD-2C54-415A-A68A-8358E677D750.mov.mp4", "video")
        aerials = self.data / "waveos" / "wallpapers" / "aerials"
        aerials.mkdir(parents=True)
        (aerials / "x").write_text("x", encoding="utf-8")
        self.mod.migrate_wallpaper()
        settings = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(settings["choice"], {})
        self.assertEqual(settings["screenSaverMinutes"], 5)
        self.assertFalse(still.exists())
        self.assertFalse(playback.exists())
        self.assertFalse(aerials.exists())

    def test_links_in_the_wallpaper_folder_are_removed_not_followed(self):
        self.cannot_symlink()
        outside = self.root / "outside"
        self.write(outside / "keep.txt", "keep")
        user = self.data / "waveos" / "wallpapers"
        user.mkdir(parents=True)
        (user / "aerials").symlink_to(outside, target_is_directory=True)
        self.mod.migrate_wallpaper()
        self.assertFalse((user / "aerials").exists() or (user / "aerials").is_symlink())
        self.assertTrue((outside / "keep.txt").exists())

    # Dock and default-app ids, and the apps' own files.

    def test_dock_and_default_app_ids(self):
        dock = self.write(self.config / "waveosdockrc",
                          "[Dock]\nlaunchers=org.waveos.AppStore.desktop,org.waveos.Finder.desktop\n"
                          "recents=org.waveos.Finder.desktop\n")
        mime = self.write(self.config / "mimeapps.list",
                          "[Default Applications]\ntext/plain=org.waveos.Finder.desktop\n")
        self.mod.migrate_ids()
        self.assertEqual(dock.read_text(encoding="utf-8"),
                         "[Dock]\nlaunchers=org.waveos.Store.desktop,org.waveos.Files.desktop\n"
                         "recents=org.waveos.Files.desktop\n")
        self.assertIn("org.waveos.Files.desktop", mime.read_text(encoding="utf-8"))
        self.assertNotIn("Finder", mime.read_text(encoding="utf-8"))

    def test_old_app_settings_move_and_new_ones_win(self):
        settings = self.config / "waveos"
        self.write(settings / "spotlight.conf", "x=1\n")
        self.write(settings / "waveos-finder.conf", "new=1\n")
        self.write(settings / "waveos-files.conf", "keep=1\n")
        self.mod.migrate_app_settings()
        self.assertFalse((settings / "spotlight.conf").exists())
        self.assertEqual((settings / "search.conf").read_text(encoding="utf-8"), "x=1\n")
        self.assertFalse((settings / "waveos-finder.conf").exists())
        self.assertEqual((settings / "waveos-files.conf").read_text(encoding="utf-8"), "keep=1\n")

    def test_old_cache_link_is_unlinked_not_followed(self):
        self.cannot_symlink()
        outside = self.root / "outside-cache"
        self.write(outside / "keep.txt", "keep")
        cache = self.cache / "waveos"
        cache.mkdir(parents=True)
        (cache / "waveos-finder").symlink_to(outside, target_is_directory=True)
        self.mod.migrate_app_settings()
        self.assertFalse((cache / "waveos-finder").exists() or (cache / "waveos-finder").is_symlink())
        self.assertTrue((outside / "keep.txt").exists())

    def test_browser_old_style_link_is_unlinked_not_followed(self):
        self.cannot_symlink()
        outside = self.root / "outside-browser"
        self.write(outside / "keep.css", "keep")
        profile = self.home / ".mozilla" / "firefox" / "abc.default"
        self.write(profile / "prefs.js", "//")
        chrome = profile / "chrome"
        chrome.mkdir(parents=True)
        (chrome / "waveos-safari").symlink_to(outside, target_is_directory=True)
        self.write(chrome / "safari.css", "old")
        self.mod.forget_old_browser_files()
        self.assertFalse((chrome / "waveos-safari").exists() or (chrome / "waveos-safari").is_symlink())
        self.assertFalse((chrome / "safari.css").exists())
        self.assertTrue((outside / "keep.css").exists())

    def test_a_clean_account_is_not_rewritten(self):
        files = [
            self.write(self.config / "waveosshellrc", "[Search]\nSearchContents=false\n"
                                                      "[MenuBar]\nSearch=false\n"),
            self.write(self.config / "waveos" / "controlcenter.json",
                       json.dumps({"controls": ["network", "overview"], "sizes": {"overview": "2x1"}})),
            self.write(self.config / "kwinrc", "[Effect-waveos_overview]\nBorderActivate=1\n"),
            self.write(self.config / "waveos" / "wallpaper.json",
                       json.dumps({"choice": {"kind": "photo", "name": "Tahoe", "file": "/p/Tahoe.jpg"}})),
            self.write(self.config / "waveosdockrc", "[Dock]\nlaunchers=org.waveos.Store.desktop\n"),
        ]
        for path in files:
            os.utime(path, (1_700_000_000, 1_700_000_000))
        before = {path: (path.read_text(encoding="utf-8"), path.stat().st_mtime_ns) for path in files}
        self.assertEqual(self.mod.main([]), 0)
        for path in files:
            self.assertEqual((path.read_text(encoding="utf-8"), path.stat().st_mtime_ns), before[path], path.name)


if __name__ == "__main__":
    unittest.main()
