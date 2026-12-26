import QtQuick
import QtQuick.Templates as T
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSNotes

// Notes' menus, for the menu bar along the top of the screen (published on the session
// bus, where WaveOS's shell reads it): Notes, File, Edit, Format, View, Window and Help,
// ⌃ standing for ⌘.
Platform.MenuBar {
    id: bar

    required property var host
    required property var editor

    readonly property var doc: editor.document
    readonly property bool editing: editor.hasNote && !editor.deleted

    Platform.Menu {
        title: "Notes"
        Platform.MenuItem { text: "About Notes"; onTriggered: bar.aboutAlert.open() }
    }

    Platform.Menu {
        title: "File"
        Platform.MenuItem { text: "New Note"; shortcut: "Ctrl+N"; onTriggered: bar.host.newNote() }
        Platform.MenuItem { text: "New Folder"; shortcut: "Ctrl+Shift+N"; onTriggered: bar.host.newFolder() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Export as PDF…"; enabled: bar.editor.hasNote; onTriggered: bar.host.exportNote("pdf") }
        Platform.MenuItem { text: "Export as Text…"; enabled: bar.editor.hasNote; onTriggered: bar.host.exportNote("text") }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.editor.note.pinned ? "Unpin Note" : "Pin Note"
            enabled: bar.editing
            onTriggered: bar.host.togglePin()
        }
        Platform.MenuItem { text: "Duplicate Note"; shortcut: "Ctrl+D"; enabled: bar.editing; onTriggered: bar.host.duplicateNote() }
        Platform.MenuItem { text: "Delete"; enabled: bar.editor.hasNote; onTriggered: bar.host.deleteNote(bar.editor.noteId) }
    }

    Platform.Menu {
        title: "Edit"
        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; onTriggered: bar.call("undo") }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; onTriggered: bar.call("redo") }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; onTriggered: bar.call("cut") }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.call("copy") }
        Platform.MenuItem { text: "Paste"; shortcut: "Ctrl+V"; onTriggered: bar.host.paste() }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.call("selectAll") }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Attach File…"; enabled: bar.editing; onTriggered: bar.host.exportNote("attach") }
        Platform.MenuItem { text: "Add Link…"; shortcut: "Ctrl+K"; enabled: bar.editing; onTriggered: bar.host.addLink() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.editor.focusSearch() }
    }

    Platform.Menu {
        title: "Format"
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "Title"; shortcut: "Ctrl+Shift+T"; enabled: bar.editing; checkable: true; checked: bar.doc.paragraphStyle === 0; onTriggered: { bar.doc.setStyle(0); checked = Qt.binding(() => bar.doc.paragraphStyle === 0); } }
        Platform.MenuItem { text: "Heading"; shortcut: "Ctrl+Shift+H"; enabled: bar.editing; checkable: true; checked: bar.doc.paragraphStyle === 1; onTriggered: { bar.doc.setStyle(1); checked = Qt.binding(() => bar.doc.paragraphStyle === 1); } }
        Platform.MenuItem { text: "Subheading"; shortcut: "Ctrl+Shift+J"; enabled: bar.editing; checkable: true; checked: bar.doc.paragraphStyle === 2; onTriggered: { bar.doc.setStyle(2); checked = Qt.binding(() => bar.doc.paragraphStyle === 2); } }
        Platform.MenuItem { text: "Body"; shortcut: "Ctrl+Shift+B"; enabled: bar.editing; checkable: true; checked: bar.doc.paragraphStyle === 3; onTriggered: { bar.doc.setStyle(3); checked = Qt.binding(() => bar.doc.paragraphStyle === 3); } }
        Platform.MenuItem { text: "Monostyled"; shortcut: "Ctrl+Shift+M"; enabled: bar.editing; checkable: true; checked: bar.doc.paragraphStyle === 4; onTriggered: { bar.doc.setStyle(4); checked = Qt.binding(() => bar.doc.paragraphStyle === 4); } }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Bulleted List"; shortcut: "Ctrl+Shift+7"; enabled: bar.editing; checkable: true; checked: bar.doc.listKind === 0; onTriggered: { bar.doc.toggleList(0); checked = Qt.binding(() => bar.doc.listKind === 0); } }
        Platform.MenuItem { text: "Numbered List"; shortcut: "Ctrl+Shift+9"; enabled: bar.editing; checkable: true; checked: bar.doc.listKind === 1; onTriggered: { bar.doc.toggleList(1); checked = Qt.binding(() => bar.doc.listKind === 1); } }
        Platform.MenuItem { text: "Checklist"; shortcut: "Ctrl+Shift+L"; enabled: bar.editing; checkable: true; checked: bar.doc.listKind === 2; onTriggered: { bar.doc.toggleList(2); checked = Qt.binding(() => bar.doc.listKind === 2); } }
        Platform.MenuItem {
            text: "Mark as Checked"
            shortcut: "Ctrl+Shift+U"
            enabled: bar.editing && bar.doc.listKind === 2
            onTriggered: bar.doc.toggleCheck(bar.editor.textEdit.cursorPosition)
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Bold"; shortcut: "Ctrl+B"; enabled: bar.editing; checkable: true; checked: bar.doc.bold; onTriggered: bar.doc.toggleBold() }
        Platform.MenuItem { text: "Italic"; shortcut: "Ctrl+I"; enabled: bar.editing; checkable: true; checked: bar.doc.italic; onTriggered: bar.doc.toggleItalic() }
        Platform.MenuItem { text: "Underline"; shortcut: "Ctrl+U"; enabled: bar.editing; checkable: true; checked: bar.doc.underline; onTriggered: bar.doc.toggleUnderline() }
        Platform.MenuItem { text: "Strikethrough"; shortcut: "Ctrl+Shift+X"; enabled: bar.editing; checkable: true; checked: bar.doc.strikeout; onTriggered: bar.doc.toggleStrikeout() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Table"; shortcut: "Ctrl+Alt+T"; enabled: bar.editing; onTriggered: bar.doc.insertTable(3, 3) }
        Platform.MenuItem { text: "Add Row"; enabled: bar.editing && bar.doc.inTable; onTriggered: bar.doc.addTableRow() }
        Platform.MenuItem { text: "Add Column"; enabled: bar.editing && bar.doc.inTable; onTriggered: bar.doc.addTableColumn() }
    }

    Platform.Menu {
        title: "View"
        Platform.MenuItem {
            text: bar.host.sidebarShown ? "Hide Folders" : "Show Folders"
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

    // Help, always the last menu. WaveOS has no help books, so it says what an app with
    // none says.
    Platform.Menu {
        title: "Help"
        Platform.MenuItem { text: "Notes Help"; onTriggered: bar.helpAlert.open() }
    }

    function call(name) {
        const item = host.activeFocusItem;
        if (item && typeof item[name] === "function")
            item[name]();
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        title: "Help isn't available for Notes."
        buttons: ["OK"]
        defaultButton: 0
    }
    property Alert aboutAlert: Alert {
        parent: bar.host.contentItem
        popupType: T.Popup.Window
        iconSource: "image://icon/org.waveos.Notes"
        title: "Notes"
        message: "Version " + Qt.application.version
        buttons: ["OK"]
        defaultButton: 0
    }
}
