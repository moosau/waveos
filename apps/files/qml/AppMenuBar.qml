import QtQuick
import Qt.labs.platform as Platform
import WaveOS.Design
import WaveOSFiles

// Files's menus, for the menu bar along the top of the screen: the app's own menu bar,
// which the desktop's platform theme publishes on the session bus (as every Qt program's
// is), where WaveOS's shell reads it (shell/src/AppMenu). File, Edit, View, Go, Window and Help,
// as WaveOS's Files has them (what WaveOS can do of them, in its own order), ⌘ being
// Ctrl. Each item's shortcut works while the window is the one in use.
Platform.MenuBar {
    id: bar

    signal connectToServer()
    signal goToFolder()
    signal mergeAllWindows()
    signal moveTabToNewWindow()
    required property bool viewOptionsShown
    signal closeRequested()
    signal minimizeRequested()
    signal zoomRequested()
    signal helpRequested()
    required property FileBrowser browser
    required property FilesPreferences prefs

    readonly property bool hasSelection: browser.selectionCount > 0
    readonly property bool hasTabs: browser.tabs.length > 1
    readonly property bool inTrash: browser.activeModel ? browser.activeModel.isTrash : false
    readonly property bool inVirtual: browser.activeModel ? browser.activeModel.isVirtual : false
    // The apps that open the first item selected, for File > Open With (as the item's own
    // menu lists them).
    readonly property var openWithApps: {
        const model = browser.activeModel;
        if (!model || browser.selectionCount === 0 || inTrash)
            return [];
        // Read so that choosing another single item works it out again.
        const current = model.currentRow;
        const row = model.isSelected(current) ? current : browser.firstSelectedRow(model);
        if (row < 0)
            return [];
        const item = model.itemAt(row);
        return item.isDir ? FileOps.appsFor("inode/directory") : item.mimeType ? FileOps.appsFor(item.mimeType) : [];
    }

    Platform.Menu {
        title: "File"

        Platform.MenuItem { text: "New Window"; shortcut: "Ctrl+N"; onTriggered: files.newWindow("", []) }
        Platform.MenuItem { text: "New Tab"; shortcut: "Ctrl+T"; onTriggered: bar.browser.newTab("") }
        Platform.MenuItem { text: "New Folder"; shortcut: "Ctrl+Shift+N"; enabled: bar.browser.folderWritable; onTriggered: bar.browser.newFolder() }
        Platform.MenuItem { text: "Open"; shortcut: "Ctrl+O"; enabled: bar.hasSelection; onTriggered: bar.browser.openSelection(false) }
        Platform.MenuItem { text: "Open in New Window"; enabled: bar.hasSelection; onTriggered: bar.browser.openSelection(true) }
        Platform.Menu {
            id: openWith
            title: "Open With"
            enabled: bar.hasSelection && !bar.inTrash

            Instantiator {
                model: bar.openWithApps
                onObjectAdded: (index, object) => openWith.insertItem(index, object)
                onObjectRemoved: (index, object) => openWith.removeItem(object)
                delegate: Platform.MenuItem {
                    required property var modelData
                    text: modelData.name + (modelData.isDefault ? " (default)" : "")
                    onTriggered: FileOps.openWith(bar.browser.selectedUrls(), modelData.id)
                }
            }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: "Other…"; onTriggered: FileOps.chooseApp(bar.browser.selectedUrls()) }
        }
        // With tabs, ⌃W closes the tab shown and ⇧⌃W the window.
        Platform.MenuItem { text: "Close Window"; shortcut: bar.hasTabs ? "Ctrl+Shift+W" : "Ctrl+W"; onTriggered: bar.closeRequested() }
        Platform.MenuItem { text: "Close Tab"; visible: bar.hasTabs; shortcut: bar.hasTabs ? "Ctrl+W" : ""; onTriggered: bar.browser.closeTab(bar.browser.currentTab) }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Get Info"; shortcut: "Ctrl+I"; onTriggered: bar.browser.getInfo() }
        Platform.MenuItem { text: bar.browser.selectionCount === 1 ? "Quick Look" : "Quick Look Items"; shortcut: "Ctrl+Y"; enabled: bar.browser.selectionCount > 0; onTriggered: bar.browser.toggleQuickLook() }
        Platform.MenuItem { text: "Rename"; enabled: bar.browser.selectionCount === 1 && !bar.inTrash && !bar.inVirtual; onTriggered: bar.browser.startRename() }
        Platform.MenuItem { text: "Duplicate"; shortcut: "Ctrl+D"; enabled: bar.hasSelection && !bar.inTrash && !bar.inVirtual; onTriggered: bar.browser.duplicate() }
        Platform.MenuItem { text: "Make Alias"; shortcut: "Ctrl+L"; enabled: bar.hasSelection && !bar.inTrash && !bar.inVirtual; onTriggered: bar.browser.makeAlias() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Put Back"; visible: bar.inTrash; enabled: bar.hasSelection; onTriggered: bar.browser.putBack() }
        Platform.MenuItem { text: bar.inTrash ? "Delete Immediately…" : "Move to Trash"; shortcut: "Ctrl+Backspace"; enabled: bar.hasSelection; onTriggered: bar.browser.moveToTrash() }
        Platform.MenuItem { text: "Empty Trash…"; shortcut: "Ctrl+Shift+Backspace"; enabled: !FileOps.trashEmpty; onTriggered: bar.browser.emptyTrash() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Find"; shortcut: "Ctrl+F"; onTriggered: bar.browser.openSearch() }
    }

    Platform.Menu {
        title: "Edit"

        Platform.MenuItem { text: FileOps.undoAvailable ? FileOps.undoText : "Undo"; shortcut: "Ctrl+Z"; enabled: FileOps.undoAvailable; onTriggered: FileOps.undo() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Cut"; shortcut: "Ctrl+X"; enabled: bar.hasSelection && !bar.inVirtual; onTriggered: bar.browser.cut() }
        Platform.MenuItem { text: "Copy"; shortcut: "Ctrl+C"; enabled: bar.hasSelection; onTriggered: bar.browser.copy() }
        Platform.MenuItem { text: FileOps.clipboardCount > 1 ? "Paste " + FileOps.clipboardCount + " Items" : "Paste Item"; shortcut: "Ctrl+V"; enabled: FileOps.canPaste && bar.browser.folderWritable; onTriggered: bar.browser.paste() }
        Platform.MenuItem { text: "Select All"; shortcut: "Ctrl+A"; onTriggered: bar.browser.selectAll() }
    }

    Platform.Menu {
        title: "View"

        // Chosen again, an entry that is ticked lost its tick: each sets it anew once it is chosen.
        Platform.MenuItem { text: "as Icons"; shortcut: "Ctrl+1"; checkable: true; checked: bar.browser.viewMode === 0; onTriggered: { bar.browser.setViewMode(0); checked = Qt.binding(() => bar.browser.viewMode === 0); } }
        Platform.MenuItem { text: "as List"; shortcut: "Ctrl+2"; checkable: true; checked: bar.browser.viewMode === 1; onTriggered: { bar.browser.setViewMode(1); checked = Qt.binding(() => bar.browser.viewMode === 1); } }
        Platform.MenuItem { text: "as Columns"; shortcut: "Ctrl+3"; checkable: true; checked: bar.browser.viewMode === 2; onTriggered: { bar.browser.setViewMode(2); checked = Qt.binding(() => bar.browser.viewMode === 2); } }
        Platform.MenuItem { text: "as Gallery"; shortcut: "Ctrl+4"; checkable: true; checked: bar.browser.viewMode === 3; onTriggered: { bar.browser.setViewMode(3); checked = Qt.binding(() => bar.browser.viewMode === 3); } }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Use Groups"; shortcut: "Ctrl+Alt+0"; checkable: true; checked: bar.browser.useGroups; onTriggered: bar.browser.setUseGroups(!bar.browser.useGroups) }
        Platform.Menu {
            title: "Group By"
            enabled: bar.browser.useGroups
            Platform.MenuItem { text: "Kind"; checkable: true; checked: bar.browser.groupBy === 1; onTriggered: { bar.browser.setGroupBy(1); checked = Qt.binding(() => bar.browser.groupBy === 1); } }
            Platform.MenuItem { text: "Date Last Opened"; checkable: true; checked: bar.browser.groupBy === 2; onTriggered: { bar.browser.setGroupBy(2); checked = Qt.binding(() => bar.browser.groupBy === 2); } }
            Platform.MenuItem { text: "Date Modified"; checkable: true; checked: bar.browser.groupBy === 3; onTriggered: { bar.browser.setGroupBy(3); checked = Qt.binding(() => bar.browser.groupBy === 3); } }
            Platform.MenuItem { text: "Date Created"; checkable: true; checked: bar.browser.groupBy === 4; onTriggered: { bar.browser.setGroupBy(4); checked = Qt.binding(() => bar.browser.groupBy === 4); } }
        }
        Platform.Menu {
            title: "Sort By"
            Platform.MenuItem { text: "Name"; checkable: true; checked: bar.prefs.sortColumn === 0; onTriggered: { bar.browser.sortBy(0); checked = Qt.binding(() => bar.prefs.sortColumn === 0); } }
            Platform.MenuItem { text: "Kind"; checkable: true; checked: bar.prefs.sortColumn === 3; onTriggered: { bar.browser.sortBy(3); checked = Qt.binding(() => bar.prefs.sortColumn === 3); } }
            Platform.MenuItem { text: "Date Modified"; checkable: true; checked: bar.prefs.sortColumn === 1; onTriggered: { bar.browser.sortBy(1); checked = Qt.binding(() => bar.prefs.sortColumn === 1); } }
            Platform.MenuItem { text: "Size"; checkable: true; checked: bar.prefs.sortColumn === 2; onTriggered: { bar.browser.sortBy(2); checked = Qt.binding(() => bar.prefs.sortColumn === 2); } }
            Platform.MenuSeparator {}
            Platform.MenuItem { text: "Keep Folders on Top"; checkable: true; checked: bar.prefs.foldersFirst; onTriggered: bar.prefs.foldersFirst = !bar.prefs.foldersFirst }
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: bar.prefs.showSidebar ? "Hide Sidebar" : "Show Sidebar"; shortcut: "Ctrl+Alt+S"; onTriggered: bar.prefs.showSidebar = !bar.prefs.showSidebar }
        Platform.MenuItem { text: bar.prefs.showPathBar ? "Hide Path Bar" : "Show Path Bar"; shortcut: "Ctrl+Alt+P"; onTriggered: bar.prefs.showPathBar = !bar.prefs.showPathBar }
        Platform.MenuItem { text: bar.prefs.showStatusBar ? "Hide Status Bar" : "Show Status Bar"; shortcut: "Ctrl+/"; onTriggered: bar.prefs.showStatusBar = !bar.prefs.showStatusBar }
        Platform.MenuItem { text: bar.prefs.showHidden ? "Hide Hidden Files" : "Show Hidden Files"; shortcut: "Ctrl+Shift+."; onTriggered: bar.browser.toggleHidden() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: bar.viewOptionsShown ? "Hide View Options" : "Show View Options"; shortcut: "Ctrl+J"; onTriggered: bar.browser.toggleViewOptions() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Reload"; shortcut: "Ctrl+R"; onTriggered: bar.browser.reload() }
    }

    Platform.Menu {
        title: "Go"

        Platform.MenuItem { text: "Back"; shortcut: "Ctrl+["; enabled: bar.browser.canGoBack; onTriggered: bar.browser.goBack() }
        Platform.MenuItem { text: "Forward"; shortcut: "Ctrl+]"; enabled: bar.browser.canGoForward; onTriggered: bar.browser.goForward() }
        Platform.MenuItem { text: "Enclosing Folder"; shortcut: "Ctrl+Up"; enabled: bar.browser.canGoUp; onTriggered: bar.browser.goUp() }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Recents"; shortcut: "Ctrl+Shift+F"; onTriggered: bar.browser.go("recents:/") }
        Platform.MenuItem { text: "Documents"; shortcut: "Ctrl+Shift+O"; onTriggered: bar.browser.goStandard("documents") }
        Platform.MenuItem { text: "Desktop"; shortcut: "Ctrl+Shift+D"; onTriggered: bar.browser.goStandard("desktop") }
        Platform.MenuItem { text: "Downloads"; shortcut: "Ctrl+Alt+L"; onTriggered: bar.browser.goStandard("downloads") }
        Platform.MenuItem { text: "Home"; shortcut: "Ctrl+Shift+H"; onTriggered: bar.browser.goHome() }
        Platform.MenuItem { text: "Computer"; shortcut: "Ctrl+Shift+C"; onTriggered: bar.browser.go("file:///") }
        Platform.MenuItem { text: "Network"; shortcut: "Ctrl+Shift+K"; onTriggered: bar.browser.go("remote:/") }
        Platform.MenuItem { text: "Applications"; shortcut: "Ctrl+Shift+A"; onTriggered: bar.browser.go("applications:/") }
        Platform.MenuItem { text: "Trash"; onTriggered: bar.browser.go("trash:/") }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Go to Folder…"; shortcut: "Ctrl+Shift+G"; onTriggered: bar.goToFolder() }
        Platform.MenuItem { text: "Connect to Server…"; shortcut: "Ctrl+K"; onTriggered: bar.connectToServer() }
    }

    Platform.Menu {
        title: "Window"

        Platform.MenuItem { text: "Minimize"; shortcut: "Ctrl+M"; onTriggered: bar.minimizeRequested() }
        Platform.MenuItem {
            text: "Zoom"
            onTriggered: bar.zoomRequested()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "Show Previous Tab"; shortcut: "Ctrl+Shift+Tab"; enabled: bar.hasTabs; onTriggered: bar.browser.showPreviousTab() }
        Platform.MenuItem { text: "Show Next Tab"; shortcut: "Ctrl+Tab"; enabled: bar.hasTabs; onTriggered: bar.browser.showNextTab() }
        Platform.MenuItem { text: "Move Tab to New Window"; enabled: bar.hasTabs; onTriggered: bar.moveTabToNewWindow() }
        Platform.MenuItem { text: "Merge All Windows"; onTriggered: bar.mergeAllWindows() }
        Platform.MenuSeparator {}
        Platform.MenuItem {
            text: bar.browser.tabBarShown ? "Hide Tab Bar" : "Show Tab Bar"
            shortcut: "Ctrl+Shift+T"
            // The bar stays while there is more than one tab.
            enabled: !bar.hasTabs
            onTriggered: bar.browser.toggleTabBar()
        }
        Platform.MenuSeparator {}
        Platform.MenuItem { text: "New Window"; onTriggered: files.newWindow(bar.browser.currentUrl, []) }
    }

    // Help, always the last menu on WaveOS: the menu bar puts its search field at the top
    // (it finds the other menus' entries), and the app's help after it. WaveOS has no help
    // books, so it says what WaveOS says of an app with none.
    Platform.Menu {
        title: "Help"

        Platform.MenuItem { text: "Files Help"; onTriggered: bar.helpRequested() }
    }
}
