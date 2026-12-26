import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSPasswords

// Passwords' menus, for the menu bar along the top of the screen (published on the session
// bus, where WaveOS's shell reads it, as the other apps'): Passwords, File, Edit, View,
// Window and Help, ⌃ being Ctrl. The first menu, named as the app is, is the one under the
// app's name in the bar.
Platform.MenuBar {
    id: bar

    required property var host
    required property var prefs
    // Bound rather than written in the entry, so that Close's is the first shortcut the app has.
    // Qt numbers the first -1, which its menu entries take for none: one that is disabled kept it,
    // had a second when it was enabled again, and every other press of its keys did nothing.
    readonly property string newKeys: "Ctrl+N"
    readonly property string lockKeys: "Ctrl+L"

    readonly property bool open: Keyring.unlocked

    Platform.Menu {
        title: "Passwords"

        Platform.MenuItem { text: "About Passwords"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"

        Platform.MenuItem { text: "New Password"; shortcut: bar.newKeys; enabled: bar.open; onTriggered: bar.host.addEntry() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Import Passwords…"; enabled: bar.open; onTriggered: bar.host.importPasswords() }
        Platform.MenuItem { text: "Export All Passwords to File…"; enabled: bar.open; onTriggered: bar.host.exportPasswords() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Lock Passwords"; shortcut: bar.lockKeys; enabled: bar.open; onTriggered: bar.host.lock() }
        Platform.MenuItem { text: "Close Window"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.cut ? bar.host.activeFocusItem.cut() : null }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.copy ? bar.host.activeFocusItem.copy() : null }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.paste ? bar.host.activeFocusItem.paste() : null }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.selectAll ? bar.host.activeFocusItem.selectAll() : null }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.host.editing ? "Done" : "Edit"
            shortcut: "Ctrl+E"
            enabled: bar.open && bar.host.current !== null && bar.host.category !== "wifi"
            onTriggered: bar.host.editing = !bar.host.editing
        }
        Platform.MenuItem { text: "Delete"; enabled: bar.open && bar.host.current !== null && bar.host.category !== "wifi"; onTriggered: bar.host.deleteEntry() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; enabled: bar.open; onTriggered: bar.host.focusSearch() }
    }

    Platform.Menu {
        title: "View"

        Platform.MenuItem { text: "All"; shortcut: "Ctrl+1"; enabled: bar.open; onTriggered: bar.host.choose("all") }
        Platform.MenuItem { text: "Codes"; shortcut: "Ctrl+2"; enabled: bar.open; onTriggered: bar.host.choose("codes") }
        Platform.MenuItem { text: "Wi-Fi"; shortcut: "Ctrl+3"; enabled: bar.open; onTriggered: bar.host.choose("wifi") }
        Platform.MenuItem { text: "Security"; shortcut: "Ctrl+4"; enabled: bar.open; onTriggered: bar.host.choose("security") }
        Platform.MenuItem { text: "Deleted"; shortcut: "Ctrl+5"; enabled: bar.open; onTriggered: bar.host.choose("deleted") }
        Platform.MenuSeparator {}
        Platform.Menu {
            title: "Sort By"
            enabled: bar.open
            // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
            Platform.MenuItem { text: "Title"; checkable: true; checked: bar.prefs.sortBy === "title"; onTriggered: { bar.prefs.sortBy = "title"; checked = Qt.binding(() => bar.prefs.sortBy === "title"); } }
            Platform.MenuItem { text: "Website"; checkable: true; checked: bar.prefs.sortBy === "website"; onTriggered: { bar.prefs.sortBy = "website"; checked = Qt.binding(() => bar.prefs.sortBy === "website"); } }
            Platform.MenuItem { text: "Date Created"; checkable: true; checked: bar.prefs.sortBy === "created"; onTriggered: { bar.prefs.sortBy = "created"; checked = Qt.binding(() => bar.prefs.sortBy === "created"); } }
            Platform.MenuItem { text: "Date Edited"; checkable: true; checked: bar.prefs.sortBy === "modified"; onTriggered: { bar.prefs.sortBy = "modified"; checked = Qt.binding(() => bar.prefs.sortBy === "modified"); } }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: "Ascending"; checkable: true; checked: bar.prefs.ascending; onTriggered: { bar.prefs.ascending = true; checked = Qt.binding(() => bar.prefs.ascending); } }
            Platform.MenuItem { text: "Descending"; checkable: true; checked: !bar.prefs.ascending; onTriggered: { bar.prefs.ascending = false; checked = Qt.binding(() => !bar.prefs.ascending); } }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.prefs.sidebarShown ? "Hide Sidebar" : "Show Sidebar"
            shortcut: "Ctrl+Alt+S"
            enabled: bar.open
            onTriggered: bar.prefs.sidebarShown = !bar.prefs.sidebarShown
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

        Platform.MenuItem { text: "Passwords Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn't available for Passwords."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        iconSource: "image://icon/org.waveos.Passwords"
        title: "Passwords"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
