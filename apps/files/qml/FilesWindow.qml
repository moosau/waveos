pragma ComponentBehavior: Bound
import QtCore
import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSFiles

// A Files window: the design system's sidebar at the left (its glass inside the window's
// edge, the traffic lights on it), the toolbar along the top (Back and Forward, the
// folder's name, the view, group, share, tags and action buttons, search), and the folder
// under it in one of four views: icons, a list, columns, or the gallery. Space shows the
// file selected in Quick Look. The window draws its own
// frame, as Files's does, with the kit's corners and shadow.
Window {
    id: window

    // Where it opens, and what is selected there (a file shown "in its folder"); or the tabs
    // it opens with (a tab moved to a window of its own), and which of them is shown.
    required property string startUrl
    property var startSelection: []
    property var startTabs: []
    property int startTabIndex: 0

    FilesPreferences { id: prefs }
    FileBrowser {
        id: browser
        prefs: prefs
        folder: folder
        currentView: workspace.currentView
        onCloseRequested: window.close()
        onSearchRequested: workspace.focusSearch()
        onShowItemMenu: (model, row, position) => window.showItemMenu(model, row, position)
        onShowBackgroundMenu: (model, position) => window.showBackgroundMenu(model, position)
        onShowActionMenu: button => window.showActionMenu(button)
        onToggleViewOptions: window.toggleViewOptions()
        onToggleQuickLook: window.toggleQuickLook()
        onGetInfo: window.getInfo()
        onDeleteImmediately: window.deleteImmediately()
        onEmptyTrash: window.emptyTrash()
    }
    function allTabs() { return browser.allTabs(); }

    title: folder.title
    width: Math.min(prefs.windowWidth, Screen.desktopAvailableWidth)
    height: Math.min(prefs.windowHeight, Screen.desktopAvailableHeight)
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    onClosing: {
        if (window.visibility !== Window.Maximized) {
            prefs.windowWidth = window.width;
            prefs.windowHeight = window.height;
        }
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    FolderModel {
        id: folder
        url: browser.currentUrl
        showHidden: prefs.showHidden
        // Recents is in the order things were opened, newest first.
        sortColumn: browser.currentUrl.startsWith("recents:") ? 4 : prefs.sortColumn
        sortOrder: browser.currentUrl.startsWith("recents:") ? Qt.DescendingOrder : prefs.sortOrder
        foldersFirst: prefs.foldersFirst
        groupBy: browser.useGroups && (browser.viewMode === 0 || browser.viewMode === 1) ? browser.groupBy : 0
        filter: browser.searching ? browser.searchText : ""
        onRedirected: (url) => browser.currentUrl = url
        onSelectionRestored: (row) => {
            if (workspace.currentView)
                workspace.currentView.ensureVisible(row);
        }
    }

    // Window > Move Tab to New Window: the tab shown, history and all, in a window of its own.
    function moveTabToNewWindow() {
        if (browser.tabs.length <= 1)
            return;
        const tab = browser.tabState();
        browser.closeTab(browser.currentTab);
        files.newWindowWithTabs([tab], 0);
    }
    // Window > Merge All Windows: every other Files window's tabs after this one's, and
    // those windows closed.
    function mergeAllWindows() {
        const others = files.windows().filter(w => w !== window && w.allTabs !== undefined);
        if (others.length === 0)
            return;
        let all = allTabs();
        for (const other of others)
            all = all.concat(other.allTabs());
        browser.tabs = all;
        for (const other of others)
            other.close();
    }
    function deleteImmediately() {
        const urls = browser.selectedUrls();
        if (urls.length === 0)
            return;
        deleteAlert.urls = urls;
        deleteAlert.message = urls.length === 1
            ? "“" + FileOps.fileName(urls[0]) + "” will be deleted immediately. You can’t undo this action."
            : "These " + urls.length + " items will be deleted immediately. You can’t undo this action.";
        deleteAlert.open();
    }
    function emptyTrash() {
        if (!FileOps.trashEmpty)
            emptyAlert.open();
    }
    // Get Info: a window of its own for each item selected (at most ten at once), or the
    // folder's with nothing selected; asked again for an item whose window is
    // open, that window comes forward.
    property var infoWindows: []
    function getInfo() {
        const model = browser.activeModel;
        if (!model)
            return;
        const items = [];
        for (let row = 0; row < model.count && items.length < 10; ++row) {
            if (model.isSelected(row))
                items.push(model.itemAt(row));
        }
        if (items.length === 0) {
            const parent = FileOps.parentUrl(browser.currentUrl);
            items.push({
                name: folder.title, url: browser.currentUrl, iconName: folder.iconName, isDir: true,
                kind: "Folder", where: parent ? FileOps.displayPath(parent) : "", size: -1,
                created: "--", modified: "--", thumbnail: "", isFolderShown: true
            });
        }
        for (const item of items)
            showInfo(item);
    }
    function showInfo(item) {
        const open = infoWindows.find(w => w && w.item && w.item.url === item.url);
        if (open) {
            open.raise();
            open.requestActivate();
            return;
        }
        const made = infoComponent.createObject(window, { item: item });
        infoWindows = infoWindows.filter(w => w).concat([made]);
        made.closing.connect(() => {
            infoWindows = infoWindows.filter(w => w && w !== made);
            made.destroy();
        });
        made.show();
        made.requestActivate();
    }
    Component {
        id: infoComponent
        InfoSheet {}
    }

    // View > Show View Options: a panel of its own over the window, which follows the
    // window's folder and view.
    readonly property bool viewOptionsShown: viewOptions.visible
    function toggleViewOptions() {
        if (viewOptions.visible) {
            viewOptions.close();
        } else {
            viewOptions.show();
            viewOptions.requestActivate();
        }
    }
    ViewOptions {
        id: viewOptions
        host: browser
    }
    // ---- Quick Look ------------------------------------------------------------------

    // What Quick Look shows: the item current in the selection, or its first.
    function quickLookItem() {
        const model = browser.activeModel;
        if (!model || model.selectionCount === 0)
            return null;
        const row = model.currentRow >= 0 && model.isSelected(model.currentRow) ? model.currentRow : browser.firstSelectedRow(model);
        return row >= 0 ? model.itemAt(row) : null;
    }
    function toggleQuickLook() {
        if (quickLook.visible)
            quickLook.dismiss();
        else
            quickLook.showItem(quickLookItem());
    }
    // The arrows in Quick Look: on through the selection where several are selected, else
    // through the folder, the selection following.
    function quickLookStep(step) {
        const model = browser.activeModel;
        if (!model || model.count === 0)
            return;
        const selected = [];
        for (let row = 0; row < model.count; ++row) {
            if (model.isSelected(row))
                selected.push(row);
        }
        if (selected.length > 1) {
            const at = Math.max(0, selected.indexOf(model.currentRow));
            model.currentRow = selected[(at + step + selected.length) % selected.length];
        } else {
            const row = Math.max(0, Math.min(model.count - 1, model.currentRow + step));
            model.select(row, 0);
            if (workspace.currentView)
                workspace.currentView.ensureVisible(row);
        }
        quickLook.showItem(quickLookItem());
    }
    QuickLook {
        id: quickLook
        host: window
        onStep: delta => window.quickLookStep(delta)
    }
    // While it is open it follows the selection, as a click in Files moves it.
    Connections {
        target: browser.activeModel
        enabled: quickLook.visible
        function onCurrentRowChanged() {
            const next = window.quickLookItem();
            if (next && (!quickLook.item || next.url !== quickLook.item.url))
                quickLook.showItem(next);
        }
    }

    // ---- Menus -----------------------------------------------------------------------

    // Opens `menu` at `point` (in the window), kept inside the window: a menu that would
    // reach past the screen's edge is cut short by the window manager, and inside its own
    // window Files knows where the edges are.
    function popupAt(menu, point) {
        const w = menu.implicitWidth - menu.roomLeft - menu.roomRight;
        const h = menu.implicitHeight - menu.roomTop - menu.roomBottom;
        let x = point.x;
        let y = point.y;
        if (x + w > window.width - 6)
            x = Math.max(6, x - w);
        if (y + h > window.height - 6)
            y = Math.max(6, Math.min(y - h, window.height - 6 - h));
        menu.popupUnder(window.contentItem, x, y);
    }
    function showItemMenu(model, row, point) {
        if (!model.isSelected(row))
            model.select(row, 0);
        itemMenu.model = model;
        itemMenu.row = row;
        itemMenu.onBackground = false;
        itemMenu.prepare();
        popupAt(itemMenu, point);
    }
    // The toolbar's action button: what a right click on the selection (or the folder)
    // shows, under the button.
    function showActionMenu(button) {
        const model = browser.activeModel;
        itemMenu.model = model;
        itemMenu.row = model ? model.currentRow : -1;
        itemMenu.onBackground = !model || model.selectionCount === 0;
        itemMenu.prepare();
        itemMenu.popupUnder(button, 0, button.height + 6);
    }
    function copyPaths() {
        FileOps.copyPaths(browser.selectedUrls());
    }
    function showBackgroundMenu(model, point) {
        model.clearSelection();
        itemMenu.model = model;
        itemMenu.row = -1;
        itemMenu.onBackground = true;
        itemMenu.prepare();
        popupAt(itemMenu, point);
    }

    ItemMenu {
        id: itemMenu
        browser: browser
    }

    // Keys that are not in the menus: the other ways of writing ⇧⌘. (Shift makes "." a
    // ">" on most keyboards), and the keys Linux file managers have taught (Delete, Alt
    // and the arrows, F5).
    Shortcut { sequence: "Ctrl+H"; onActivated: browser.toggleHidden() }
    Shortcut { sequence: "Delete"; onActivated: browser.moveToTrash() }
    Shortcut { sequences: ["Shift+Delete", "Ctrl+Alt+Backspace"]; onActivated: window.deleteImmediately() }
    Shortcut { sequences: ["Alt+Left", "Back"]; onActivated: browser.goBack() }
    Shortcut { sequences: ["Alt+Right", "Forward"]; onActivated: browser.goForward() }
    Shortcut { sequence: "Alt+Up"; onActivated: browser.goUp() }
    Shortcut { sequence: "F5"; onActivated: browser.reload() }
    Shortcut { sequence: "Ctrl+Shift+Alt+Backspace"; onActivated: FileOps.emptyTrash() }

    Alert {
        id: shortcuts
        parent: window.contentItem
        title: qsTr("Files shortcuts")
        message: qsTr("Ctrl+1–4   Switch views\nSpace   Quick Look\nCtrl+Shift+G   Go to Folder\nCtrl+K   Connect to Server")
        buttons: [qsTr("OK")]
        defaultButton: 0
    }

    AppMenuBar {
        viewOptionsShown: window.viewOptionsShown
        onMoveTabToNewWindow: window.moveTabToNewWindow()
        onMergeAllWindows: window.mergeAllWindows()
        onGoToFolder: window.goToFolder()
        onConnectToServer: window.connectToServer()
        browser: browser
        onCloseRequested: window.close()
        onMinimizeRequested: window.showMinimized()
        onZoomRequested: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized()
        onHelpRequested: shortcuts.open()
        prefs: prefs
    }

    Connections {
        target: FileOps
        function onFolderCreated(url) {
            if (!browser.expectCreated)
                return;
            browser.expectCreated = false;
            folder.selectUrls([url]);
            browser.renameUrl = url;
        }
        function onItemsArrived(dir, urls) {
            if (!browser.expectArrival)
                return;
            browser.expectArrival = false;
            if (FileOps.isInside(dir, browser.currentUrl) && dir.replace(/\/$/, "") === browser.currentUrl.replace(/\/$/, ""))
                folder.selectUrls(urls);
        }
        function onRenamed(from, to) {
            if (folder.rowForUrl(to) >= 0 || FileOps.parentUrl(to) === browser.currentUrl)
                folder.selectUrls([to]);
        }
        function onFailed(message) {
            if (window.active) {
                errorAlert.message = message;
                errorAlert.open();
            }
        }
    }
    Connections {
        target: Places
        function onReady(url) {
            if (window.active)
                browser.go(url);
        }
    }

    Component.onCompleted: {
        if (startTabs && startTabs.length > 0) {
            browser.tabs = startTabs;
            browser.currentTab = Math.max(0, Math.min(startTabIndex, startTabs.length - 1));
            browser.restoreTab(browser.tabs[browser.currentTab]);
            return;
        }
        browser.show(startUrl);
        if (startSelection && startSelection.length > 0)
            folder.selectUrls(startSelection);
        browser.tabs = [browser.tabState()];
    }

    // ---- The window ------------------------------------------------------------------

    // The kit's window shadow (its wide shadow and the hairline round the window), drawn
    // by the window manager.
    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    FilesWorkspace {
        id: workspace
        browser: browser
        preferences: prefs
        directory: folder
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    // ---- Sheets and alerts -----------------------------------------------------------

    Alert {
        id: emptyAlert
        parent: window.contentItem
        title: "Are you sure you want to permanently erase the items in the Trash?"
        message: "You can’t undo this action."
        buttons: ["Cancel", "Empty Trash"]
        defaultButton: 1
        destructiveButton: 1
        iconSource: Look.icon("user-trash-full")
        onButtonClicked: (index) => {
            if (index === 1)
                FileOps.emptyTrash();
            close();
        }
    }
    Alert {
        id: deleteAlert
        property var urls: []
        parent: window.contentItem
        title: "Are you sure you want to delete " + (urls.length === 1 ? "this item?" : "these items?")
        buttons: ["Cancel", "Delete"]
        defaultButton: 0
        destructiveButton: 1
        iconSource: Look.icon("dialog-warning")
        onButtonClicked: (index) => {
            if (index === 1)
                FileOps.deleteNow(urls);
            close();
        }
    }
    Alert {
        id: errorAlert
        parent: window.contentItem
        title: "The operation can’t be completed."
        buttons: ["OK"]
        iconSource: Look.icon("dialog-error")
        onButtonClicked: close()
    }

    DestinationSheet {
        id: goSheet
        parent: window.contentItem
        baseUrl: browser.currentUrl
        onNavigate: url => browser.go(url)
        onClosed: if (workspace.currentView) workspace.currentView.forceActiveFocus()
    }
    function goToFolder() { goSheet.show(false); }
    function connectToServer() { goSheet.show(true); }
}
