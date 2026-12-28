import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSActivityMonitor

// Activity Monitor's menus, for the menu bar along the top of the screen (published on the
// session bus, where WaveOS's shell reads it): Activity Monitor, File, Edit, View, Window and
// Help, ⌃ being Ctrl. View chooses which processes are listed, the
// tab (⌃1 to ⌃5) and how often the figures are looked at again, and has the selected
// process's commands.
Platform.MenuBar {
    id: bar

    required property var host
    required property var prefs

    Platform.Menu {
        title: "Activity Monitor"
        Platform.MenuItem { text: "About Activity Monitor"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.host.focusSearch() }
    }

    Platform.Menu {
        title: "View"

        Platform.MenuItem { text: "All Processes"; checkable: true; checked: monitor.filter === 0; onTriggered: { bar.host.setFilter(0); checked = Qt.binding(() => monitor.filter === 0); } }
        Platform.MenuItem { text: "All Processes, Hierarchically"; checkable: true; checked: monitor.filter === 1; onTriggered: { bar.host.setFilter(1); checked = Qt.binding(() => monitor.filter === 1); } }
        Platform.MenuItem { text: "My Processes"; checkable: true; checked: monitor.filter === 2; onTriggered: { bar.host.setFilter(2); checked = Qt.binding(() => monitor.filter === 2); } }
        Platform.MenuItem { text: "System Processes"; checkable: true; checked: monitor.filter === 3; onTriggered: { bar.host.setFilter(3); checked = Qt.binding(() => monitor.filter === 3); } }
        Platform.MenuItem { text: "Other User Processes"; checkable: true; checked: monitor.filter === 4; onTriggered: { bar.host.setFilter(4); checked = Qt.binding(() => monitor.filter === 4); } }
        Platform.MenuItem { text: "Active Processes"; checkable: true; checked: monitor.filter === 5; onTriggered: { bar.host.setFilter(5); checked = Qt.binding(() => monitor.filter === 5); } }
        Platform.MenuItem { text: "Inactive Processes"; checkable: true; checked: monitor.filter === 6; onTriggered: { bar.host.setFilter(6); checked = Qt.binding(() => monitor.filter === 6); } }
        Platform.MenuItem { text: "Windowed Processes"; checkable: true; checked: monitor.filter === 7; onTriggered: { bar.host.setFilter(7); checked = Qt.binding(() => monitor.filter === 7); } }
        Platform.MenuItem { text: "Selected Processes"; checkable: true; checked: monitor.filter === 8; onTriggered: { bar.host.setFilter(8); checked = Qt.binding(() => monitor.filter === 8); } }
        Platform.MenuSeparator {}
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "CPU"; shortcut: "Ctrl+1"; checkable: true; checked: bar.host.tab === 0; onTriggered: { bar.host.chooseTab(0); checked = Qt.binding(() => bar.host.tab === 0); } }
        Platform.MenuItem { text: "Memory"; shortcut: "Ctrl+2"; checkable: true; checked: bar.host.tab === 1; onTriggered: { bar.host.chooseTab(1); checked = Qt.binding(() => bar.host.tab === 1); } }
        Platform.MenuItem { text: "Energy"; shortcut: "Ctrl+3"; checkable: true; checked: bar.host.tab === 2; onTriggered: { bar.host.chooseTab(2); checked = Qt.binding(() => bar.host.tab === 2); } }
        Platform.MenuItem { text: "Disk"; shortcut: "Ctrl+4"; checkable: true; checked: bar.host.tab === 3; onTriggered: { bar.host.chooseTab(3); checked = Qt.binding(() => bar.host.tab === 3); } }
        Platform.MenuItem { text: "Network"; shortcut: "Ctrl+5"; checkable: true; checked: bar.host.tab === 4; onTriggered: { bar.host.chooseTab(4); checked = Qt.binding(() => bar.host.tab === 4); } }
        Platform.MenuSeparator {}
        Platform.Menu {
            title: "Update Frequency"
            Platform.MenuItem { text: "Very often (1 sec)"; checkable: true; checked: monitor.interval === 1000; onTriggered: { monitor.interval = 1000; bar.prefs.interval = 1000; checked = Qt.binding(() => monitor.interval === 1000); } }
            Platform.MenuItem { text: "Often (2 sec)"; checkable: true; checked: monitor.interval === 2000; onTriggered: { monitor.interval = 2000; bar.prefs.interval = 2000; checked = Qt.binding(() => monitor.interval === 2000); } }
            Platform.MenuItem { text: "Normally (5 sec)"; checkable: true; checked: monitor.interval === 5000; onTriggered: { monitor.interval = 5000; bar.prefs.interval = 5000; checked = Qt.binding(() => monitor.interval === 5000); } }
        }
        Platform.MenuItem { text: "Update Now"; onTriggered: monitor.refresh() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Filter Processes"; shortcut: "Ctrl+Alt+F"; onTriggered: bar.host.focusSearch() }
        Platform.MenuItem { text: "Inspect Process"; shortcut: "Ctrl+I"; enabled: bar.host.selectedRow >= 0; onTriggered: bar.host.inspectSelected() }
        Platform.MenuItem { text: "Quit Process"; shortcut: "Ctrl+Alt+Q"; enabled: bar.host.canQuit; onTriggered: bar.host.quitSelected() }
        Platform.MenuItem { text: "Send Signal to Process…"; enabled: bar.host.canQuit; onTriggered: bar.host.signalDialog.open() }
    }

    Platform.Menu {
        title: "Window"
        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Activity Monitor"; shortcut: "Ctrl+0"; onTriggered: { bar.host.show(); bar.host.raise(); bar.host.requestActivate(); } }
    }

    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Activity Monitor Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn't available for Activity Monitor."
        buttons: ["OK"]
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        iconSource: "image://icon/utilities-system-monitor"
        title: "Activity Monitor"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
    }
}
