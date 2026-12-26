import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSDiskUtility

// Disk Utility's menus, for the menu bar along the top of the screen: Disk Utility, File,
// Edit, Images, View, Window and Help, ⌃ being Ctrl. File has the
// chosen disk's or volume's commands (Mount, Unmount, Eject, Get Info) and Open Disk Image;
// Edit has its destructive ones (Erase, Partition, First Aid, Delete).
Platform.MenuBar {
    id: bar

    required property var host

    Platform.Menu {
        title: "Disk Utility"
        Platform.MenuItem { text: "About Disk Utility"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "Open Disk Image…"; shortcut: "Ctrl+O"; onTriggered: bar.host.openImage() }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Mount"
            enabled: !bar.host.isDisk && bar.host.info.canMount === true
            onTriggered: disks.mount(bar.host.selected)
        }
        Platform.MenuItem {
            text: "Unmount"
            shortcut: "Ctrl+Shift+U"
            enabled: !bar.host.isDisk && bar.host.info.canUnmount === true
            onTriggered: disks.unmount(bar.host.selected)
        }
        Platform.MenuItem {
            text: "Eject"
            shortcut: "Ctrl+E"
            enabled: bar.host.isDisk && bar.host.info.canEject === true
            onTriggered: disks.eject(bar.host.selected)
        }
        Platform.MenuItem {
            text: "Show in Files"
            enabled: !bar.host.isDisk && !!bar.host.info.mountPoint
            onTriggered: disks.reveal(bar.host.selected)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Get Info"; shortcut: "Ctrl+I"; enabled: bar.host.selected !== ""; onTriggered: bar.host.showInfo() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "First Aid…"; shortcut: "Ctrl+Alt+F"; enabled: !bar.host.isDisk && bar.host.info.canCheck === true; onTriggered: bar.host.runFirstAid() }
        Platform.MenuItem { text: "Partition…"; shortcut: "Ctrl+Alt+P"; enabled: bar.host.isDisk && bar.host.info.canPartition === true; onTriggered: bar.host.partition() }
        Platform.MenuItem { text: "Erase…"; shortcut: "Ctrl+Shift+E"; enabled: bar.host.info.canErase === true; onTriggered: bar.host.eraseSelected() }
        Platform.MenuItem { text: "Delete Volume…"; enabled: !bar.host.isDisk && bar.host.info.canDelete === true; onTriggered: bar.host.deleteSelected() }
    }

    Platform.Menu {
        title: "View"
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "Show Only Volumes"; shortcut: "Ctrl+1"; checkable: true; checked: bar.host.onlyVolumes; onTriggered: { bar.host.onlyVolumes = true; checked = Qt.binding(() => bar.host.onlyVolumes); } }
        Platform.MenuItem { text: "Show All Devices"; shortcut: "Ctrl+2"; checkable: true; checked: !bar.host.onlyVolumes; onTriggered: { bar.host.onlyVolumes = false; checked = Qt.binding(() => !bar.host.onlyVolumes); } }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.host.sidebarShown ? "Hide Sidebar" : "Show Sidebar"
            shortcut: "Ctrl+Alt+S"
            onTriggered: bar.host.sidebarShown = !bar.host.sidebarShown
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

    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Disk Utility Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn't available for Disk Utility."
        buttons: ["OK"]
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        iconSource: "image://icon/org.gnome.DiskUtility"
        title: "Disk Utility"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
    }
}
