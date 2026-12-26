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

    // Its tabs, as WaveOS's Files windows have them: each its own folder, the folders gone
    // through (Back and Forward), view and selection. The tab shown lives in the window's own
    // properties (currentUrl, backList...); the others are kept here as tabState() gives
    // them, and swapped in when one is chosen. One tab is no tab bar, unless asked for.
    property var tabs: []
    property int currentTab: 0
    readonly property bool tabBarShown: tabs.length > 1 || prefs.showTabBar
    readonly property real tabBarHeight: tabBarShown ? Look.tabBarHeight : 0

    // The folder shown, and the folders gone through: what Back and Forward walk along.
    property string currentUrl: ""
    property var backList: []
    property var forwardList: []
    // 0 icons, 1 list, 2 columns, 3 gallery.
    property int viewMode: prefs.viewMode
    // The item being renamed (its URL as the folder lists it), if one is.
    property string renameUrl: ""
    // The search field is open, and what is typed in it.
    property bool searching: false
    property string searchText: ""
    // A file operation of this window's is under way whose results it selects.
    property bool expectCreated: false
    property bool expectArrival: false
    // Typing a name selects the item it starts.
    property string typed: ""

    readonly property var panel: Tokens.sidebarLooks.panel
    readonly property bool sidebarShown: prefs.showSidebar
    readonly property real glassRight: sidebarShown ? prefs.sidebarWidth - panel.margin : 0
    readonly property real contentX: sidebarShown ? glassRight + Look.contentGap : 0
    readonly property real bottomBars: (prefs.showPathBar ? Look.pathBarHeight : 0) + (prefs.showStatusBar ? Look.statusBarHeight : 0)
    // The model the view's selection is in: the folder's, or in the column view that of
    // the column in use.
    readonly property FolderModel activeModel: viewLoader.item && viewLoader.item.activeModel ? viewLoader.item.activeModel : folder
    readonly property bool canGoBack: backList.length > 0
    readonly property bool canGoForward: forwardList.length > 0
    readonly property bool canGoUp: FileOps.parentUrl(currentUrl) !== "" && !folder.isVirtual
    readonly property int selectionCount: activeModel ? activeModel.selectionCount : 0
    readonly property bool folderWritable: folder.writable
    property alias sortColumn: prefs.sortColumn
    property alias sortOrder: prefs.sortOrder
    property alias foldersFirst: prefs.foldersFirst
    property alias showHidden: prefs.showHidden
    property alias showSidebar: prefs.showSidebar
    property alias showPathBar: prefs.showPathBar
    property alias showStatusBar: prefs.showStatusBar

    // Groups: Recents keeps its own choice, every other folder shares one. Only the icon
    // and list views show groups.
    readonly property bool inRecents: currentUrl.startsWith("recents:")
    readonly property bool useGroups: inRecents ? prefs.recentsUseGroups : prefs.useGroups
    readonly property int groupBy: inRecents ? prefs.recentsGroupBy : prefs.groupBy
    function setUseGroups(on) {
        if (inRecents)
            prefs.recentsUseGroups = on;
        else
            prefs.useGroups = on;
    }
    function setGroupBy(by) {
        if (by === 0) {
            setUseGroups(false);
            return;
        }
        if (inRecents)
            prefs.recentsGroupBy = by;
        else
            prefs.groupBy = by;
        setUseGroups(true);
    }

    // The icon view's sizes, as View Options has them: the cell is the icon and the
    // spacing across (64 + 50 = 114, as measured) and the icon, two lines of name and some
    // of the spacing down (8 + 64 + 6 + 30 + 22 = 130); with the names at the right, the
    // icon and up to eleven ems of name across.
    property alias iconSize: prefs.iconSize
    property alias gridSpacing: prefs.gridSpacing
    property alias textSize: prefs.textSize
    property alias labelRight: prefs.labelRight
    property alias showIconPreview: prefs.showIconPreview
    readonly property int labelLine: Math.round(prefs.textSize * Look.iconLabelLine / Look.iconLabelSize)
    readonly property real labelWidth: labelRight ? prefs.textSize * Look.rightLabelEms
                                                  : iconCellWidth - (Look.iconCellWidth - Look.iconLabelWidth)
    readonly property real iconCellWidth: labelRight
        ? Math.round(prefs.iconSize + 14 + prefs.textSize * Look.rightLabelEms + prefs.gridSpacing * 0.4)
        : Math.max(prefs.iconSize, 40) + prefs.gridSpacing
    readonly property real iconCellHeight: labelRight
        ? Math.round(Math.max(prefs.iconSize, 2 * labelLine) + 8 + prefs.gridSpacing * 0.3)
        : Math.round(Look.iconTop + prefs.iconSize + Look.iconLabelGap + 2 * labelLine
                     + prefs.gridSpacing * (Look.iconCellHeight - Look.iconTop - Look.iconSize - Look.iconLabelGap - 2 * Look.iconLabelLine) / Look.gridSpacingDefault)

    title: folder.title
    width: prefs.windowWidth
    height: prefs.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Settings {
        id: prefs
        category: "Window"
        property int windowWidth: Look.windowWidth
        property int windowHeight: Look.windowHeight
        property real sidebarWidth: Look.sidebarWidth
        property int viewMode: 0
        property bool showHidden: false
        property bool showSidebar: true
        property bool showPathBar: false
        property bool showStatusBar: false
        property bool foldersFirst: false
        property int sortColumn: 0
        property int sortOrder: Qt.AscendingOrder
        // View > Use Groups, and what by (FolderModel.groupBy); Recents has its own, in
        // groups by the date things were opened at first.
        property bool useGroups: false
        property int groupBy: 1
        property bool recentsUseGroups: true
        property int recentsGroupBy: 2
        // View Options, for the icon view.
        property int iconSize: Look.iconSize
        property int gridSpacing: Look.gridSpacingDefault
        property int textSize: Look.iconLabelSize
        property bool labelRight: false
        property bool showIconPreview: true
        // Window > Show Tab Bar: the bar even with one tab.
        property bool showTabBar: false
    }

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
        url: window.currentUrl
        showHidden: prefs.showHidden
        // Recents is in the order things were opened, newest first.
        sortColumn: window.currentUrl.startsWith("recents:") ? 4 : prefs.sortColumn
        sortOrder: window.currentUrl.startsWith("recents:") ? Qt.DescendingOrder : prefs.sortOrder
        foldersFirst: prefs.foldersFirst
        groupBy: window.useGroups && (window.viewMode === 0 || window.viewMode === 1) ? window.groupBy : 0
        filter: window.searching ? window.searchText : ""
        onRedirected: (url) => window.currentUrl = url
        onSelectionRestored: (row) => {
            if (viewLoader.item)
                viewLoader.item.ensureVisible(row);
        }
    }

    // ---- Going places ----------------------------------------------------------------

    function go(url) {
        if (!url || url === currentUrl)
            return;
        if (currentUrl !== "")
            backList = backList.concat([currentUrl]);
        forwardList = [];
        show(url);
    }
    // Shows `url` without touching the history.
    function show(url) {
        renameUrl = "";
        if (searching && !url.startsWith("filenamesearch:"))
            closeSearch();
        currentUrl = url;
        const remembered = files.viewModeFor(url);
        viewMode = remembered >= 0 ? remembered : prefs.viewMode;
    }
    function goBack() {
        if (!canGoBack)
            return;
        const from = currentUrl;
        forwardList = [currentUrl].concat(forwardList);
        const to = backList[backList.length - 1];
        backList = backList.slice(0, -1);
        show(to);
        folder.selectUrls([from]);
    }
    function goForward() {
        if (!canGoForward)
            return;
        backList = backList.concat([currentUrl]);
        const to = forwardList[0];
        forwardList = forwardList.slice(1);
        show(to);
    }
    // The enclosing folder, with the one left selected in it.
    function goUp() {
        const up = FileOps.parentUrl(currentUrl);
        if (!up || folder.isVirtual)
            return;
        const from = currentUrl;
        go(up);
        folder.selectUrls([from]);
    }
    function goHome() { go(FileOps.homeUrl); }
    function goStandard(which) { go(FileOps.standardUrl(which)); }
    function setViewMode(mode) {
        viewMode = mode;
        prefs.viewMode = mode;
        files.setViewModeFor(currentUrl, mode);
    }

    // Opens what is in `model` at `row`: a folder here (or in a new window), a file with
    // its app.
    function openRow(model, row, newWindow) {
        if (row < 0)
            return;
        const url = model.urlAt(row);
        if (model.isDirAt(row)) {
            if (newWindow)
                files.newWindow(url, []);
            else
                go(url);
        } else {
            FileOps.open([url]);
        }
    }
    // Opens everything selected: one folder here, several each in a window of its own,
    // files with their apps.
    function openSelection(newWindow) {
        const model = activeModel;
        if (!model || model.selectionCount === 0)
            return;
        const files = [];
        const folders = [];
        for (let row = 0; row < model.count; ++row) {
            if (!model.isSelected(row))
                continue;
            (model.isDirAt(row) ? folders : files).push(model.urlAt(row));
        }
        if (files.length > 0)
            FileOps.open(files);
        if (folders.length === 1 && !newWindow)
            go(folders[0]);
        else
            for (const url of folders)
                files.newWindow(url, []);
    }
    function selectedUrls() {
        return activeModel ? activeModel.selectedUrls() : [];
    }
    // What Share and Tags act on: the selection, or with nothing selected the folder shown,
    // as Files's toolbar has it (a folder on disk; not a search, Recents or the trash).
    readonly property bool folderShareable: currentUrl.startsWith("file:")
    function shareUrls() {
        const urls = selectedUrls();
        return urls.length > 0 ? urls : folderShareable ? [currentUrl] : [];
    }
    // The folder new things go in: the one shown, unless it is a search or Recents.
    function targetFolder() {
        return folder.isVirtual || folder.isTrash ? "" : currentUrl;
    }

    // ---- Tabs ------------------------------------------------------------------------

    // The tab shown, as it stands, to keep while another is shown.
    function tabState() {
        return {
            url: currentUrl, back: backList, forward: forwardList, viewMode: viewMode,
            selection: folder.selectedUrls(), title: folder.title
        };
    }
    // Every tab, the one shown as it stands.
    function allTabs() {
        const all = tabs.slice();
        all[currentTab] = tabState();
        return all;
    }
    // Shows a tab kept with tabState(): its folder, history, view and selection.
    function restoreTab(tab) {
        renameUrl = "";
        if (searching) {
            searching = false;
            searchText = "";
        }
        backList = tab.back || [];
        forwardList = tab.forward || [];
        currentUrl = tab.url;
        viewMode = tab.viewMode !== undefined ? tab.viewMode : prefs.viewMode;
        if (tab.selection && tab.selection.length > 0)
            folder.selectUrls(tab.selection);
        else
            folder.clearSelection();
        if (viewLoader.item)
            viewLoader.item.forceActiveFocus();
    }
    // File > New Tab (⌃T): a tab after the one shown, at the place new windows open, shown.
    function newTab(url) {
        const all = allTabs();
        const at = currentTab + 1;
        const target = url || files.defaultUrl();
        const remembered = files.viewModeFor(target);
        const tab = { url: target, back: [], forward: [], viewMode: remembered >= 0 ? remembered : prefs.viewMode, selection: [], title: "" };
        all.splice(at, 0, tab);
        tabs = all;
        currentTab = at;
        restoreTab(tab);
    }
    function selectTab(index) {
        if (index === currentTab || index < 0 || index >= tabs.length)
            return;
        const all = allTabs();
        tabs = all;
        currentTab = index;
        restoreTab(all[index]);
    }
    // Closes a tab; the last one closes the window. The tab shown gives way to the one
    // after it (or before it, at the end).
    function closeTab(index) {
        if (tabs.length <= 1) {
            window.close();
            return;
        }
        const all = allTabs();
        all.splice(index, 1);
        const wasShown = index === currentTab;
        const next = index < currentTab ? currentTab - 1 : Math.min(currentTab, all.length - 1);
        tabs = all;
        currentTab = next;
        if (wasShown)
            restoreTab(all[next]);
    }
    function showNextTab() {
        if (tabs.length > 1)
            selectTab((currentTab + 1) % tabs.length);
    }
    function showPreviousTab() {
        if (tabs.length > 1)
            selectTab((currentTab + tabs.length - 1) % tabs.length);
    }
    // Window > Move Tab to New Window: the tab shown, history and all, in a window of its own.
    function moveTabToNewWindow() {
        if (tabs.length <= 1)
            return;
        const tab = tabState();
        closeTab(currentTab);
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
        tabs = all;
        for (const other of others)
            other.close();
    }
    function toggleTabBar() {
        if (tabs.length <= 1)
            prefs.showTabBar = !prefs.showTabBar;
    }

    // ---- Doing things ----------------------------------------------------------------

    function newFolder() {
        const target = targetFolder();
        if (!target || !folder.writable)
            return;
        expectCreated = true;
        FileOps.newFolder(target);
    }
    function startRename() {
        const model = activeModel;
        if (!model || model.selectionCount !== 1 || model.isVirtual || model.isTrash)
            return;
        const row = model.currentRow >= 0 && model.isSelected(model.currentRow) ? model.currentRow : firstSelectedRow(model);
        if (row < 0)
            return;
        renameUrl = model.data(model.index(row, 0), FolderModel.UrlRole);
        if (viewLoader.item)
            viewLoader.item.ensureVisible(row);
    }
    function firstSelectedRow(model) {
        for (let row = 0; row < model.count; ++row)
            if (model.isSelected(row))
                return row;
        return -1;
    }
    function finishRename(url, name) {
        if (renameUrl === url)
            renameUrl = "";
        FileOps.rename(url, name);
        if (viewLoader.item)
            viewLoader.item.forceActiveFocus();
    }
    function cancelRename() {
        renameUrl = "";
        if (viewLoader.item)
            viewLoader.item.forceActiveFocus();
    }
    function moveToTrash() {
        const urls = selectedUrls();
        if (urls.length === 0)
            return;
        if (folder.isTrash) {
            deleteImmediately();
            return;
        }
        FileOps.trash(urls);
    }
    function deleteImmediately() {
        const urls = selectedUrls();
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
    function putBack() { FileOps.restore(selectedUrls()); }
    function duplicate() {
        if (folder.isVirtual || folder.isTrash)
            return;
        expectArrival = true;
        FileOps.duplicate(selectedUrls());
    }
    function makeAlias() {
        if (folder.isVirtual || folder.isTrash)
            return;
        expectArrival = true;
        FileOps.makeAlias(selectedUrls());
    }
    function copy() { FileOps.copyToClipboard(selectedUrls(), false); }
    function cut() {
        if (!folder.isVirtual)
            FileOps.copyToClipboard(selectedUrls(), true);
    }
    function paste() {
        const target = targetFolder();
        if (!target || !FileOps.canPaste)
            return;
        expectArrival = true;
        FileOps.paste(target);
    }
    function selectAll() {
        if (activeModel)
            activeModel.selectAll();
    }
    // Get Info: a window of its own for each item selected (at most ten at once), or the
    // folder's with nothing selected; asked again for an item whose window is
    // open, that window comes forward.
    property var infoWindows: []
    function getInfo() {
        const model = activeModel;
        if (!model)
            return;
        const items = [];
        for (let row = 0; row < model.count && items.length < 10; ++row) {
            if (model.isSelected(row))
                items.push(model.itemAt(row));
        }
        if (items.length === 0) {
            const parent = FileOps.parentUrl(currentUrl);
            items.push({
                name: folder.title, url: currentUrl, iconName: folder.iconName, isDir: true,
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
        const made = infoComponent.createObject(window, { item: item, host: window });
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
        host: window
    }
    function toggleHidden() { prefs.showHidden = !prefs.showHidden; }
    function reload() { folder.reload(); }
    function openSearch() {
        searching = true;
        toolbar.focusSearch();
    }
    function closeSearch() {
        searching = false;
        searchText = "";
        if (currentUrl.startsWith("filenamesearch:"))
            goBack();
        if (viewLoader.item)
            viewLoader.item.forceActiveFocus();
    }
    // Searches every folder inside the one shown for names with the text in them.
    function searchDeeper(text) {
        if (!text)
            return;
        let scope = currentUrl;
        if (scope.startsWith("filenamesearch:")) {
            const query = scope.substring(scope.indexOf("?") + 1).split("&");
            scope = decodeURIComponent((query.find(part => part.startsWith("url=")) || "url=").substring(4));
            backList = backList.slice(0, -1).concat([]);
        }
        if (!scope || folder.isVirtual && !scope.startsWith("file:"))
            scope = FileOps.homeUrl;
        go("filenamesearch:?search=" + encodeURIComponent(text) + "&url=" + encodeURIComponent(scope) + "&checkContent=no");
    }
    function sortBy(column) {
        if (prefs.sortColumn === column) {
            prefs.sortOrder = prefs.sortOrder === Qt.AscendingOrder ? Qt.DescendingOrder : Qt.AscendingOrder;
        } else {
            prefs.sortColumn = column;
            // Names A to Z, dates newest first, sizes largest first, kinds A to Z.
            prefs.sortOrder = column === 1 || column === 2 ? Qt.DescendingOrder : Qt.AscendingOrder;
        }
    }

    // The keys every view shares. `columns` is how many items there are in a row of the
    // view (1 for a list); `view` scrolls to a row with ensureVisible().
    function handleKey(event, model, columns, view) {
        const ctrl = event.modifiers & Qt.ControlModifier;
        const shift = event.modifiers & Qt.ShiftModifier;
        const move = (delta) => {
            const n = model.count;
            if (n === 0)
                return;
            let row = model.currentRow;
            row = row < 0 ? (delta > 0 ? 0 : n - 1) : Math.max(0, Math.min(n - 1, row + delta));
            model.select(row, shift ? 2 : 0);
            view.ensureVisible(row);
        };
        switch (event.key) {
        case Qt.Key_Space:
            // Quick Look; ^Y too.
            toggleQuickLook();
            event.accepted = true;
            return;
        case Qt.Key_Y:
            if (ctrl) {
                toggleQuickLook();
                event.accepted = true;
                return;
            }
            break;
        case Qt.Key_Down:
            if (ctrl)
                openSelection(false);
            else
                move(columns);
            event.accepted = true;
            return;
        case Qt.Key_Up:
            if (ctrl)
                goUp();
            else
                move(-columns);
            event.accepted = true;
            return;
        case Qt.Key_Right:
            if (columns > 1) {
                move(1);
                event.accepted = true;
            }
            return;
        case Qt.Key_Left:
            if (columns > 1) {
                move(-1);
                event.accepted = true;
            }
            return;
        case Qt.Key_Home:
            if (model.count) {
                model.select(0, shift ? 2 : 0);
                view.ensureVisible(0);
            }
            event.accepted = true;
            return;
        case Qt.Key_End:
            if (model.count) {
                model.select(model.count - 1, shift ? 2 : 0);
                view.ensureVisible(model.count - 1);
            }
            event.accepted = true;
            return;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            // Return renames; ⌘O and ⌘↓ open.
            if (ctrl)
                openSelection(false);
            else if (model.selectionCount === 1 && !model.isVirtual && !model.isTrash)
                startRename();
            else
                openSelection(false);
            event.accepted = true;
            return;
        case Qt.Key_F2:
            startRename();
            event.accepted = true;
            return;
        case Qt.Key_Escape:
            if (searching)
                closeSearch();
            else
                model.clearSelection();
            event.accepted = true;
            return;
        case Qt.Key_Backspace:
            if (!ctrl && !shift) {
                goBack();
                event.accepted = true;
            }
            return;
        }
        // Typing a name selects the first item it starts.
        if (!ctrl && !(event.modifiers & Qt.AltModifier) && event.text.length > 0 && event.text.charCodeAt(0) >= 32) {
            typed += event.text;
            typeTimer.restart();
            const row = model.findPrefix(typed, 0);
            if (row >= 0) {
                model.select(row, 0);
                view.ensureVisible(row);
            }
            event.accepted = true;
        }
    }
    // ---- Quick Look ------------------------------------------------------------------

    // What Quick Look shows: the item current in the selection, or its first.
    function quickLookItem() {
        const model = activeModel;
        if (!model || model.selectionCount === 0)
            return null;
        const row = model.currentRow >= 0 && model.isSelected(model.currentRow) ? model.currentRow : firstSelectedRow(model);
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
        const model = activeModel;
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
            if (viewLoader.item)
                viewLoader.item.ensureVisible(row);
        }
        quickLook.showItem(quickLookItem());
    }
    QuickLook {
        id: quickLook
        host: window
    }
    // While it is open it follows the selection, as a click in Files moves it.
    Connections {
        target: window.activeModel
        enabled: quickLook.visible
        function onCurrentRowChanged() {
            const next = window.quickLookItem();
            if (next && (!quickLook.item || next.url !== quickLook.item.url))
                quickLook.showItem(next);
        }
    }

    Timer {
        id: typeTimer
        interval: 1000
        onTriggered: window.typed = ""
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
        const model = activeModel;
        itemMenu.model = model;
        itemMenu.row = model ? model.currentRow : -1;
        itemMenu.onBackground = !model || model.selectionCount === 0;
        itemMenu.prepare();
        itemMenu.popupUnder(button, 0, button.height + 6);
    }
    function copyPaths() {
        FileOps.copyPaths(selectedUrls());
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
        host: window
    }

    // Keys that are not in the menus: the other ways of writing ⇧⌘. (Shift makes "." a
    // ">" on most keyboards), and the keys Linux file managers have taught (Delete, Alt
    // and the arrows, F5).
    Shortcut { sequence: "Ctrl+H"; onActivated: window.toggleHidden() }
    Shortcut { sequence: "Delete"; onActivated: window.moveToTrash() }
    Shortcut { sequences: ["Shift+Delete", "Ctrl+Alt+Backspace"]; onActivated: window.deleteImmediately() }
    Shortcut { sequences: ["Alt+Left", "Back"]; onActivated: window.goBack() }
    Shortcut { sequences: ["Alt+Right", "Forward"]; onActivated: window.goForward() }
    Shortcut { sequence: "Alt+Up"; onActivated: window.goUp() }
    Shortcut { sequence: "F5"; onActivated: window.reload() }
    Shortcut { sequence: "Ctrl+Shift+Alt+Backspace"; onActivated: FileOps.emptyTrash() }

    AppMenuBar {
        host: window
        prefs: prefs
    }

    Connections {
        target: FileOps
        function onFolderCreated(url) {
            if (!window.expectCreated)
                return;
            window.expectCreated = false;
            folder.selectUrls([url]);
            window.renameUrl = url;
        }
        function onItemsArrived(dir, urls) {
            if (!window.expectArrival)
                return;
            window.expectArrival = false;
            if (FileOps.isInside(dir, window.currentUrl) && dir.replace(/\/$/, "") === window.currentUrl.replace(/\/$/, ""))
                folder.selectUrls(urls);
        }
        function onRenamed(from, to) {
            if (folder.rowForUrl(to) >= 0 || FileOps.parentUrl(to) === window.currentUrl)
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
                window.go(url);
        }
    }

    Component.onCompleted: {
        if (startTabs && startTabs.length > 0) {
            tabs = startTabs;
            currentTab = Math.max(0, Math.min(startTabIndex, startTabs.length - 1));
            restoreTab(tabs[currentTab]);
            return;
        }
        show(startUrl);
        if (startSelection && startSelection.length > 0)
            folder.selectUrls(startSelection);
        tabs = [tabState()];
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

    Item {
        id: frame
        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

        // The window's shape: the kit's window corners, continuous as WaveOS draws them.
        SquircleRect {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            color: "white"
            visible: false
            layer.enabled: true
        }

        Item {
            id: content
            anchors.fill: parent

            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            // The window's own background, with a hole where the sidebar's glass is: in a
            // window in use the desktop shows through the glass, blurred, and round it is the
            // window's colour, as in every WaveOS window with a sidebar. In a window not in
            // use the glass is flat (#f5f5f5 on white) and the window whole.
            WindowBackground {
                anchors.fill: parent
                sidebar: sidebar
            }

            // The folder, in the view chosen; under the tab bar, when there is one, as if the
            // toolbar were that much taller.
            Item {
                id: viewArea
                x: window.contentX
                y: window.tabBarHeight
                width: parent.width - x
                height: parent.height - window.bottomBars - y

                Loader {
                    id: viewLoader
                    anchors.fill: parent
                    focus: true
                    sourceComponent: window.viewMode === 1 ? listComponent : window.viewMode === 2 ? columnComponent : window.viewMode === 3 ? galleryComponent : iconComponent
                    onLoaded: item.forceActiveFocus()
                }

                // What could not be listed, and an empty folder's quiet.
                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: Look.toolbarHeight / 2
                    width: parent.width - 80
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: window.viewMode !== 2 && (folder.errorText !== "" || (!folder.loading && folder.count === 0 && (window.searching || folder.isTrash)))
                    text: folder.errorText !== "" ? folder.errorText
                          : window.searching ? "No Results" : "Trash is empty"
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: folder.errorText !== "" ? 13 : 17
                    font.weight: Font.DemiBold
                }

                // The trash's own bar, as Files shows it.
                Rectangle {
                    visible: folder.isTrash && window.viewMode !== 2
                    y: Look.toolbarHeight
                    width: parent.width
                    height: 34
                    color: Tokens.colors.windowBackground
                    Text {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Trash"
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Tokens.colors.labelsPrimary
                    }
                    PushButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Empty"
                        controlSize: Design.Small
                        enabled: !FileOps.trashEmpty
                        onClicked: window.emptyTrash()
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Tokens.colors.labelsQuinary
                    }
                }
            }

            Component {
                id: iconComponent
                IconView {
                    folder: folder
                    host: window
                    topInset: folder.isTrash ? 34 : 0
                }
            }
            Component {
                id: listComponent
                ListMode {
                    folder: folder
                    host: window
                    topInset: folder.isTrash ? 34 : 0
                }
            }
            Component {
                id: columnComponent
                ColumnMode {
                    folder: folder
                    host: window
                }
            }
            Component {
                id: galleryComponent
                GalleryMode {
                    folder: folder
                    host: window
                    topInset: folder.isTrash ? 34 : 0
                }
            }

            // The bars along the bottom, when asked for in the View menu.
            Column {
                x: window.contentX
                y: parent.height - window.bottomBars
                width: parent.width - x

                PathBar {
                    width: parent.width
                    visible: prefs.showPathBar
                    host: window
                }
                StatusBar {
                    width: parent.width
                    visible: prefs.showStatusBar
                    folder: window.activeModel
                    freeSpace: folder.freeSpace
                }
            }

            // WaveOS's scroll edge: what scrolls under the toolbar fades into the window.
            Rectangle {
                x: window.contentX
                y: window.tabBarHeight
                width: parent.width - x
                height: Look.toolbarHeight + Look.edgeFade * 0.25
                gradient: Gradient {
                    GradientStop { position: 0; color: Tokens.colors.windowBackground }
                    GradientStop { position: 0.62; color: Qt.rgba(Tokens.colors.windowBackground.r, Tokens.colors.windowBackground.g, Tokens.colors.windowBackground.b, 0.86) }
                    GradientStop { position: 1; color: Qt.rgba(Tokens.colors.windowBackground.r, Tokens.colors.windowBackground.g, Tokens.colors.windowBackground.b, 0) }
                }
            }

            // The tabs, under the toolbar and over the folder.
            FilesTabBar {
                visible: window.tabBarShown
                host: window
                x: window.contentX
                y: Look.toolbarHeight
                width: parent.width - x
            }

            FilesToolbar {
                id: toolbar
                host: window
                x: window.contentX
                width: parent.width - x
                navX: window.sidebarShown ? Look.navGap - Look.contentGap : Look.controlsX + 84 - window.contentX
            }

            Sidebar {
                id: sidebar
                visible: window.sidebarShown
                width: prefs.sidebarWidth
                height: parent.height
                host: window
            }

            // The traffic lights: on the sidebar, or at the toolbar's start without it.
            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }

            // Dragging the sidebar's edge makes it wider or narrower.
            MouseArea {
                visible: window.sidebarShown
                x: window.glassRight - 3
                y: Look.toolbarHeight
                width: 8
                height: parent.height - y
                cursorShape: Qt.SplitHCursor
                property real pressX: 0
                property real startWidth: 0
                onPressed: (mouse) => {
                    pressX = mapToItem(content, mouse.x, 0).x;
                    startWidth = prefs.sidebarWidth;
                }
                onPositionChanged: (mouse) => {
                    if (!pressed)
                        return;
                    const now = mapToItem(content, mouse.x, 0).x;
                    prefs.sidebarWidth = Math.max(Look.sidebarMinimumWidth, Math.min(Look.sidebarMaximumWidth, startWidth + now - pressX));
                }
            }
        }

        // The line just inside a dark window, as WaveOS draws it (none in Light).
        SquircleRect {
            anchors.fill: parent
            visible: Tokens.dark
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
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

    // Go to Folder (⇧⌘G) and Connect to Server (⌘K): a place typed in.
    Sheet {
        id: goSheet
        property bool connecting: false
        parent: window.contentItem
        width: Look.sheetWidth
        onOpened: {
            goField.text = connecting ? "smb://" : "";
            goField.forceActiveFocus();
        }
        onClosed: if (viewLoader.item) viewLoader.item.forceActiveFocus()

        Column {
            width: parent.width
            spacing: Tokens.sheetLooks.spacing

            Text {
                text: goSheet.connecting ? "Connect to Server" : "Go to Folder"
                font.pixelSize: 13
                font.weight: Font.Bold
                color: Tokens.colors.labelsPrimary
            }
            TextField {
                id: goField
                width: parent.width
                placeholderText: goSheet.connecting ? "smb://server/share, sftp://user@host" : "~/Documents, /usr/share"
                onAccepted: goButton.clicked()
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                PushButton {
                    text: "Cancel"
                    onClicked: goSheet.close()
                }
                PushButton {
                    id: goButton
                    text: goSheet.connecting ? "Connect" : "Go"
                    style: PushButton.Preferred
                    enabled: goField.text.trim().length > 0
                    onClicked: {
                        const url = FileOps.resolve(goField.text, window.currentUrl);
                        goSheet.close();
                        if (url)
                            window.go(url);
                    }
                }
            }
        }
    }
    function goToFolder() {
        goSheet.connecting = false;
        goSheet.open();
    }
    function connectToServer() {
        goSheet.connecting = true;
        goSheet.open();
    }
}
