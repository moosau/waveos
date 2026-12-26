import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSSettings

// Settings' menus, for the menu bar along the top of the screen (published on the session
// bus, where WaveOS's shell reads it, as Files's): Edit, View, Window and Help, as WaveOS's
// Settings has them, ⌘ being Ctrl. View goes Back and Forward, finds, and lists the
// panes of the sidebar to open one.
Platform.MenuBar {
    id: bar

    required property var host
    required property var sidebar

    // What the menu's editing entries act on: the field with the keys, if it can.
    function edit(action) {
        const item = bar.host.activeFocusItem;
        if (item && typeof item[action] === "function") {
            item[action]();
        }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; onTriggered: bar.edit("undo") }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; onTriggered: bar.edit("redo") }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; onTriggered: bar.edit("cut") }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.edit("copy") }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.edit("paste") }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.edit("selectAll") }
    }

    Platform.Menu {
        id: viewMenu
        title: "View"

        Platform.MenuItem { text: "Back"; shortcut: "Ctrl+["; enabled: bar.host.canGoBack; onTriggered: bar.host.walk(-1) }
        Platform.MenuItem { text: "Forward"; shortcut: "Ctrl+]"; enabled: bar.host.canGoForward; onTriggered: bar.host.walk(1) }
        Platform.MenuItem { text: "Search"; shortcut: "Ctrl+F"; onTriggered: bar.sidebar.focusSearch() }
        Platform.MenuSeparator {}

        // The panes the sidebar lists, in its order.
        Instantiator {
            model: bar.host.panes.filter(pane => !pane.under)
            delegate: Platform.MenuItem {
                required property var modelData
                text: modelData.title
                onTriggered: bar.sidebar.chooseTitled(modelData.title)
            }
            onObjectAdded: (index, object) => viewMenu.insertItem(4 + index, object)
            onObjectRemoved: (index, object) => viewMenu.removeItem(object)
        }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem { text: "Zoom"; onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized() }
    }

    // Help, always the last menu on WaveOS: the menu bar puts its search field at the top
    // (it finds the other menus' entries), and the app's help after it. WaveOS has no help
    // books, so it says what WaveOS says of an app with none.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Settings Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn’t available for Settings."
        buttons: ["OK"]
        defaultButton: 0
    }
}
