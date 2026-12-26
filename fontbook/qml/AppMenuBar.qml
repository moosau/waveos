import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSFontBook

// Font Book's menus, for the menu bar along the top of the screen: Font Book, File, Edit,
// View, Window and Help, ⌘ being Ctrl.
Platform.MenuBar {
    id: bar

    required property var host

    Platform.Menu {
        title: "Font Book"
        Platform.MenuItem { text: "About Font Book"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "New Collection"; shortcut: "Ctrl+N"; onTriggered: bar.host.newCollection([]) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Add Fonts…"; shortcut: "Ctrl+O"; onTriggered: bar.host.addFonts() }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Validate Font"
            enabled: bar.host.selectedFamily !== ""
            onTriggered: bar.host.validateFamily(bar.host.selectedFamily)
        }
        Platform.MenuItem { text: "Validate File…"; onTriggered: bar.host.validateFiles() }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Show in Files"
            shortcut: "Ctrl+R"
            enabled: bar.host.styleEntry !== null
            onTriggered: FontLibrary.showInFiles(bar.host.styleEntry.file)
        }
        Platform.MenuItem {
            text: bar.host.selectedFamily !== "" ? "Remove “" + bar.host.selectedFamily + "”…" : "Remove Font…"
            enabled: bar.host.familyEntry !== null && bar.host.familyEntry.anyUser
            onTriggered: bar.host.removeFamily(bar.host.selectedFamily)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: false }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: false }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; enabled: false }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; enabled: false }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; enabled: false }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.host.focusSearch() }
    }

    Platform.Menu {
        title: "View"
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "as Grid"; shortcut: "Ctrl+1"; checkable: true; checked: bar.host.currentView === "grid"; onTriggered: { bar.host.setView("grid"); checked = Qt.binding(() => bar.host.currentView === "grid"); } }
        Platform.MenuItem { text: "as Samples"; shortcut: "Ctrl+2"; checkable: true; checked: bar.host.currentView === "samples"; onTriggered: { bar.host.setView("samples"); checked = Qt.binding(() => bar.host.currentView === "samples"); } }
        Platform.MenuItem { text: "as List"; shortcut: "Ctrl+3"; checkable: true; checked: bar.host.currentView === "list"; onTriggered: { bar.host.setView("list"); checked = Qt.binding(() => bar.host.currentView === "list"); } }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Sample"; checkable: true; checked: bar.host.previewMode === "sample"; onTriggered: { bar.host.previewMode = "sample"; bar.host.setView("list"); checked = Qt.binding(() => bar.host.previewMode === "sample"); } }
        Platform.MenuItem { text: "Repertoire"; checkable: true; checked: bar.host.previewMode === "repertoire"; onTriggered: { bar.host.previewMode = "repertoire"; bar.host.setView("list"); checked = Qt.binding(() => bar.host.previewMode === "repertoire"); } }
        Platform.MenuItem { text: "Custom"; checkable: true; checked: bar.host.previewMode === "custom"; onTriggered: { bar.host.previewMode = "custom"; bar.host.setView("list"); checked = Qt.binding(() => bar.host.previewMode === "custom"); } }
        Platform.MenuItem { text: "Show Font Info"; shortcut: "Ctrl+I"; checkable: true; checked: bar.host.previewMode === "info"; onTriggered: { bar.host.previewMode = "info"; bar.host.setView("list"); checked = Qt.binding(() => bar.host.previewMode === "info"); } }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Bigger"; shortcut: "Ctrl+="; onTriggered: bar.host.grow(0.1) }
        Platform.MenuItem { text: "Smaller"; shortcut: "Ctrl+-"; onTriggered: bar.host.grow(-0.1) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: bar.host.sidebarShown ? "Hide Sidebar" : "Show Sidebar"; shortcut: "Ctrl+Alt+S"; onTriggered: bar.host.toggleSidebar() }
    }

    Platform.Menu {
        title: "Window"
        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem { text: "Zoom"; onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized() }
    }

    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Font Book Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn’t available for Font Book."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.FontBook"
        title: "Font Book"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
