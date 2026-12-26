import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSConsole

// Console's menus, for the menu bar along the top of the screen: Console, File, Edit, View,
// Action, Window and Help, ⌃ being Ctrl.
Platform.MenuBar {
    id: bar

    required property var host

    Platform.Menu {
        title: "Console"
        Platform.MenuItem { text: "About Console"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
        Platform.MenuItem { text: "Save As…"; shortcut: "Ctrl+Shift+S"; onTriggered: bar.host.saveAs() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.host.copySelected() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.host.focusSearch() }
    }

    Platform.Menu {
        title: "View"
        Platform.MenuItem {
            text: bar.host.sidebarShown ? "Hide Sidebar" : "Show Sidebar"
            shortcut: "Ctrl+Alt+S"
            onTriggered: bar.host.sidebarShown = !bar.host.sidebarShown
        }
        Platform.MenuItem {
            text: bar.host.detailShown ? "Hide Info" : "Show Info"
            shortcut: "Ctrl+I"
            onTriggered: bar.host.detailShown = !bar.host.detailShown
        }
        Platform.MenuSeparator {}
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "All Messages"; checkable: true; checked: !journal.errorsOnly; onTriggered: { journal.errorsOnly = false; checked = Qt.binding(() => !journal.errorsOnly); } }
        Platform.MenuItem { text: "Errors and Faults"; checkable: true; checked: journal.errorsOnly; onTriggered: { journal.errorsOnly = true; checked = Qt.binding(() => journal.errorsOnly); } }
    }

    Platform.Menu {
        title: "Action"
        Platform.MenuItem {
            text: journal.streaming ? "Pause" : "Start Streaming"
            shortcut: "Ctrl+E"
            onTriggered: bar.host.toggleStreaming()
        }
        Platform.MenuItem { text: "Jump to Now"; shortcut: "Ctrl+J"; onTriggered: bar.host.goToNow() }
        Platform.MenuItem { text: "Clear"; shortcut: "Ctrl+K"; onTriggered: journal.clear() }
        Platform.MenuItem { text: "Reload"; shortcut: "Ctrl+R"; enabled: bar.host.view !== "device"; onTriggered: bar.host.reload() }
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
        Platform.MenuItem { text: "Console Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn't available for Console."
        buttons: ["OK"]
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        iconSource: "image://icon/org.waveos.Console"
        title: "Console"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
    }
}
