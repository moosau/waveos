import QtQuick
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TaskManager
import WaveOS.Design as D
import WaveOSShell
import "SearchResults.js" as Results
import "HandedOver.js" as HandedOver

// Search, as the design has it. Two faces:
//
// The search field: a capsule of glass a little above the middle of the screen. Once the
// pointer is over it, four round buttons come out of its end (Applications, Files,
// Actions, Clipboard), and the field shrinks to make room; a button, or Ctrl+1 to 4, chooses
// what is searched. With none chosen, typing searches everything at once: the field
// grows into a panel with chips for what was found (Applications, Files, Folders, the
// kinds of file, Clipboard), and one list of it, the top hit first, then the apps, the
// files and what was copied. Return opens the marked one.
//
// Files shows a grid of pictures of files: with nothing typed, those suggested and those
// opened lately; typing, those whose names have the words. Clipboard lists what was
// copied, newest first; Return puts the marked copy back on the clipboard.
//
// The Applications view (Ctrl+1, or the Dock's Apps button): a larger panel with the
// kinds of app along its top, a row of the apps used last, and every app under that, as
// a grid of icons as on the design, or a list ("..." chooses). Typing narrows it to a list.
//
// Escape, or a press anywhere else, puts it away.
Window {
    id: window

    // The Applications view, not the search field.
    readonly property bool apps: search.apps
    readonly property string query: field.text.trim()
    readonly property bool searching: query.length > 0
    // What the field searches, chosen with the round buttons: "" (everything), "files"
    // or "clipboard"; Applications is the Applications view. And the mode whose button
    // the pointer is on, which the field names.
    property string mode: ""
    property string hint: ""
    // What was typed on the bare desktop and handed over since Search came.
    property string handedOver: ""
    readonly property string shownMode: hint.length > 0 ? hint : mode
    readonly property var modes: [
        { key: "apps", name: "Applications", glyph: "M9 3.5 L18 19.5 M15 3.5 L6 19.5 M3.5 15 H20.5" },
        { key: "files", name: "Files" },
        { key: "actions", name: "Actions" },
        { key: "clipboard", name: "Clipboard" }
    ]
    function modeOf(key) {
        for (const m of modes) {
            if (m.key === key) {
                return m;
            }
        }
        return null;
    }
    // The round buttons have come out, once the pointer has been over the field. A mode
    // chosen takes them back into the panel.
    property bool revealed: false
    readonly property bool showButtons: revealed && !apps && !searching && mode.length === 0
    // The kind of app the Applications view is narrowed to; none, and it shows them all.
    property string kind: ""
    // The chip chosen in a search of everything or in Files; none, and all is listed.
    property string category: ""
    // Read when Search comes, for how long ago each copy was made.
    property double now: Date.now()

    // Whether a search of everything lists one kind of result: Settings > Search's
    // "Results from System" and "Results from Apps" switches, as WaveOS has them, all on
    // until turned off there. A mode of its own (Applications, Files, Clipboard, Actions)
    // still lists its kind.
    function lists(kind) {
        return mode.length > 0 || (shellPrefs.revision >= 0 && shellPrefs.read("Search", kind, true));
    }

    // Settings > Search's Delete Search History and Clear Clipboard History: each writes
    // when it was asked for, and what was asked for since Search last looked is done.
    readonly property string historyCleared: shellPrefs.revision >= 0 ? shellPrefs.read("Search", "HistoryCleared", "") : ""
    readonly property string clipboardCleared: shellPrefs.revision >= 0 ? shellPrefs.read("Search", "ClipboardCleared", "") : ""
    property string historySeen: ""
    property string clipboardSeen: ""
    onHistoryClearedChanged: {
        if (historyCleared !== historySeen) {
            historySeen = historyCleared;
            catalog.forgetRecent();
        }
    }
    onClipboardClearedChanged: {
        if (clipboardCleared !== clipboardSeen) {
            clipboardSeen = clipboardCleared;
            clipboard.clear();
        }
    }
    // What a search of everything found, each of its own sort.
    readonly property var appHits: {
        catalog.all;
        return !apps && mode.length === 0 && searching && lists("Apps") ? catalog.matching(query) : [];
    }
    readonly property var fileHits: !apps && (mode.length === 0 || mode === "files") && searching && lists("Files") ? files.results : []
    readonly property var copyHits: {
        clipboard.items;
        if (apps || (mode.length > 0 && mode !== "clipboard") || !lists("Clipboard")) {
            return [];
        }
        if (searching) {
            return clipboard.matching(query);
        }
        return mode === "clipboard" ? clipboard.items : [];
    }
    // A sum or a conversion the words make, worked out (Calculator): it comes first, as on
    // the design. An empty map where the words are neither.
    readonly property var calcHit: !apps && mode.length === 0 && searching && lists("Calculator") ? Calculator.evaluate(query) : ({})
    // What Actions does, the design's fourth mode: what WaveOS itself can be asked to do, each
    // done at once (Restart, Shut Down and Log Out still ask first). Each says what it does
    // as things stand ("Turn On Dark Mode" in the light look).
    readonly property var actionsAll: Results.actions(appearance.dark, systemControls.nightShift, notifications.doNotDisturb)
    // The actions the words could mean: those with a word starting with them.
    readonly property var actionHits: {
        if (apps || (mode.length > 0 && mode !== "actions") || !lists("Actions")) {
            return [];
        }
        if (!searching) {
            return mode === "actions" ? actionsAll : [];
        }
        const words = query.toLowerCase();
        return actionsAll.filter(a => Results.actionMatches(a, words));
    }
    function runAction(key) {
        if (key === "lock") {
            machine.lock();
        } else if (key === "sleep") {
            machine.sleep();
        } else if (key === "restart") {
            machine.restart();
        } else if (key === "shutdown") {
            machine.shutDown();
        } else if (key === "logout") {
            machine.logOut();
        } else if (key === "screenshot") {
            screenshot.open = true;
        } else if (key === "overview") {
            systemControls.overview();
        } else if (key === "dark") {
            appearance.dark = !appearance.dark;
        } else if (key === "nightshift") {
            systemControls.setNightShift(!systemControls.nightShift);
        } else if (key === "dnd") {
            notifications.doNotDisturb = !notifications.doNotDisturb;
        } else if (key === "files") {
            catalog.run("waveos-files", ["--new-window"]);
        }
    }
    // Settings' panes the words name (SettingsPanes).
    readonly property var paneHits: !apps && mode.length === 0 && searching && lists("Settings") ? SettingsPanes.matching(query) : []
    // The windows open whose name, or whose app's name, has the words.
    readonly property var windowHits: {
        if (apps || mode.length > 0 || !searching || !lists("Windows")) {
            return [];
        }
        const words = query.toLowerCase();
        const found = [];
        for (let i = 0; i < openWindows.count; i++) {
            const window = openWindows.objectAt(i);
            if (window && window.isWindow && (window.title.toLowerCase().indexOf(words) >= 0 || window.appName.toLowerCase().startsWith(words))) {
                found.push(window);
            }
        }
        return found;
    }

    // The app of that launcher entry, as Search lists it (its name and icon as WaveOS
    // shows them), or null.
    function appOf(entry) {
        return catalog.all.find(app => app.id === entry) || null;
    }
    // A file's kind, as a chip names it; "" for one with no chip of its own.
    readonly property var groupOrder: ["Folders", "PDF", "Images", "Documents", "Movies", "Music"]
    // The first line of a copy that has words in it, its spaces run together.
    // "Copied 9:59 AM" today, "Copied Nov 18" before.
    function copiedAt(time) {
        const when = new Date(time);
        const today = new Date(now);
        if (when.toDateString() === today.toDateString()) {
            return "Copied " + Qt.formatTime(when, Look.clockHalves ? "h:mm AP" : "HH:mm");
        }
        return "Copied " + Qt.formatDate(when, "MMM d");
    }

    function copyTitle(copy) { return Results.copyTitle(copy); }
    // Everything found: a sum or a conversion worked out first, then the top hit (the
    // likeliest app, or else the likeliest file), the other apps, Settings' panes, the
    // windows open, the files and the copies.
    readonly property var allEntries: {
        if (apps || mode.length > 0 || !searching) {
            return [];
        }
        return Results.combine([
            [calcHit.kind !== undefined ? [calcHit] : [], 1, Results.calcEntry],
            [appHits, Look.searchMostApps, Results.appEntry],
            [paneHits, Look.searchMostPanes, Results.paneEntry],
            [windowHits, Look.searchMostWindows, hit => Results.windowEntry(hit, catalog.all)],
            [actionHits, Look.searchMostActions, hit => Results.actionEntry(hit, mode)],
            [fileHits, Look.searchMostFiles, Results.fileEntry],
            [copyHits, Look.searchMostCopies, hit => Results.copyEntry(hit, now)]
        ]);
    }
    function inCategory(entry, chip) { return Results.inCategory(entry, chip); }
    readonly property var entryChips: Results.chips(allEntries, groupOrder)
    // Files' chips: the kinds of file there are.
    readonly property var fileSuggestionsAll: mode === "files" && !searching ? files.suggestions.slice(0, Look.searchFileColumns) : []
    readonly property var fileRecentsAll: mode === "files" && !searching ? files.recents : []
    readonly property var fileChips: mode !== "files" ? [] : Results.fileChips(
        fileHits.concat(fileSuggestionsAll, fileRecentsAll), appOf, Look.searchMostOpenerChips, groupOrder)
    // Whether a file belongs under a chip of Files': its kind's, or its app's.
    function inFileChip(file, chip) {
        if (Results.groupOf(file) === chip) {
            return true;
        }
        const app = file.opener ? appOf(file.opener) : null;
        return app !== null && app.name === chip;
    }
    readonly property var chips: mode === "files" ? fileChips : entryChips
    // Where what was found starts under the field: under the chips, or, with none (a sum
    // alone), straight under the field, with no empty strip where they would be.
    readonly property int hitsTop: chips.length > 0 ? Look.searchHitsTop : Look.searchListPadding
    // The chip chosen, while it is one of those shown.
    readonly property string chosenChip: chips.indexOf(category) >= 0 ? category : ""
    readonly property var fileSuggestions: fileSuggestionsAll.filter(f => chosenChip.length === 0 || inFileChip(f, chosenChip))
    readonly property var fileRecents: fileRecentsAll.filter(f => chosenChip.length === 0 || inFileChip(f, chosenChip))

    // What is listed, in the order the arrows go through it: in the Applications view
    // every app of the kind (or what the words mean, as entries); in Files the files
    // (Suggestions, then Recents); in Clipboard the copies; else what was found.
    readonly property var found: {
        if (apps) {
            if (searching) {
                return catalog.matching(query).map(Results.appEntry);
            }
            return kind.length > 0 ? catalog.all.filter(app => app.kind === kind) : catalog.all;
        }
        if (mode === "files") {
            if (searching) {
                return fileHits.filter(f => chosenChip.length === 0 || inFileChip(f, chosenChip));
            }
            return fileSuggestions.concat(fileRecents);
        }
        if (mode === "clipboard") {
            return copyHits;
        }
        if (mode === "actions") {
            return actionHits.map(hit => Results.actionEntry(hit, mode));
        }
        return chosenChip.length > 0 ? allEntries.filter(e => inCategory(e, chosenChip)) : allEntries;
    }
    // The Applications view with nothing typed: the apps as icons, or as a list.
    readonly property bool browsing: apps && !searching
    readonly property bool asGrid: browsing && catalog.grid
    // Files' grid, with or without words.
    readonly property bool fileGrid: !apps && mode === "files"
    // The one Return opens.
    property int marked: 0
    // It was marked by hand, with the arrows or the pointer, and so has the accent
    // colour. The likeliest one, marked without being asked, is only shaded.
    property bool picked: false
    // The first is marked without being asked: the top hit of a search.
    readonly property bool autoMark: (searching || mode === "actions") && mode !== "clipboard"
    // A panel, and not the capsule alone.
    readonly property bool expanded: apps || searching || mode.length > 0
    // How high the panel may be under the field on this screen.
    readonly property int room: height - stage.y - Look.searchAppsFoot - Look.searchHeadHeight
    // What is under the field, as high as it is to be.
    readonly property int bodyHeight: {
        if (apps) {
            const space = height - stage.y - Look.searchAppsFoot;
            return Math.max(0, Math.min(Look.searchAppsHeight, space) - Look.searchHeadHeight);
        }
        const tallest = Math.min(Look.searchFilesHeight - Look.searchHeadHeight, room);
        if (mode === "files") {
            return Math.max(0, tallest);
        }
        if (mode === "clipboard" || mode === "actions") {
            if (found.length === 0) {
                return Look.searchEmptyHeight;
            }
            return Math.min(found.length * Look.searchRowHeight + 2 * Look.searchListPadding, tallest);
        }
        if (!searching || allEntries.length === 0) {
            return 0;
        }
        const rows = Math.min(found.length * Look.searchRowHeight + Look.searchListPadding, Look.searchRowsShown * Look.searchRowHeight);
        return Math.min(hitsTop + rows, tallest);
    }
    // The marked one, for the field to complete what is typed with and show at its end:
    // { title, sort, icon, preview }, or null.
    readonly property var likeliest: {
        // Nothing typed (Actions' list as it opens): nothing to complete.
        if (apps || !autoMark || !searching || found.length === 0) {
            return null;
        }
        const one = found[Math.min(marked, found.length - 1)];
        if (mode === "files") {
            return { title: one.name, sort: "file", icon: one.icon, preview: one.preview };
        }
        return one.sort === "copy" ? null : one;
    }
    readonly property bool completes: likeliest !== null && likeliest.title.toLowerCase().startsWith(field.text.toLowerCase())
    // It is up and in place: from now its size changes are shown as movement.
    property bool settled: false
    // It is being put away: what lies on the glass has gone at once, and only the glass
    // is fading.
    property bool leaving: false
    // Where the pointer was last seen. A list that changes under a still pointer must
    // not mark the row that comes to lie there.
    property point pointerSeen: Qt.point(-1, -1)
    // The "..." menu is open.
    property bool menuOpen: false
    readonly property bool hasMenu: apps || mode.length > 0

    visible: false
    color: "transparent"
    title: "Search"

    // Over everything and across the whole screen, so that a press beside it reaches it;
    // and the only thing typing goes to while it is up. The scope is one the window
    // manager takes for a utility, not an ordinary window: it then leaves the window's
    // coming and going alone, which is shown here.
    LayerShell.Window.scope: "utility"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    onFoundChanged: {
        marked = 0;
        picked = false;
    }
    onMarkedChanged: views.revealIndex(marked)
    onShowButtonsChanged: place(settled)
    // The menu follows menuOpen; put away other than by choosing in it, it goes at once.
    onMenuOpenChanged: {
        if (menuOpen && hasMenu) {
            moreMenu.open();
        } else if (!menuOpen && moreMenu.visible && !moreMenu.chose) {
            moreMenu.swift = true;
            moreMenu.close();
        }
    }
    // Each face, and each mode, starts with nothing typed.
    onAppsChanged: {
        menuOpen = false;
        field.clear();
        kind = "";
        mode = "";
        category = "";
        place(settled);
    }
    onModeChanged: {
        menuOpen = false;
        category = "";
        marked = 0;
        picked = false;
        place(settled);
    }
    onSearchingChanged: if (!searching) category = ""
    Component.onCompleted: {
        // What was cleared before Search started is not cleared again.
        historySeen = historyCleared;
        clipboardSeen = clipboardCleared;
        if (search.open)
            arrive();
    }

    Connections {
        target: search
        function onOpenChanged() {
            if (search.open) {
                window.arrive();
            } else {
                window.leave();
            }
        }
        function onTyped(text) {
            const merged = HandedOver.merged(field.text, window.handedOver, text);
            if (merged === null)
                return;
            window.handedOver = text;
            field.text = merged;
            field.cursorPosition = field.length;
        }
    }

    // Files looks for what is typed, while it is Files or everything that is searched.
    Binding {
        target: files
        property: "query"
        value: window.visible && !window.apps && (window.mode.length === 0 || window.mode === "files") ? window.query : ""
    }
    // Settings > Search's "Search inside files": names alone, or their contents too,
    // as the switch is set. The file index follows at once.
    Binding {
        target: files
        property: "searchContents"
        value: shellPrefs.revision >= 0 && shellPrefs.read("Search", "SearchContents", true) === true
    }

    function arrive() {
        going.stop();
        leaving = false;
        settled = false;
        field.clear();
        handedOver = "";
        kind = "";
        mode = "";
        hint = "";
        category = "";
        revealed = false;
        menuOpen = false;
        marked = 0;
        picked = false;
        now = Date.now();
        pointerSeen = Qt.point(-1, -1);
        files.refresh();
        place(false);
        panel.resize(false);
        visible = true;
        requestActivate();
        field.forceActiveFocus();
        settled = true;
        coming.restart();
    }
    function leave() {
        if (!visible) {
            return;
        }
        coming.stop();
        leaving = true;
        going.restart();
    }
    // Opens what is listed at that place: starts an app, opens a file (or shows it in
    // Files), or puts a copy back on the clipboard; and Search goes.
    function act(index, reveal) {
        const item = found[index];
        if (item === undefined) {
            return;
        }
        if (browsing) {
            catalog.start(item);
        } else if (mode === "files") {
            if (reveal) {
                files.reveal(item.path);
            } else {
                files.open(item.path);
            }
        } else if (mode === "clipboard") {
            clipboard.copy(item.time);
        } else if (item.sort === "app") {
            catalog.start(item.data);
        } else if (item.sort === "file") {
            if (reveal) {
                files.reveal(item.data.path);
            } else {
                files.open(item.data.path);
            }
        } else if (item.sort === "copy") {
            clipboard.copy(item.data.time);
        } else if (item.sort === "action") {
            runAction(item.data.key);
        } else if (item.sort === "calc") {
            // The answer alone, ready to paste.
            clipboard.copyText(item.data.result);
        } else if (item.sort === "pane") {
            SettingsPanes.open(item.data.title);
        } else if (item.sort === "window") {
            tasks.requestActivate(tasks.makeModelIndex(item.data.row));
        }
        search.open = false;
    }
    // The buttons come out the first time the pointer is over the field.
    function reveal() {
        if (settled && !apps) {
            revealed = true;
        }
    }
    // A mode chosen, or let go of if it was the one chosen. Applications is the
    // Applications view.
    function choose(key) {
        revealed = true;
        hint = "";
        if (key === "apps") {
            search.apps = true;
        } else {
            if (apps) {
                search.apps = false;
            }
            mode = mode === key ? "" : key;
        }
        field.forceActiveFocus();
    }
    // The field's width for what is shown, and the buttons in or out: moved to, or
    // simply put there when nothing is to be seen moving.
    function place(animated) {
        const target = apps ? Look.searchAppsWidth : showButtons ? Look.searchShortWidth : Look.searchWidth;
        squeeze.stop();
        widen.stop();
        if (!animated) {
            panel.width = target;
        } else if (target < panel.width && showButtons) {
            squeeze.to = target;
            squeeze.restart();
        } else if (target !== panel.width) {
            widen.to = target;
            widen.growing = target > panel.width;
            widen.restart();
        }
        buttons.place(showButtons, animated);
    }
    // The arrows: the mark moves by so many, and stays within what is listed.
    function move(by) {
        if (found.length === 0) {
            return;
        }
        // Where nothing is marked until an arrow is pressed, the first one marks the
        // first thing.
        if (!autoMark && !picked) {
            marked = 0;
            picked = true;
            return;
        }
        marked = Math.max(0, Math.min(found.length - 1, marked + by));
        picked = true;
    }
    // Up and down in Files' grid: a row at a time, and between Suggestions and Recents
    // to the same column.
    function moveRows(rows) {
        const columns = Look.searchFileColumns;
        const split = searching ? 0 : fileSuggestions.length;
        if (!picked && !autoMark) {
            move(0);
            return;
        }
        let to;
        if (marked < split) {
            to = rows > 0 ? split + marked : marked;
        } else {
            const within = marked - split;
            if (rows < 0 && within < columns && split > 0) {
                to = Math.min(within, split - 1);
            } else {
                to = marked + rows * columns;
            }
        }
        if (to >= 0 && to < found.length) {
            marked = to;
        }
        picked = true;
    }
    // The pointer is over a row or an icon. It marks it only once it has moved.
    function pointed(index, where) {
        if (where.x === pointerSeen.x && where.y === pointerSeen.y) {
            return;
        }
        const first = pointerSeen.x < 0;
        pointerSeen = Qt.point(where.x, where.y);
        if (first) {
            return;
        }
        marked = index;
        picked = true;
    }
    // Whether a place in the window is on the field, its panel or its buttons. Judged by
    // where they are going, not where they are: a press on a button chooses a mode (or
    // opens the Applications view) and so moves them before this is asked.
    function onGlass(where) {
        const at = stage.mapFromItem(null, where.x, where.y);
        const left = apps ? 0 : stage.fieldLeft;
        const right = left + (apps ? Look.searchAppsWidth : Look.searchWidth);
        return at.x >= left && at.x <= right && at.y >= 0 && at.y <= Math.max(panel.height, panel.goal);
    }

    // The windows open on this desktop, for a search of everything to find.
    TaskManager.VirtualDesktopInfo {
        id: desktops
    }
    TaskManager.TasksModel {
        id: tasks
        virtualDesktop: desktops.currentDesktop
        filterByVirtualDesktop: true
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    Instantiator {
        id: openWindows
        model: window.visible ? tasks : null
        delegate: QtObject {
            required property var model
            required property int index
            readonly property int row: index
            readonly property bool isWindow: model.IsWindow === true
            readonly property string title: model.display ?? ""
            readonly property string appName: model.AppName ?? ""
            readonly property string appId: (model.AppId ?? "").replace(/\.desktop$/, "")
        }
    }

    Apps {
        id: catalog
    }

    function launchApp(app) {
        catalog.start(app);
        search.open = false;
    }

    // A size change of the panel: growing with the spatial token, shrinking with the
    // control token, always decelerating and never going past its mark.
    component Resize: NumberAnimation {
        property bool growing: true
        duration: growing ? D.Motion.spatial : D.Motion.control
        easing.type: D.Motion.outCubic
    }

    // The field narrowing for the buttons: clean and decelerating, with no spring.
    NumberAnimation {
        id: squeeze
        target: panel
        property: "width"
        duration: D.Motion.spatial
        easing.type: D.Motion.outCubic
    }
    // Any other change of its width.
    Resize {
        id: widen
        target: panel
        property: "width"
    }
    Resize {
        id: heighten
        target: panel
        property: "height"
    }

    // It settles from a touch small to its size while it fades in: no overshoot, no
    // spring; instant under Reduce Motion.
    ParallelAnimation {
        id: coming
        NumberAnimation {
            target: stage; property: "scale"
            from: Look.sheetAppearScale; to: 1
            duration: D.Motion.spatial
            easing.type: D.Motion.outCubic
        }
        NumberAnimation {
            target: stage; property: "opacity"
            from: 0; to: 1
            duration: D.Motion.control
            easing.type: D.Motion.outCubic
        }
    }
    // It fades out shrinking a touch; the window is taken away when nothing of it shows.
    SequentialAnimation {
        id: going
        ParallelAnimation {
            NumberAnimation {
                target: stage; property: "opacity"
                to: 0
                duration: D.Motion.instant
                easing.type: D.Motion.outCubic
            }
            NumberAnimation {
                target: stage; property: "scale"
                to: Look.searchLeaveScale
                duration: D.Motion.instant
                easing.type: D.Motion.outCubic
            }
        }
        ScriptAction {
            script: {
                window.visible = false;
                window.leaving = false;
                window.settled = false;
                field.clear();
            }
        }
    }

    // A press beside it puts it away; a press beside the open menu closes the menu.
    TapHandler {
        onTapped: (where, which) => {
            const onMore = more.mapFromItem(null, where.scenePosition.x, where.scenePosition.y);
            if (window.hasMenu && onMore.x >= 0 && onMore.y >= 0 && onMore.x <= more.width && onMore.y <= more.height) {
                return;
            }
            if (window.menuOpen) {
                const at = panel.mapFromItem(null, where.scenePosition.x, where.scenePosition.y);
                if (at.x < moreMenu.x || at.y < moreMenu.y || at.x > moreMenu.x + moreMenu.width || at.y > moreMenu.y + moreMenu.height) {
                    window.menuOpen = false;
                }
                return;
            }
            if (!window.onGlass(where.scenePosition)) {
                search.open = false;
            }
        }
    }

    // The field, its panel and its buttons, as one thing that comes and goes. As wide
    // as the Applications view; the search field is in its middle.
    Item {
        id: stage
        x: Math.round((window.width - width) / 2)
        y: Math.round(window.height * Look.searchTop)
        width: Look.searchAppsWidth
        height: panel.height
        transformOrigin: Item.Center
        opacity: 0

        // Where the search field starts.
        readonly property real fieldLeft: (width - Look.searchWidth) / 2

        // Round the field and its buttons, and a little beyond: the pointer moving in
        // here brings the buttons out. Hover is passed to every handler under the
        // pointer, so this does not take it from the field or the buttons.
        Item {
            id: revealZone
            x: stage.fieldLeft - Look.searchRevealReach
            y: -Look.searchRevealReach
            width: Look.searchWidth + 2 * Look.searchRevealReach
            height: Look.searchFieldHeight + 2 * Look.searchRevealReach
            visible: !window.apps
            HoverHandler {
                onHoveredChanged: if (hovered) window.reveal()
                onPointChanged: if (hovered) window.reveal()
            }
        }

        // The round mode buttons beside the field. Under it, so that they come out from
        // beneath its end.
        SearchModes {
            id: buttons
            controller: window
            fieldLeft: stage.fieldLeft
        }

        Item {
            id: panel

            // The height it is to be: moved to on the measured curves once it is up.
            readonly property real goal: (window.expanded ? Look.searchHeadHeight : Look.searchFieldHeight) + window.bodyHeight
            function resize(animated) {
                heighten.stop();
                if (!animated) {
                    height = goal;
                } else if (goal !== height) {
                    heighten.to = goal;
                    heighten.growing = goal > height;
                    heighten.restart();
                }
            }
            onGoalChanged: resize(window.settled)

            x: window.apps ? 0 : stage.fieldLeft
            width: Look.searchWidth
            height: Look.searchFieldHeight

            Behavior on x {
                enabled: window.settled
                Resize {
                    growing: window.apps
                }
            }

            HoverHandler {
                onHoveredChanged: if (hovered) window.reveal()
                onPointChanged: if (hovered) window.reveal()
            }

            SearchGlass {
                anchors.fill: parent
                radius: Math.min(Look.searchRadius, panel.height / 2)
            }

            // Everything on the glass, cut off where the panel ends while it grows, and
            // gone at once when Search is put away.
            Item {
                anchors.fill: parent
                clip: true
                visible: !window.leaving

                Item {
                    id: bar
                    width: parent.width
                    height: Look.searchHeadHeight

                    // The sign of what is searched: the icon set's magnifying glass for
                    // everything, a folder for Files, the clipboard for Clipboard, and
                    // the Store's "A" for the Applications view.
                    D.SymbolIcon {
                        visible: !window.apps
                        x: Look.searchInset
                        anchors.verticalCenter: parent.verticalCenter
                        size: Look.searchIconSize
                        source: window.mode === "files" ? "qrc:/symbols/files.svg"
                            : window.mode === "clipboard" ? "qrc:/symbols/clipboard.svg"
                            : window.mode === "actions" ? "qrc:/symbols/actions.svg"
                            : "qrc:/symbols/magnifier.svg"
                        color: Look.searchDim
                    }
                    SearchGlyph {
                        visible: window.apps
                        x: Look.searchInset + (Look.searchIconSize - width) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        size: Look.searchHeadGlyph
                        line: 1.5
                        path: window.modes[0].glyph
                    }

                    // What the field completes the words with lies on a soft capsule.
                    D.SquircleRect {
                        visible: rest.visible
                        x: (window.completes ? rest.x : rest.x + 2) - 2
                        anchors.verticalCenter: field.verticalCenter
                        width: Math.min(rest.width + after.implicitWidth + Look.searchCompletionPadding + 2, field.x + field.width - x)
                        height: Look.searchCompletionHeight
                        radius: Look.searchCompletionRadius
                        color: Look.searchCompletionFill
                    }

                    TextInput {
                        id: field
                        x: Look.searchTextLeft
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - (more.visible ? 2 * Look.searchMoreInset : Look.searchInset)
                            - (topIcon.visible ? topIcon.width + (more.visible ? Look.searchTopIconGap : Look.searchInset) : 0)
                            - (keys.visible ? keys.width + Look.searchInset : 0)
                        color: D.Tokens.colors.labelsVibrantPrimaryAlpha
                        selectionColor: D.Tokens.colors.accent
                        selectedTextColor: D.Tokens.colors.labelsWhite
                        font.pixelSize: Look.searchTextSize
                        font.weight: Look.searchTextWeight
                        font.letterSpacing: Look.searchTextSpacing
                        clip: true
                        focus: true

                        // The caret is as tall as the line, and blinks.
                        cursorDelegate: Rectangle {
                            width: Look.searchCaretWidth
                            radius: width / 2
                            color: Look.dark ? D.Tokens.colors.labelsWhite : D.Tokens.colors.accent
                            visible: field.activeFocus

                            SequentialAnimation on opacity {
                                running: field.activeFocus && !D.Motion.reduced
                                loops: Animation.Infinite
                                PauseAnimation { duration: D.Motion.caretOn }
                                NumberAnimation { to: 0; duration: D.Motion.instant; easing.type: D.Motion.outCubic }
                                PauseAnimation { duration: D.Motion.caretOff }
                                NumberAnimation { to: 1; duration: D.Motion.instant; easing.type: D.Motion.outCubic }
                            }
                        }

                        onTextChanged: window.menuOpen = false

                        // A text field takes hover events for itself (for its I-beam), and
                        // an item that takes one keeps it from the items behind it and from
                        // its own parents: the panel's and the zone's handlers get nothing
                        // while the pointer is on the words. So the field brings the
                        // buttons out itself, on the first event over it.
                        HoverHandler {
                            onHoveredChanged: if (hovered) window.reveal()
                            onPointChanged: if (hovered) window.reveal()
                        }
                        Keys.onEscapePressed: search.open = false
                        Keys.onDownPressed: {
                            if (window.fileGrid) {
                                window.moveRows(1);
                            } else {
                                window.move(window.asGrid ? Look.searchColumns : 1);
                            }
                        }
                        Keys.onUpPressed: {
                            if (window.fileGrid) {
                                window.moveRows(-1);
                            } else {
                                window.move(window.asGrid ? -Look.searchColumns : -1);
                            }
                        }
                        // Tab marks the next thing found, Shift-Tab the one before, one at
                        // a time in a grid as in a list. WaveOS's Tab scopes the search to
                        // an app that can search itself, which WaveOS's apps cannot; where
                        // there is no such app, its Tab moves on through what is shown, and
                        // so does this one. The row's hint stays Open, promising nothing more.
                        Keys.onTabPressed: window.move(1)
                        Keys.onBacktabPressed: window.move(-1)
                        Keys.onPressed: event => {
                            const command = (event.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) !== 0;
                            const grid = window.asGrid || window.fileGrid;
                            const along = grid && (field.text.length === 0 || window.picked || window.fileGrid);
                            const number = event.key - Qt.Key_1;
                            if (command && number >= 0 && number < window.modes.length) {
                                // Control-1 to 3 (shown as ⌃1 to ⌃3 at the field's end): the
                                // modes, as the round buttons are.
                                window.choose(window.modes[number].key);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Backspace && field.text.length === 0 && (window.apps || window.mode.length > 0)) {
                                // Back to the search field.
                                if (window.apps) {
                                    search.apps = false;
                                } else {
                                    window.mode = "";
                                }
                                event.accepted = true;
                            } else if (along && event.key === Qt.Key_Right) {
                                window.move(1);
                                event.accepted = true;
                            } else if (along && event.key === Qt.Key_Left) {
                                window.move(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                // Return opens the marked one; Ctrl+Return shows a file
                                // in Files.
                                if (window.found.length > 0 && (window.searching || window.picked)) {
                                    window.act(window.marked, command);
                                }
                                event.accepted = true;
                            }
                        }
                    }

                    // What the field is for, until something is typed: the mode chosen,
                    // or pointed at.
                    Text {
                        visible: field.text.length === 0
                        x: field.x
                        anchors.baseline: field.baseline
                        width: field.width
                        elide: Text.ElideRight
                        text: window.apps ? "Applications"
                            : window.shownMode.length > 0 ? window.modeOf(window.shownMode).name
                            : "Search"
                        color: Look.searchDim
                        font: field.font

                        // Over the field: the same as the field's own, in case words take
                        // hover events as the field does.
                        HoverHandler {
                            onHoveredChanged: if (hovered) window.reveal()
                            onPointChanged: if (hovered) window.reveal()
                        }
                    }

                    // The keys of the mode pointed at, at the field's end.
                    Row {
                        id: keys
                        visible: field.text.length === 0 && !window.apps && window.hint.length > 0 && window.mode.length === 0
                        anchors {
                            right: parent.right
                            rightMargin: Look.searchInset
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: Look.searchKeyGap

                        Repeater {
                            model: keys.visible ? ["⌃", String(window.modes.findIndex(m => m.key === window.hint) + 1)] : []
                            D.SquircleRect {
                                required property string modelData
                                width: Look.searchKeySize
                                height: width
                                radius: Look.searchKeyRadius
                                color: Look.searchKeyFill
                                Text {
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    color: Look.searchKeyText
                                    font.pixelSize: Look.searchKeyTextSize
                                    font.weight: D.Tokens.controlLabel.weight
                                }
                            }
                        }
                    }

                    // The rest of the marked one's name, after what is typed, and what
                    // Return would do; or its whole name, where what is typed is not how
                    // the name starts.
                    Text {
                        id: rest
                        visible: window.likeliest !== null && field.cursorPosition === field.text.length
                            && field.selectedText.length === 0 && field.contentWidth < field.width - Look.searchInset
                        x: field.x + field.contentWidth
                        anchors.baseline: field.baseline
                        width: Math.min(implicitWidth, Math.max(0, field.x + field.width - x))
                        elide: Text.ElideRight
                        text: window.completes ? window.likeliest.title.slice(field.text.length) : ""
                        textFormat: Text.PlainText
                        color: D.Tokens.colors.labelsVibrantPrimaryAlpha
                        font: field.font
                    }
                    Text {
                        id: after
                        visible: rest.visible
                        anchors {
                            left: rest.right
                            right: field.right
                            baseline: field.baseline
                        }
                        elide: Text.ElideRight
                        text: window.likeliest === null ? "" : window.completes ? " — " + (window.likeliest.sort === "action" ? "Run" : window.likeliest.sort === "window" ? "Show" : "Open") : " — " + window.likeliest.title
                        textFormat: Text.PlainText
                        color: Look.searchDim
                        font.pixelSize: Look.searchHintSize
                    }

                    // The marked one's picture, at the end of the field.
                    SearchPicture {
                        host: window
                        id: topIcon
                        visible: window.likeliest !== null
                        anchors {
                            right: more.visible ? more.left : parent.right
                            rightMargin: more.visible ? Look.searchTopIconGap : Look.searchInset
                            verticalCenter: parent.verticalCenter
                        }
                        width: Look.searchTopIconSize
                        height: width
                        sort: window.likeliest !== null ? window.likeliest.sort : ""
                        icon: window.likeliest !== null ? window.likeliest.icon : ""
                    tint: window.likeliest !== null && window.likeliest.sort === "pane" ? (window.likeliest.data.color || "") : ""
                    symbol: window.likeliest !== null && window.likeliest.symbol ? window.likeliest.symbol : ""
                        preview: window.likeliest !== null ? window.likeliest.preview : ""
                    }

                    // The "...": how the apps are shown, what to do with a file, or
                    // clearing what was copied.
                    Item {
                        id: more
                        visible: window.hasMenu
                        x: parent.width - Look.searchMoreInset - width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: Look.searchMoreSize
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: morePointer.hovered || window.menuOpen ? Look.searchQuiet : "transparent"
                            border.width: 1.5
                            border.color: Look.searchDim
                        }
                        Repeater {
                            model: 3
                            Rectangle {
                                required property int index
                                width: 2.6
                                height: width
                                radius: width / 2
                                x: more.width / 2 - width / 2 + (index - 1) * 4.6
                                y: more.height / 2 - height / 2
                                color: Look.searchDim
                            }
                        }
                        HoverHandler {
                            id: morePointer
                        }
                        TapHandler {
                            onTapped: window.menuOpen = !window.menuOpen
                        }
                    }
                }

                SearchViews {
                    id: views
                    anchors.fill: parent
                    host: window
                    catalogue: catalog
                    onRestoreFocus: field.forceActiveFocus()
                }
            }

            // The "..." menu, under its button: a shell menu (the design's Menu), in this
            // window. A press beside it is the window's to see (it closes the menu, not
            // Search), so the menu does not close on one itself.
            DropMenu {
                id: moreMenu
                readonly property var file: window.fileGrid && window.found.length > 0 && (window.picked || window.autoMark) ? window.found[window.marked] : null
                popupType: T.Popup.Item
                roomLeft: 0
                roomRight: 0
                roomTop: 0
                roomBottom: 0
                x: panel.width - width - Look.searchMoreMenuOverlap
                y: Look.searchHeadHeight - Look.searchMoreMenuOverlap
                hasCheckColumn: window.apps
                closePolicy: T.Popup.CloseOnEscape
                onAboutToHide: window.menuOpen = false
                onClosed: field.forceActiveFocus()

                DropMenuHeader {
                    present: window.apps
                    ticks: true
                    text: "View content as"
                }
                DropMenuItem {
                    present: window.apps
                    text: "Grid"
                    checked: catalog.grid
                    onTriggered: catalog.grid = true
                }
                DropMenuItem {
                    present: window.apps
                    text: "List"
                    checked: !catalog.grid
                    onTriggered: catalog.grid = false
                }
                DropMenuItem {
                    present: window.mode === "files"
                    enabled: moreMenu.file !== null
                    text: "Open"
                    onTriggered: window.act(window.marked, false)
                }
                DropMenuItem {
                    present: window.mode === "files"
                    enabled: moreMenu.file !== null
                    text: "Show in Files"
                    onTriggered: window.act(window.marked, true)
                }
                DropMenuItem {
                    present: window.mode === "clipboard"
                    enabled: clipboard.items.length > 0
                    text: "Clear Clipboard History"
                    onTriggered: clipboard.clear()
                }
            }
        }
    }
}
