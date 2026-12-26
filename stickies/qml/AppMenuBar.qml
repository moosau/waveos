import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSStickies

// A note's menus, for the menu bar along the top of the screen while the note is in use
// (each note's window has its own, as the shell shows the menus of the window in use):
// Stickies, File, Edit, Font, Color, Window and Help, ⌃ standing for ⌘.
Platform.MenuBar {
    id: bar

    required property var host
    required property var sticky

    window: host

    Platform.Menu {
        title: "Stickies"
        Platform.MenuItem { text: "About Stickies"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "New Note"; shortcut: "Ctrl+N"; onTriggered: bar.host.newNote() }
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.closeNote() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Import Text…"; onTriggered: bar.host.importText() }
        Platform.MenuItem { text: "Export Text…"; onTriggered: bar.host.exportText() }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; onTriggered: bar.call("undo") }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; onTriggered: bar.call("redo") }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; onTriggered: bar.call("cut") }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.call("copy") }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.call("paste") }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.call("selectAll") }
    }

    Platform.Menu {
        title: "Font"
        Platform.MenuItem { text: "Bold"; shortcut: "Ctrl+B"; checkable: true; checked: bar.sticky.bold; onTriggered: bar.sticky.toggleBold() }
        Platform.MenuItem { text: "Italic"; shortcut: "Ctrl+I"; checkable: true; checked: bar.sticky.italic; onTriggered: bar.sticky.toggleItalic() }
        Platform.MenuItem { text: "Underline"; shortcut: "Ctrl+U"; checkable: true; checked: bar.sticky.underline; onTriggered: bar.sticky.toggleUnderline() }
        Platform.MenuItem { text: "Strikethrough"; checkable: true; checked: bar.sticky.strikeout; onTriggered: bar.sticky.toggleStrikeout() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Bigger"; shortcut: "Ctrl+="; onTriggered: bar.sticky.resize(1) }
        Platform.MenuItem { text: "Smaller"; shortcut: "Ctrl+-"; onTriggered: bar.sticky.resize(-1) }
    }

    Platform.Menu {
        title: "Color"
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "Yellow"; shortcut: "Ctrl+1"; checkable: true; checked: bar.host.colour === "yellow"; onTriggered: { bar.host.setColour("yellow"); checked = Qt.binding(() => bar.host.colour === "yellow"); } }
        Platform.MenuItem { text: "Blue"; shortcut: "Ctrl+2"; checkable: true; checked: bar.host.colour === "blue"; onTriggered: { bar.host.setColour("blue"); checked = Qt.binding(() => bar.host.colour === "blue"); } }
        Platform.MenuItem { text: "Green"; shortcut: "Ctrl+3"; checkable: true; checked: bar.host.colour === "green"; onTriggered: { bar.host.setColour("green"); checked = Qt.binding(() => bar.host.colour === "green"); } }
        Platform.MenuItem { text: "Pink"; shortcut: "Ctrl+4"; checkable: true; checked: bar.host.colour === "pink"; onTriggered: { bar.host.setColour("pink"); checked = Qt.binding(() => bar.host.colour === "pink"); } }
        Platform.MenuItem { text: "Purple"; shortcut: "Ctrl+5"; checkable: true; checked: bar.host.colour === "purple"; onTriggered: { bar.host.setColour("purple"); checked = Qt.binding(() => bar.host.colour === "purple"); } }
        Platform.MenuItem { text: "Gray"; shortcut: "Ctrl+6"; checkable: true; checked: bar.host.colour === "gray"; onTriggered: { bar.host.setColour("gray"); checked = Qt.binding(() => bar.host.colour === "gray"); } }
    }

    Platform.Menu {
        title: "Window"
        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem { text: "Zoom"; onTriggered: bar.host.zoom() }
        Platform.MenuItem {
            text: bar.host.collapsed ? "Expand" : "Collapse"
            onTriggered: bar.host.setCollapsed(!bar.host.collapsed)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: "Float on Top"
            shortcut: "Ctrl+Alt+F"
            checkable: true
            checked: bar.host.floating
            onTriggered: bar.host.setFloating(!bar.host.floating)
        }
        Platform.MenuItem {
            text: "Translucent"
            shortcut: "Ctrl+Alt+T"
            checkable: true
            checked: bar.host.translucent
            onTriggered: bar.host.setTranslucent(!bar.host.translucent)
        }
        Platform.MenuSeparator {}
        Platform.Menu {
            title: "Arrange By"
            Platform.MenuItem { text: "Color"; onTriggered: bar.host.arrangeRequested("color") }
            Platform.MenuItem { text: "Content"; onTriggered: bar.host.arrangeRequested("content") }
            Platform.MenuItem { text: "Date"; onTriggered: bar.host.arrangeRequested("date") }
        }
    }

    // Help, always the last menu. WaveOS has no help books, so it says what an app with
    // none says.
    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Stickies Help"; onTriggered: bar.helpAlert.open() }
    }

    function call(name) {
        const item = host.activeFocusItem;
        if (item && typeof item[name] === "function")
            item[name]();
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn't available for Stickies."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Stickies"
        title: "Stickies"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
