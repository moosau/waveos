import QtQuick
import WaveOS.Design
import WaveOSSettings

// A page of Accessibility's list (Zoom, Display, Keyboard, ...), opened from its row with
// Back to the list, as WaveOS opens them. Its switches are the settings the programs
// that do them read: KWin's effects and animation speed, kaccess's keys, bell and screen
// reader.
Pane {
    function effect(name) {
        return prefs.revision >= 0 && prefs.read("kwinrc", "Plugins", name + "Enabled", false) === true;
    }
    function setEffect(name, on) {
        prefs.write("kwinrc", "Plugins", name + "Enabled", on);
        prefs.reconfigureWindowManager();
    }
    function access(group, key) {
        return prefs.revision >= 0 && prefs.read("kaccessrc", group, key, false) === true;
    }
    function setAccess(group, key, on) {
        prefs.write("kaccessrc", group, key, on);
        // kaccess reads its settings when started; started again it takes the new ones.
        prefs.start("kaccess");
    }
}
