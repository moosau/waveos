import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSSystemInformation

// System Information's menus, for the menu bar along the top of the screen: System
// Information, File, Edit, View, Window and Help, ⌃ being Ctrl. File >
// Save writes the whole report as text; View > Refresh reads the computer again.
Platform.MenuBar {
    id: bar

    required property var host

    Platform.Menu {
        title: "System Information"
        Platform.MenuItem { text: "About System Information"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "Save…"; shortcut: "Ctrl+S"; onTriggered: bar.host.save() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.host.copyReport() }
    }

    Platform.Menu {
        title: "View"
        Platform.MenuItem { text: "Refresh"; shortcut: "Ctrl+R"; onTriggered: bar.host.refresh() }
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
        Platform.MenuItem { text: "System Information Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn't available for System Information."
        buttons: ["OK"]
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        iconSource: "image://icon/org.waveos.SystemInformation"
        title: "System Information"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
    }
}
