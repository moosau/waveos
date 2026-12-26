import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSPreview

// Preview's menus, for the menu bar along the top of the screen (published on the session
// bus, where WaveOS's shell reads it, as Files's and TextEdit's): File, Edit, View, Go,
// Tools, Window and Help, as Preview has them, ⌘ being Ctrl.
Platform.MenuBar {
    id: bar

    required property var host

    readonly property bool pdf: host.isPdf

    Platform.Menu {
        title: "File"

        Platform.MenuItem { text: "Open…"; shortcut: "Ctrl+O"; onTriggered: bar.host.showOpenDialog() }
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.host.close() }
        Platform.MenuItem { text: "Save"; shortcut: "Ctrl+S"; enabled: bar.host.edited; onTriggered: bar.host.saveDocument() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Export as PDF…"; onTriggered: bar.host.exportAsPdf() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Show in Files"; onTriggered: preview.showInFiles(bar.host.fileUrl) }
        Platform.MenuItem { text: "Open With Other Application…"; onTriggered: preview.openWithOther(bar.host.fileUrl) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Print…"; shortcut: "Ctrl+P"; onTriggered: preview.print(bar.host.fileUrl) }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: bar.host.canUndo; onTriggered: bar.host.undo() }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: bar.host.canRedo; onTriggered: bar.host.redo() }
        Platform.MenuSeparator {}
        // The text chosen, the part chosen, or the file.
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.host.copy() }
        Platform.MenuItem { text: "Delete"; enabled: bar.host.selectedId !== "" || bar.host.editorHasMask; onTriggered: bar.host.deleteSelection() }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; enabled: bar.pdf; onTriggered: bar.host.selectAll() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find…"; shortcut: "Ctrl+F"; enabled: bar.pdf; onTriggered: bar.host.showFind() }
        Platform.MenuItem { text: "Find Next"; shortcut: "Ctrl+G"; enabled: bar.pdf; onTriggered: bar.host.nextResult() }
        Platform.MenuItem { text: "Find Previous"; shortcut: "Ctrl+Shift+G"; enabled: bar.pdf; onTriggered: bar.host.previousResult() }
    }

    Platform.Menu {
        title: "View"

        Platform.MenuItem { text: "Hide Sidebar"; visible: bar.pdf && bar.host.sidebarShown; shortcut: "Ctrl+Alt+1"; onTriggered: bar.host.toggleSidebar() }
        Platform.MenuItem { text: "Show Sidebar"; visible: bar.pdf && !bar.host.sidebarShown; shortcut: "Ctrl+Alt+1"; onTriggered: bar.host.toggleSidebar() }
        Platform.MenuItem { text: "Thumbnails"; enabled: bar.pdf; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "thumbnails"; shortcut: "Ctrl+Alt+2"; onTriggered: bar.host.showSidebarMode("thumbnails") }
        Platform.MenuItem { text: "Table of Contents"; enabled: bar.pdf; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "contents"; shortcut: "Ctrl+Alt+3"; onTriggered: bar.host.showSidebarMode("contents") }
        Platform.MenuItem { text: "Highlights and Notes"; enabled: bar.pdf; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "highlights"; shortcut: "Ctrl+Alt+4"; onTriggered: bar.host.showSidebarMode("highlights") }
        Platform.MenuItem { text: "Bookmarks"; enabled: bar.pdf; checkable: true; checked: bar.host.sidebarShown && bar.host.sidebarMode === "bookmarks"; shortcut: "Ctrl+Alt+5"; onTriggered: bar.host.showSidebarMode("bookmarks") }
        Platform.MenuItem { text: "Contact Sheet"; enabled: bar.pdf; checkable: true; checked: bar.host.contactSheet; shortcut: "Ctrl+Alt+6"; onTriggered: bar.host.contactSheet = !bar.host.contactSheet }
        Platform.MenuSeparator {}
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "Continuous Scroll"; enabled: bar.pdf; checkable: true; checked: bar.host.displayMode === 0; onTriggered: { bar.host.displayMode = 0; checked = Qt.binding(() => bar.host.displayMode === 0); } }
        Platform.MenuItem { text: "Single Page"; enabled: bar.pdf; checkable: true; checked: bar.host.displayMode === 1; onTriggered: { bar.host.displayMode = 1; checked = Qt.binding(() => bar.host.displayMode === 1); } }
        Platform.MenuItem { text: "Two Pages"; enabled: bar.pdf; checkable: true; checked: bar.host.displayMode === 2; onTriggered: { bar.host.displayMode = 2; checked = Qt.binding(() => bar.host.displayMode === 2); } }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: bar.host.markupShown ? "Hide Markup Toolbar" : "Show Markup Toolbar"; shortcut: "Ctrl+Shift+A"; onTriggered: bar.host.toggleMarkup() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Actual Size"; shortcut: "Ctrl+0"; onTriggered: bar.host.actualSize() }
        Platform.MenuItem { text: "Zoom to Fit"; shortcut: "Ctrl+9"; onTriggered: bar.host.zoomToFit() }
        Platform.MenuItem { text: "Zoom In"; shortcut: "Ctrl+="; enabled: bar.host.canZoomIn; onTriggered: bar.host.zoomIn() }
        Platform.MenuItem { text: "Zoom Out"; shortcut: "Ctrl+-"; enabled: bar.host.canZoomOut; onTriggered: bar.host.zoomOut() }
    }

    Platform.Menu {
        title: "Go"

        Platform.MenuItem { text: bar.pdf ? "Previous Page" : "Previous Image"; shortcut: "Ctrl+Alt+Up"; onTriggered: bar.pdf ? bar.host.previousPage() : bar.host.previousImage() }
        Platform.MenuItem { text: bar.pdf ? "Next Page" : "Next Image"; shortcut: "Ctrl+Alt+Down"; onTriggered: bar.pdf ? bar.host.nextPage() : bar.host.nextImage() }
        Platform.MenuItem { text: "First Page"; enabled: bar.pdf; onTriggered: bar.host.goToPage(0) }
        Platform.MenuItem { text: "Last Page"; enabled: bar.pdf; onTriggered: bar.host.goToPage(bar.host.pageCount - 1) }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.host.isBookmarked ? "Remove Bookmark" : "Add Bookmark"
            enabled: bar.pdf
            shortcut: "Ctrl+D"
            onTriggered: bar.host.toggleBookmark()
        }
    }

    Platform.Menu {
        title: "Tools"

        Platform.Menu {
            title: "Annotate"
            Platform.MenuItem { text: "Highlight Text"; enabled: bar.pdf; shortcut: "Ctrl+Shift+H"; onTriggered: bar.host.setHighlightStyle("highlight") }
            Platform.MenuItem { text: "Underline Text"; enabled: bar.pdf; onTriggered: bar.host.setHighlightStyle("underline") }
            Platform.MenuItem { text: "Strike Through Text"; enabled: bar.pdf; onTriggered: bar.host.setHighlightStyle("strikeout") }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: "Rectangle"; onTriggered: bar.host.addShape("rect") }
            Platform.MenuItem { text: "Oval"; onTriggered: bar.host.addShape("oval") }
            Platform.MenuItem { text: "Line"; onTriggered: bar.host.addShape("line") }
            Platform.MenuItem { text: "Arrow"; onTriggered: bar.host.addShape("arrow") }
            Platform.MenuItem { text: "Text"; onTriggered: bar.host.addTextBox() }
            Platform.MenuItem { text: "Note"; enabled: bar.pdf; onTriggered: bar.host.addNote() }
            Platform.MenuItem { text: "Signature…"; onTriggered: bar.host.fillAndSign() }
        }
        Platform.MenuItem { text: bar.host.markupShown ? "Hide Markup Toolbar" : "Show Markup Toolbar"; onTriggered: bar.host.toggleMarkup() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Rotate Left"; shortcut: "Ctrl+L"; onTriggered: bar.host.rotate(-90) }
        Platform.MenuItem { text: "Rotate Right"; shortcut: "Ctrl+R"; onTriggered: bar.host.rotate(90) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Crop"; shortcut: "Ctrl+K"; enabled: !bar.pdf && bar.host.area !== null; onTriggered: bar.host.cropToArea() }
        Platform.MenuItem { text: "Instant Alpha"; enabled: !bar.pdf; onTriggered: bar.host.startInstantAlpha() }
        Platform.MenuItem { text: "Adjust Color…"; shortcut: "Ctrl+Alt+C"; enabled: !bar.pdf; onTriggered: bar.host.showAdjustColor() }
        Platform.MenuItem { text: "Adjust Size…"; enabled: !bar.pdf; onTriggered: bar.host.showAdjustSize() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: bar.host.inspectorShown ? "Hide Inspector" : "Show Inspector"; shortcut: "Ctrl+I"; onTriggered: bar.host.inspectorShown = !bar.host.inspectorShown }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.host.showMinimized() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.host.visibility === Window.Maximized ? bar.host.showNormal() : bar.host.showMaximized()
        }
    }

    // Help, always the last menu: the menu bar puts its search field at the top (it finds
    // the other menus' entries), and the app's help after it. WaveOS has no help books, so
    // it says what an app with none says.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Preview Help"; onTriggered: bar.helpAlert.open() }
    }

    property Alert helpAlert: Alert {
        parent: bar.host.contentItem
        title: "Help isn’t available for Preview."
        buttons: ["OK"]
        defaultButton: 0
    }
}
