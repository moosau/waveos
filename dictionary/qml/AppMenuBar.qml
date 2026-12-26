import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSDictionary

// Dictionary's menus, for the menu bar along the top of the screen: Dictionary, File, Edit,
// Go, View, Window and Help, ⌘ being Ctrl.
Platform.MenuBar {
    id: bar

    required property var host

    Platform.Menu {
        title: "Dictionary"
        Platform.MenuItem { text: "About Dictionary"; onTriggered: bar.aboutAlert.open() }
    }
    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
    }
    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: false }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: false }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.host.focusSearch() }
    }
    Platform.Menu {
        title: "Go"
        Platform.MenuItem { text: "Back"; shortcut: "Ctrl+["; enabled: bar.host.backStack.length > 0; onTriggered: bar.host.goBack() }
        Platform.MenuItem { text: "Forward"; shortcut: "Ctrl+]"; enabled: bar.host.forwardStack.length > 0; onTriggered: bar.host.goForward() }
        Platform.MenuSeparator {}
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "All"; shortcut: "Ctrl+0"; checkable: true; checked: bar.host.source === "all"; onTriggered: { bar.host.setSource("all"); checked = Qt.binding(() => bar.host.source === "all"); } }
        Platform.MenuItem { text: "Dictionary"; shortcut: "Ctrl+1"; checkable: true; checked: bar.host.source === "dictionary"; onTriggered: { bar.host.setSource("dictionary"); checked = Qt.binding(() => bar.host.source === "dictionary"); } }
        Platform.MenuItem { text: "Thesaurus"; shortcut: "Ctrl+2"; checkable: true; checked: bar.host.source === "thesaurus"; onTriggered: { bar.host.setSource("thesaurus"); checked = Qt.binding(() => bar.host.source === "thesaurus"); } }
        Platform.MenuItem { text: "Wikipedia"; shortcut: "Ctrl+3"; checkable: true; checked: bar.host.source === "wikipedia"; onTriggered: { bar.host.setSource("wikipedia"); checked = Qt.binding(() => bar.host.source === "wikipedia"); } }
    }
    Platform.Menu {
        title: "View"
        Platform.MenuItem { text: "Bigger"; shortcut: "Ctrl+="; onTriggered: bar.host.bigger() }
        Platform.MenuItem { text: "Smaller"; shortcut: "Ctrl+-"; onTriggered: bar.host.smaller() }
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
        Platform.MenuItem { text: "Dictionary Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn’t available for Dictionary."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Dictionary"
        title: "Dictionary"
        message: "Version " + Qt.application.version + "\nDefinitions from Wiktionary and articles from Wikipedia (CC BY-SA), online."
        buttons: ["OK"]
        defaultButton: 0
    }
}
