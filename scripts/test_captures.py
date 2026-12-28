"""Synthetic frames for the private KWin screenshot checks."""
from pathlib import Path
import runpy
import tempfile
import unittest

try:
    from PIL import Image
except ImportError:
    Image = None


@unittest.skipIf(Image is None, "visual tests require Pillow")
class CaptureTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        script = Path(__file__).resolve().parents[1] / "tools/build/check-captures.py"
        self.check = runpy.run_path(str(script))["check"]
        self.frame("desktop", "black")
        self.frame("toggleSearch", "red")
        self.frame("toggleApps", "green")

    def frame(self, name, color, box=(500, 250, 1000, 600)):
        image = Image.new("RGB", (1440, 900))
        image.paste(color, box)
        image.save(self.root / (name + ".png"), compress_level=1)

    def test_late_widgets_do_not_pass_for_an_app(self):
        self.frame("files", "white", (20, 40, 350, 380))
        with self.assertRaisesRegex(ValueError, "no visible content"):
            self.check(self.root, ["files"])

    def test_previous_window_did_not_close(self):
        self.frame("files", "green")
        with self.assertRaisesRegex(ValueError, "duplicated"):
            self.check(self.root, ["files"])

    def test_missing_pane_from_manifest(self):
        self.frame("settings", "blue")
        manifest = self.root / "manifest.json"
        manifest.write_text('[{"title":"One"},{"title":"Two"}]')
        (self.root / "panes").mkdir()
        (self.root / "panes/titles").write_text("One\n")
        with self.assertRaisesRegex(ValueError, "capture list differs"):
            self.check(self.root, ["settings"], manifest)

    def test_desktop_instead_of_pane(self):
        self.frame("settings", "blue")
        (self.root / "panes").mkdir()
        (self.root / "panes/titles").write_text("One\n")
        self.frame("panes/One", "black")
        with self.assertRaisesRegex(ValueError, "no visible Settings window"):
            self.check(self.root, ["settings"])

    def test_same_pane_with_different_sidebar(self):
        self.frame("settings", "blue")
        (self.root / "panes").mkdir()
        (self.root / "panes/titles").write_text("One\nTwo\n")
        self.frame("panes/One", "red", (350, 200, 540, 400))
        self.frame("panes/Two", "green", (350, 200, 540, 400))
        with self.assertRaisesRegex(ValueError, "Two duplicated One"):
            self.check(self.root, ["settings"])


if __name__ == "__main__":
    unittest.main()
