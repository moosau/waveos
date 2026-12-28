import QtQuick
import WaveOSFiles
import "Navigation.js" as Navigation

// Per-window navigation and selection. Native menus, dialogs and window
// lifecycle stay with the window, and views only receive this controller.
QtObject {
    id: browser
    required property FilesPreferences prefs
    required property FolderModel folder
    required property Item currentView
    readonly property string title: folder.title
    readonly property Timer typeTimer: Timer {
        interval: 1000
        onTriggered: browser.typed = ""
    }
    signal closeRequested()
    signal searchRequested()
    signal showItemMenu(var model, int row, point position)
    signal showBackgroundMenu(var model, point position)
    signal showActionMenu(Item button)
    signal toggleViewOptions()
    signal toggleQuickLook()
    signal emptyTrash()

    // Its tabs, as WaveOS's Files windows have them: each its own folder, the folders gone
    // through (Back and Forward), view and selection. The tab shown lives in the window's own
    // properties (currentUrl, backList...); the others are kept here as tabState() gives
    // them, and swapped in when one is chosen. One tab is no tab bar, unless asked for.
    property var tabs: []
    property int currentTab: 0
    readonly property bool tabBarShown: tabs.length > 1 || prefs.showTabBar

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
    property bool expectArrival: false
    // Typing a name selects the item it starts.
    property string typed: ""

    readonly property bool sidebarShown: prefs.showSidebar
    // The model the view's selection is in: the folder's, or in the column view that of
    // the column in use.
    readonly property FolderModel activeModel: currentView && currentView.activeModel ? currentView.activeModel : folder
    readonly property bool canGoBack: backList.length > 0
    readonly property bool canGoForward: forwardList.length > 0
    readonly property bool canGoUp: FileOps.parentUrl(currentUrl) !== "" && !folder.isVirtual
    readonly property int selectionCount: activeModel ? activeModel.selectionCount : 0
    readonly property bool folderWritable: folder.writable
    readonly property int sortColumn: prefs.sortColumn
    readonly property int sortOrder: prefs.sortOrder
    readonly property bool foldersFirst: prefs.foldersFirst
    readonly property bool showHidden: prefs.showHidden
    readonly property bool showSidebar: prefs.showSidebar
    readonly property bool showPathBar: prefs.showPathBar
    readonly property bool showStatusBar: prefs.showStatusBar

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
    // Home opens as a grid of large folders. Respect an existing custom
    // default until the user chooses a size specifically for Home.
    readonly property bool atHome: currentUrl.replace(/\/$/, "") === FileOps.homeUrl.replace(/\/$/, "")
    readonly property int iconSize: atHome
        ? prefs.homeIconSize || (prefs.iconSize === Look.iconSize ? Look.homeIconSize : prefs.iconSize)
        : prefs.iconSize
    function setIconSize(value) {
        if (atHome)
            prefs.homeIconSize = value;
        else
            prefs.iconSize = value;
    }
    readonly property int gridSpacing: prefs.gridSpacing
    readonly property int textSize: prefs.textSize
    readonly property bool labelRight: prefs.labelRight
    readonly property bool showIconPreview: prefs.showIconPreview
    readonly property int labelLine: Math.round(prefs.textSize * Look.iconLabelLine / Look.iconLabelSize)
    readonly property real labelWidth: labelRight ? prefs.textSize * Look.rightLabelEms
                                                  : iconCellWidth - (Look.iconCellWidth - Look.iconLabelWidth)
    readonly property real iconCellWidth: labelRight
        ? Math.round(iconSize + 14 + prefs.textSize * Look.rightLabelEms + prefs.gridSpacing * 0.4)
        : Math.max(iconSize, 40) + prefs.gridSpacing
    readonly property real iconCellHeight: labelRight
        ? Math.round(Math.max(iconSize, 2 * labelLine) + 8 + prefs.gridSpacing * 0.3)
        : Math.round(Look.iconTop + iconSize + Look.iconLabelGap + 2 * labelLine
                     + prefs.gridSpacing * (Look.iconCellHeight - Look.iconTop - Look.iconSize - Look.iconLabelGap - 2 * Look.iconLabelLine) / Look.gridSpacingDefault)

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
        Navigation.openSelection(model, newWindow, FileOps, files, url => go(url));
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
        if (currentView)
            currentView.forceActiveFocus();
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
            closeRequested();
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
    function startRename() {
        const model = activeModel;
        if (!model || model.selectionCount !== 1 || model.isVirtual || model.isTrash)
            return;
        const row = model.currentRow >= 0 && model.isSelected(model.currentRow) ? model.currentRow : firstSelectedRow(model);
        if (row < 0)
            return;
        renameUrl = model.urlAt(row);
        if (currentView)
            currentView.ensureVisible(row);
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
        if (currentView)
            currentView.forceActiveFocus();
    }
    function cancelRename() {
        renameUrl = "";
        if (currentView)
            currentView.forceActiveFocus();
    }
    function openSearch() {
        searching = true;
        searchRequested();
    }
    function closeSearch() {
        searching = false;
        searchText = "";
        if (currentUrl.startsWith("filenamesearch:"))
            goBack();
        if (currentView)
            currentView.forceActiveFocus();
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

    function extendPrefix(text) {
        typed += text;
        typeTimer.restart();
        return typed;
    }
    function handleKey(event, model, columns, view) {
        Navigation.handleKey(browser, event, model, columns, view);
    }

    property bool expectCreated: false
    signal getInfo()
    signal deleteImmediately()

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
    function toggleHidden() { prefs.showHidden = !prefs.showHidden; }
    function reload() { folder.reload(); }
}
