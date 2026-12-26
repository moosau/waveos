import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSClock

// The Clock's menus, for the menu bar along the top of the screen (published on the
// session bus, where WaveOS's shell reads it): Clock, File, Edit, View, Window and Help,
// ⌃ standing for ⌘. View chooses the page (⌃1 to ⌃4) and
// the stopwatch's face.
Platform.MenuBar {
    id: bar

    required property var host
    required property var prefs
    // Bound rather than written in the entry, so that Close's is the first shortcut the app has.
    // Qt numbers the first -1, which its menu entries take for none: one that is disabled kept it,
    // had a second when it was enabled again, and every other press of its keys did nothing.
    readonly property string newKeys: "Ctrl+N"

    Platform.Menu {
        title: "Clock"

        Platform.MenuItem { text: "About Clock"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"

        Platform.MenuItem {
            text: bar.prefs.page === Main.World ? "Add City…" : bar.prefs.page === Main.Alarms ? "New Alarm…" : "Start Timer"
            shortcut: bar.newKeys
            enabled: bar.prefs.page !== Main.Stopwatch
            onTriggered: bar.host.add()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; onTriggered: bar.call("cut") }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.call("copy") }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.call("paste") }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.call("selectAll") }
    }

    Platform.Menu {
        title: "View"

        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "World Clock"; shortcut: "Ctrl+1"; checkable: true; checked: bar.prefs.page === Main.World; onTriggered: { bar.host.showPage(Main.World); checked = Qt.binding(() => bar.prefs.page === Main.World); } }
        Platform.MenuItem { text: "Alarms"; shortcut: "Ctrl+2"; checkable: true; checked: bar.prefs.page === Main.Alarms; onTriggered: { bar.host.showPage(Main.Alarms); checked = Qt.binding(() => bar.prefs.page === Main.Alarms); } }
        Platform.MenuItem { text: "Stopwatch"; shortcut: "Ctrl+3"; checkable: true; checked: bar.prefs.page === Main.Stopwatch; onTriggered: { bar.host.showPage(Main.Stopwatch); checked = Qt.binding(() => bar.prefs.page === Main.Stopwatch); } }
        Platform.MenuItem { text: "Timers"; shortcut: "Ctrl+4"; checkable: true; checked: bar.prefs.page === Main.Timers; onTriggered: { bar.host.showPage(Main.Timers); checked = Qt.binding(() => bar.prefs.page === Main.Timers); } }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.prefs.swAnalog ? "Show Digital Stopwatch" : "Show Analog Stopwatch"
            enabled: bar.prefs.page === Main.Stopwatch
            onTriggered: bar.prefs.swAnalog = !bar.prefs.swAnalog
        }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized()
        }
    }

    // Help, always the last menu. WaveOS has no help books, so it says what an app with
    // none says.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Clock Help"; onTriggered: bar.helpAlert.open() }
    }

    function call(name) {
        const item = host.activeFocusItem;
        if (item && typeof item[name] === "function")
            item[name]();
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn't available for Clock."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Clock"
        title: "Clock"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
