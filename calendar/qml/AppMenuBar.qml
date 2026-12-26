import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSCalendar

// Calendar's menus, for the menu bar along the top of the screen: Calendar, File, Edit,
// View, Window and Help, ⌃ standing for ⌘. What WaveOS's Calendar cannot do (Undo,
// printing, the Settings window) is listed where it belongs and greyed out.
Platform.MenuBar {
    id: bar

    required property var host
    required property var prefs
    required property var calendars

    Platform.Menu {
        title: "Calendar"
        Platform.MenuItem { text: "About Calendar"; onTriggered: bar.aboutAlert.open() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Settings…"; shortcut: "Ctrl+,"; enabled: false }
        Platform.MenuItem { text: "Add Account…"; onTriggered: bar.host.accountSheet.start() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem {
            text: "New Event"
            shortcut: "Ctrl+N"
            onTriggered: bar.host.newEvent(null, bar.host.mode === 2)
        }
        Platform.MenuItem { text: "New Calendar"; shortcut: "Ctrl+Alt+N"; onTriggered: bar.host.calendarSheet.create("") }
        Platform.MenuItem { text: "New Calendar Subscription…"; shortcut: "Ctrl+Alt+S"; onTriggered: bar.host.calendarSheet.subscribe() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Import…"; onTriggered: bar.host.calendarSheet.importFile() }
        Platform.MenuItem {
            text: "Export…"
            enabled: bar.host.currentCalendar !== ""
            onTriggered: bar.host.calendarSheet.exportCalendar(bar.calendars.source(bar.host.currentCalendar))
        }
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
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; enabled: false }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; enabled: false }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; enabled: false }
        Platform.MenuItem {
            text: "Delete"
            enabled: bar.host.selectedEvent !== null && !bar.host.selectedEvent.readOnly
            onTriggered: bar.host.remove(bar.host.selectedEvent)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Find"
            shortcut: "Ctrl+F"
            onTriggered: bar.host.searchField.forceActiveFocus()
        }
    }

    Platform.Menu {
        title: "View"
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "By Day"; shortcut: "Ctrl+1"; checkable: true; checked: bar.host.mode === 0; onTriggered: { bar.host.setMode(0); checked = Qt.binding(() => bar.host.mode === 0); } }
        Platform.MenuItem { text: "By Week"; shortcut: "Ctrl+2"; checkable: true; checked: bar.host.mode === 1; onTriggered: { bar.host.setMode(1); checked = Qt.binding(() => bar.host.mode === 1); } }
        Platform.MenuItem { text: "By Month"; shortcut: "Ctrl+3"; checkable: true; checked: bar.host.mode === 2; onTriggered: { bar.host.setMode(2); checked = Qt.binding(() => bar.host.mode === 2); } }
        Platform.MenuItem { text: "By Year"; shortcut: "Ctrl+4"; checkable: true; checked: bar.host.mode === 3; onTriggered: { bar.host.setMode(3); checked = Qt.binding(() => bar.host.mode === 3); } }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Next"; shortcut: "Ctrl+Right"; onTriggered: bar.host.step(1) }
        Platform.MenuItem { text: "Previous"; shortcut: "Ctrl+Left"; onTriggered: bar.host.step(-1) }
        Platform.MenuItem { text: "Go to Today"; shortcut: "Ctrl+T"; onTriggered: bar.host.goToday() }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.prefs.sidebarShown ? "Hide Calendar List" : "Show Calendar List"
            onTriggered: bar.prefs.sidebarShown = !bar.prefs.sidebarShown
        }
        Platform.MenuItem {
            text: bar.prefs.holidaysShown ? "Hide Holidays" : "Show Holidays"
            onTriggered: bar.prefs.holidaysShown = !bar.prefs.holidaysShown
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Refresh Calendars"; shortcut: "Ctrl+R"; onTriggered: bar.host.refreshAll() }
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
        Platform.MenuItem { text: "Calendar Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn't available for Calendar."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Calendar"
        title: "Calendar"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
