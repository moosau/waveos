import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSContacts

// Contacts' menus, for the menu bar along the top of the screen: Contacts, File, Edit,
// View, Card, Window and Help, ⌃ standing for ⌘. What WaveOS's Contacts cannot do (Undo,
// printing, My Card) is listed where it belongs and greyed out.
Platform.MenuBar {
    id: bar

    required property var host
    required property var prefs

    Platform.Menu {
        title: "Contacts"
        Platform.MenuItem { text: "About Contacts"; onTriggered: bar.aboutAlert.open() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Settings…"; shortcut: "Ctrl+,"; enabled: false }
        Platform.MenuItem { text: "Add Account…"; onTriggered: bar.host.accountSheet.start() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "New Card"; shortcut: "Ctrl+N"; onTriggered: bar.host.newContact() }
        Platform.MenuItem { text: "New Group"; shortcut: "Ctrl+Shift+N"; onTriggered: bar.host.newGroup() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Import…"; shortcut: "Ctrl+O"; onTriggered: bar.host.importCards() }
        Platform.MenuItem { text: "Export vCard…"; enabled: bar.host.selected !== null; onTriggered: bar.host.exportSelected() }
        Platform.MenuItem { text: "Export All Shown…"; onTriggered: bar.host.exportShown() }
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
        Platform.MenuItem { text: "Delete Card"; enabled: bar.host.selected !== null && !bar.host.editing; onTriggered: bar.host.removeSelected() }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.host.editing ? "Done Editing" : "Edit Card"
            shortcut: "Ctrl+L"
            enabled: bar.host.editing || bar.host.selected !== null
            onTriggered: bar.host.editing ? bar.host.finishEditing(true) : bar.host.edit()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.host.searchField.forceActiveFocus() }
    }

    Platform.Menu {
        title: "View"
        Platform.MenuItem {
            text: bar.prefs.sidebarShown ? "Hide Groups" : "Show Groups"
            shortcut: "Ctrl+Alt+S"
            onTriggered: bar.prefs.sidebarShown = !bar.prefs.sidebarShown
        }
    }

    Platform.Menu {
        title: "Card"
        Platform.MenuItem { text: "Make This My Card"; enabled: false }
        Platform.MenuItem { text: "Go to My Card"; enabled: false }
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
        Platform.MenuItem { text: "Contacts Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn't available for Contacts."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Contacts"
        title: "Contacts"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
