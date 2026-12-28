import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSPreview

// Preview's menus, for the menu bar along the top of the screen (published on the session
// bus, where WaveOS's shell reads it, as Files's and TextEdit's): File, Edit, View, Go,
// Tools, Window and Help, as Preview has them, ⌘ being Ctrl.
Platform.MenuBar {
    id: bar

    signal showOpenDialog()
    signal saveDocument()
    signal exportAsPdf()
    signal showFind()
    signal closeRequested()
    signal minimizeRequested()
    signal zoomRequested()
    signal helpRequested()
    required property PreviewNavigation navigation
    required property MarkupController markup

    readonly property bool pdf: navigation.isPdf

    Platform.Menu {
        title: "File"

        Platform.MenuItem { text: "Open…"; shortcut: "Ctrl+O"; onTriggered: bar.showOpenDialog() }
        Platform.MenuItem { text: "Close"; shortcut: "Ctrl+W"; onTriggered: bar.closeRequested() }
        Platform.MenuItem { text: "Save"; shortcut: "Ctrl+S"; enabled: bar.markup.edited; onTriggered: bar.saveDocument() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Export as PDF…"; onTriggered: bar.exportAsPdf() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Show in Files"; onTriggered: preview.showInFiles(bar.navigation.fileUrl) }
        Platform.MenuItem { text: "Open With Other Application…"; onTriggered: preview.openWithOther(bar.navigation.fileUrl) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Print…"; shortcut: "Ctrl+P"; onTriggered: preview.print(bar.navigation.fileUrl) }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: "Undo"; shortcut: "Ctrl+Z"; enabled: bar.markup.canUndo; onTriggered: bar.markup.undo() }
        Platform.MenuItem { text: "Redo"; shortcut: "Ctrl+Shift+Z"; enabled: bar.markup.canRedo; onTriggered: bar.markup.redo() }
        Platform.MenuSeparator {}
        // The text chosen, the part chosen, or the file.
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; onTriggered: bar.markup.copy() }
        Platform.MenuItem { text: "Delete"; enabled: bar.markup.selectedId !== "" || bar.markup.editorHasMask; onTriggered: bar.markup.deleteSelection() }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; enabled: bar.pdf; onTriggered: bar.markup.selectAll() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find…"; shortcut: "Ctrl+F"; enabled: bar.pdf; onTriggered: bar.showFind() }
        Platform.MenuItem { text: "Find Next"; shortcut: "Ctrl+G"; enabled: bar.pdf; onTriggered: bar.navigation.nextResult() }
        Platform.MenuItem { text: "Find Previous"; shortcut: "Ctrl+Shift+G"; enabled: bar.pdf; onTriggered: bar.navigation.previousResult() }
    }

    Platform.Menu {
        title: "View"

        Platform.MenuItem { text: "Hide Sidebar"; visible: bar.pdf && bar.navigation.sidebarShown; shortcut: "Ctrl+Alt+1"; onTriggered: bar.navigation.toggleSidebar() }
        Platform.MenuItem { text: "Show Sidebar"; visible: bar.pdf && !bar.navigation.sidebarShown; shortcut: "Ctrl+Alt+1"; onTriggered: bar.navigation.toggleSidebar() }
        Platform.MenuItem { text: "Thumbnails"; enabled: bar.pdf; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "thumbnails"; shortcut: "Ctrl+Alt+2"; onTriggered: bar.navigation.showSidebarMode("thumbnails") }
        Platform.MenuItem { text: "Table of Contents"; enabled: bar.pdf; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "contents"; shortcut: "Ctrl+Alt+3"; onTriggered: bar.navigation.showSidebarMode("contents") }
        Platform.MenuItem { text: "Highlights and Notes"; enabled: bar.pdf; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "highlights"; shortcut: "Ctrl+Alt+4"; onTriggered: bar.navigation.showSidebarMode("highlights") }
        Platform.MenuItem { text: "Bookmarks"; enabled: bar.pdf; checkable: true; checked: bar.navigation.sidebarShown && bar.navigation.sidebarMode === "bookmarks"; shortcut: "Ctrl+Alt+5"; onTriggered: bar.navigation.showSidebarMode("bookmarks") }
        Platform.MenuItem { text: "Contact Sheet"; enabled: bar.pdf; checkable: true; checked: bar.navigation.contactSheet; shortcut: "Ctrl+Alt+6"; onTriggered: bar.navigation.contactSheet = !bar.navigation.contactSheet }
        Platform.MenuSeparator {}
        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "Continuous Scroll"; enabled: bar.pdf; checkable: true; checked: bar.navigation.displayMode === 0; onTriggered: { bar.navigation.displayMode = 0; checked = Qt.binding(() => bar.navigation.displayMode === 0); } }
        Platform.MenuItem { text: "Single Page"; enabled: bar.pdf; checkable: true; checked: bar.navigation.displayMode === 1; onTriggered: { bar.navigation.displayMode = 1; checked = Qt.binding(() => bar.navigation.displayMode === 1); } }
        Platform.MenuItem { text: "Two Pages"; enabled: bar.pdf; checkable: true; checked: bar.navigation.displayMode === 2; onTriggered: { bar.navigation.displayMode = 2; checked = Qt.binding(() => bar.navigation.displayMode === 2); } }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: bar.markup.markupShown ? "Hide Markup Toolbar" : "Show Markup Toolbar"; shortcut: "Ctrl+Shift+A"; onTriggered: bar.markup.toggleMarkup() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Actual Size"; shortcut: "Ctrl+0"; onTriggered: bar.navigation.actualSize() }
        Platform.MenuItem { text: "Zoom to Fit"; shortcut: "Ctrl+9"; onTriggered: bar.navigation.zoomToFit() }
        Platform.MenuItem { text: "Zoom In"; shortcut: "Ctrl+="; enabled: bar.navigation.canZoomIn; onTriggered: bar.navigation.zoomIn() }
        Platform.MenuItem { text: "Zoom Out"; shortcut: "Ctrl+-"; enabled: bar.navigation.canZoomOut; onTriggered: bar.navigation.zoomOut() }
    }

    Platform.Menu {
        title: "Go"

        Platform.MenuItem { text: bar.pdf ? "Previous Page" : "Previous Image"; shortcut: "Ctrl+Alt+Up"; onTriggered: bar.pdf ? bar.navigation.previousPage() : bar.navigation.previousImage() }
        Platform.MenuItem { text: bar.pdf ? "Next Page" : "Next Image"; shortcut: "Ctrl+Alt+Down"; onTriggered: bar.pdf ? bar.navigation.nextPage() : bar.navigation.nextImage() }
        Platform.MenuItem { text: "First Page"; enabled: bar.pdf; onTriggered: bar.navigation.goToPage(0) }
        Platform.MenuItem { text: "Last Page"; enabled: bar.pdf; onTriggered: bar.navigation.goToPage(bar.navigation.pageCount - 1) }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.navigation.isBookmarked ? "Remove Bookmark" : "Add Bookmark"
            enabled: bar.pdf
            shortcut: "Ctrl+D"
            onTriggered: bar.navigation.toggleBookmark()
        }
    }

    Platform.Menu {
        title: "Tools"

        Platform.Menu {
            title: "Annotate"
            Platform.MenuItem { text: "Highlight Text"; enabled: bar.pdf; shortcut: "Ctrl+Shift+H"; onTriggered: bar.markup.setHighlightStyle("highlight") }
            Platform.MenuItem { text: "Underline Text"; enabled: bar.pdf; onTriggered: bar.markup.setHighlightStyle("underline") }
            Platform.MenuItem { text: "Strike Through Text"; enabled: bar.pdf; onTriggered: bar.markup.setHighlightStyle("strikeout") }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: "Rectangle"; onTriggered: bar.markup.addShape("rect") }
            Platform.MenuItem { text: "Oval"; onTriggered: bar.markup.addShape("oval") }
            Platform.MenuItem { text: "Line"; onTriggered: bar.markup.addShape("line") }
            Platform.MenuItem { text: "Arrow"; onTriggered: bar.markup.addShape("arrow") }
            Platform.MenuItem { text: "Text"; onTriggered: bar.markup.addTextBox() }
            Platform.MenuItem { text: "Note"; enabled: bar.pdf; onTriggered: bar.markup.addNote() }
            Platform.MenuItem { text: "Signature…"; onTriggered: bar.markup.fillAndSign() }
        }
        Platform.MenuItem { text: bar.markup.markupShown ? "Hide Markup Toolbar" : "Show Markup Toolbar"; onTriggered: bar.markup.toggleMarkup() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Rotate Left"; shortcut: "Ctrl+L"; onTriggered: bar.navigation.rotate(-90) }
        Platform.MenuItem { text: "Rotate Right"; shortcut: "Ctrl+R"; onTriggered: bar.navigation.rotate(90) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Crop"; shortcut: "Ctrl+K"; enabled: !bar.pdf && bar.markup.area !== null; onTriggered: bar.markup.cropToArea() }
        Platform.MenuItem { text: "Instant Alpha"; enabled: !bar.pdf; onTriggered: bar.markup.startInstantAlpha() }
        Platform.MenuItem { text: "Adjust Color…"; shortcut: "Ctrl+Alt+C"; enabled: !bar.pdf; onTriggered: bar.markup.showAdjustColor() }
        Platform.MenuItem { text: "Adjust Size…"; enabled: !bar.pdf; onTriggered: bar.markup.showAdjustSize() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: bar.navigation.inspectorShown ? "Hide Inspector" : "Show Inspector"; shortcut: "Ctrl+I"; onTriggered: bar.navigation.inspectorShown = !bar.navigation.inspectorShown }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.minimizeRequested() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.zoomRequested()
        }
    }

    // Help, always the last menu: the menu bar puts its search field at the top (it finds
    // the other menus' entries), and the app's help after it. WaveOS has no help books, so
    // it says what an app with none says.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Preview Help"; onTriggered: bar.helpRequested() }
    }
}
