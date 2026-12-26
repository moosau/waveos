import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSReminders

// Reminders' menus, for the menu bar along the top of the screen: Reminders, File, Edit,
// View, Window and Help, ⌃ standing for ⌘. What WaveOS's Reminders cannot do (Undo,
// printing, templates, sharing) is listed where it belongs and greyed out.
Platform.MenuBar {
    id: bar

    required property var host
    required property var prefs
    required property var lists

    Platform.Menu {
        title: "Reminders"
        Platform.MenuItem { text: "About Reminders"; onTriggered: bar.aboutAlert.open() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Settings…"; shortcut: "Ctrl+,"; enabled: false }
        Platform.MenuItem { text: "Add Account…"; onTriggered: bar.host.accountSheetItem.start() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "New Reminder"; shortcut: "Ctrl+N"; onTriggered: bar.host.newReminder() }
        Platform.MenuItem { text: "New List"; shortcut: "Ctrl+Shift+N"; onTriggered: bar.host.listSheet.create() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Print…"; shortcut: "Ctrl+P"; enabled: false }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: false }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: false }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Delete"; enabled: bar.host.selectedUid !== ""; onTriggered: bar.host.removeSelected() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Indent Reminder"; shortcut: "Ctrl+]"; enabled: bar.host.selectedUid !== ""; onTriggered: bar.host.indent(1) }
        Platform.MenuItem { text: "Outdent Reminder"; shortcut: "Ctrl+["; enabled: bar.host.selectedUid !== ""; onTriggered: bar.host.indent(-1) }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Find"
            shortcut: "Ctrl+F"
            onTriggered: bar.host.searchField.forceActiveFocus()
        }
    }

    Platform.Menu {
        title: "View"
        Platform.MenuItem {
            text: bar.prefs.sidebarShown ? "Hide Sidebar" : "Show Sidebar"
            shortcut: "Ctrl+Alt+S"
            onTriggered: bar.prefs.sidebarShown = !bar.prefs.sidebarShown
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Today"; shortcut: "Ctrl+1"; onTriggered: bar.host.choose("today") }
        Platform.MenuItem { text: "Scheduled"; shortcut: "Ctrl+2"; onTriggered: bar.host.choose("scheduled") }
        Platform.MenuItem { text: "All"; shortcut: "Ctrl+3"; onTriggered: bar.host.choose("all") }
        Platform.MenuItem { text: "Flagged"; shortcut: "Ctrl+4"; onTriggered: bar.host.choose("flagged") }
        Platform.MenuItem { text: "Completed"; shortcut: "Ctrl+5"; onTriggered: bar.host.choose("completed") }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Show Completed"
            checkable: true
            checked: bar.prefs.showCompleted
            onTriggered: bar.prefs.showCompleted = !bar.prefs.showCompleted
        }
        Platform.MenuItem { text: "Refresh"; shortcut: "Ctrl+R"; onTriggered: bar.host.refreshAll() }
    }

    Platform.Menu {
        title: "Window"
        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized()
        }
    }

    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Reminders Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn't available for Reminders."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Reminders"
        title: "Reminders"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
