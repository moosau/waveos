import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSStore

// The Store's menus, for the menu bar along the top of the screen (published on the
// session bus, where WaveOS's shell reads it, as Files's and Preview's): Edit, Store,
// Window and Help, as the Store has them, ⌘ being Ctrl.
Platform.MenuBar {
    id: bar

    required property var host

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.cut ? bar.host.activeFocusItem.cut() : null }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.copy ? bar.host.activeFocusItem.copy() : null }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.paste ? bar.host.activeFocusItem.paste() : null }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.host.activeFocusItem && bar.host.activeFocusItem.selectAll ? bar.host.activeFocusItem.selectAll() : null }
    }

    Platform.Menu {
        title: "Go"

        Platform.MenuItem { text: "Back"; shortcut: "Ctrl+["; onTriggered: bar.host.goBack() }
        Platform.MenuItem { text: "Search"; shortcut: "Ctrl+F"; onTriggered: bar.host.focusSearch() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Discover"; onTriggered: bar.host.showPage("discover") }
        Platform.MenuItem { text: "Categories"; onTriggered: bar.host.showPage("categories") }
        Platform.MenuItem { text: "Updates"; onTriggered: bar.host.showPage("updates") }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Check for Updates"; shortcut: "Ctrl+R"; onTriggered: store.checkUpdates() }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized()
        }
    }

    // Help, always the last menu on WaveOS: the menu bar puts its search field at the top
    // (it finds the other menus' entries), and the app's help after it. WaveOS has no help
    // books, so it says what WaveOS says of an app with none.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Store Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn’t available for Store."
        buttons: ["OK"]
        defaultButton: 0
    }
}
