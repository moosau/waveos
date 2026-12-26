import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TaskManager
import WaveOS.Design as D
import WaveOSShell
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
    readonly property var actionsAll: [
        { key: "lock", title: "Lock Screen", symbol: "lock", words: "lock away" },
        { key: "sleep", title: "Sleep", symbol: "sleep", words: "suspend" },
        { key: "restart", title: "Restart\u2026", symbol: "restart", words: "reboot" },
        { key: "shutdown", title: "Shut Down\u2026", symbol: "power", words: "power off turn off" },
        { key: "logout", title: "Log Out\u2026", symbol: "logout", words: "sign out" },
        { key: "screenshot", title: "Take Screenshot", symbol: "screenshot", words: "capture screen record" },
        { key: "overview", title: "Overview", symbol: "overview", words: "windows overview spaces" },
        { key: "dark", title: appearance.dark ? "Turn Off Dark Mode" : "Turn On Dark Mode", symbol: "appearance", words: "dark mode light mode appearance" },
        { key: "nightshift", title: systemControls.nightShift ? "Turn Off Night Shift" : "Turn On Night Shift", symbol: "nightshift", words: "night shift warm" },
        { key: "dnd", title: notifications.doNotDisturb ? "Turn Off Do Not Disturb" : "Turn On Do Not Disturb", symbol: "focus", words: "do not disturb focus dnd" },
        { key: "files", title: "New Files Window", app: "system-file-manager", words: "files files folder" },
        { key: "textedit", title: "New TextEdit Document", app: "org.waveos.TextEdit", words: "textedit text document note" },
        { key: "newnote", title: "New Note", app: "org.waveos.Notes", words: "notes note write" },
        { key: "newreminder", title: "New Reminder", app: "org.waveos.Reminders", words: "reminders reminder to do task" },
        { key: "newevent", title: "New Event", app: "org.waveos.Calendar", words: "calendar event meeting" },
        { key: "newcontact", title: "New Contact", app: "org.waveos.Contacts", words: "contacts contact person card" }
    ]
    // The actions the words could mean: those with a word starting with them.
    function actionMatches(action, words) {
        return (action.title + " " + action.words).toLowerCase().split(/[\s\u2026]+/).some(w => w.startsWith(words))
            || action.title.toLowerCase().startsWith(words);
    }
    readonly property var actionHits: {
        if (apps || (mode.length > 0 && mode !== "actions") || !lists("Actions")) {
            return [];
        }
        if (!searching) {
            return mode === "actions" ? actionsAll : [];
        }
        const words = query.toLowerCase();
        return actionsAll.filter(a => actionMatches(a, words));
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
        } else if (key === "textedit") {
            catalog.run("waveos-textedit");
        } else if (key === "newnote") {
            catalog.run("waveos-notes", ["--new"]);
        } else if (key === "newreminder") {
            catalog.run("waveos-reminders", ["--new"]);
        } else if (key === "newevent") {
            catalog.run("waveos-calendar", ["--new"]);
        } else if (key === "newcontact") {
            catalog.run("waveos-contacts", ["--new"]);
        }
    }
    // Settings' panes the words name (SettingsPanes).
    readonly property var paneHits: !apps && mode.length === 0 && searching && lists("Settings") ? SettingsPanes.matching(query) : []
    // The people in Contacts whose name, company, e-mail address or number has the words.
    readonly property var contactHits: !apps && mode.length === 0 && searching && lists("Contacts") ? ContactsIndex.matching(query) : []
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
    function groupOf(file) {
        if (file.isDir) {
            return "Folders";
        }
        const mime = file.mime || "";
        if (mime === "application/pdf") {
            return "PDF";
        }
        if (mime.startsWith("image/")) {
            return "Images";
        }
        if (mime.startsWith("video/")) {
            return "Movies";
        }
        if (mime.startsWith("audio/")) {
            return "Music";
        }
        if (mime.startsWith("text/") || /document|msword|rtf|presentation|spreadsheet/.test(mime)) {
            return "Documents";
        }
        return "";
    }
    readonly property var groupOrder: ["Folders", "PDF", "Images", "Documents", "Movies", "Music"]
    // The first line of a copy that has words in it, its spaces run together.
    function firstLine(text) {
        for (const line of text.split("\n")) {
            const words = line.replace(/\s+/g, " ").trim();
            if (words.length > 0) {
                return words;
            }
        }
        return "";
    }
    function ago(time) {
        const minutes = Math.floor((now - time) / 60000);
        if (minutes < 1) {
            return "Just now";
        }
        if (minutes < 60) {
            return minutes + " min ago";
        }
        const hours = Math.floor(minutes / 60);
        if (hours < 24) {
            return hours + (hours === 1 ? " hr ago" : " hrs ago");
        }
        const days = Math.floor(hours / 24);
        return days === 1 ? "Yesterday" : days + " days ago";
    }
    // "Copied 9:59 AM" today, "Copied Nov 18" before.
    function copiedAt(time) {
        const when = new Date(time);
        const today = new Date(now);
        if (when.toDateString() === today.toDateString()) {
            return "Copied " + Qt.formatTime(when, Look.clockHalves ? "h:mm AP" : "HH:mm");
        }
        return "Copied " + Qt.formatDate(when, "MMM d");
    }

    // A thing a search of everything lists: { sort ("app", "file" or "copy"), title,
    // icon, preview, detail (said quietly at the row's end), data (what it stands for),
    // group (its chip) }.
    function appEntry(app) {
        return { sort: "app", title: app.name, icon: app.icon, preview: "", detail: "", data: app, group: "Applications" };
    }
    function fileEntry(file) {
        return { sort: "file", title: file.name, icon: file.icon, preview: file.preview, detail: file.folder, snippet: file.snippet || "", data: file, group: groupOf(file) };
    }
    function copyEntry(copy) {
        return { sort: "copy", title: copyTitle(copy), icon: "", preview: copy.picture || "", detail: ago(copy.time), data: copy, group: "Clipboard" };
    }
    // What a copy is called: its first line of words, or for a picture "Image (800 × 600)".
    function copyTitle(copy) {
        return copy.picture ? "Image (" + copy.width + " \u00D7 " + copy.height + ")" : firstLine(copy.text);
    }
    function actionEntry(action) {
        return { sort: "action", title: action.title, icon: action.app || "", symbol: action.symbol || "", preview: "", detail: mode === "actions" ? "" : "Action", data: action, group: "Actions" };
    }
    function calcEntry(hit) {
        return { sort: "calc", title: hit.text, icon: "accessories-calculator", preview: "", detail: hit.kind === "conversion" ? "Conversion" : "Calculator", data: hit, group: "" };
    }
    function paneEntry(pane) {
        return { sort: "pane", title: pane.title, icon: pane.icon, preview: "", detail: pane.under ? "Settings \u203A " + pane.under : "Settings", data: pane, group: "Settings" };
    }
    function contactEntry(person) {
        return { sort: "contact", title: person.name, icon: "org.waveos.Contacts", preview: "", detail: person.detail || "Contact", data: person, group: "Contacts" };
    }
    function windowEntry(window) {
        const app = catalog.all.find(a => a.id === window.appId + ".desktop" || a.id === window.appId);
        // Said at its end: its app, or "Window" where the window is named after its app, so
        // that it is told from the app above it.
        const detail = window.title === window.appName ? "Window" : window.appName;
        return { sort: "window", title: window.title, icon: app ? app.icon : "", preview: "", detail: detail, data: window, group: "Windows" };
    }
    // Everything found: a sum or a conversion worked out first, then the top hit (the
    // likeliest app, or else the likeliest file), the other apps, Settings' panes, the
    // windows open, the files and the copies.
    readonly property var allEntries: {
        if (apps || mode.length > 0 || !searching) {
            return [];
        }
        const list = [];
        if (calcHit.kind !== undefined) {
            list.push(calcEntry(calcHit));
        }
        for (const app of appHits.slice(0, Look.searchMostApps)) {
            list.push(appEntry(app));
        }
        for (const pane of paneHits.slice(0, Look.searchMostPanes)) {
            list.push(paneEntry(pane));
        }
        for (const person of contactHits.slice(0, Look.searchMostPanes)) {
            list.push(contactEntry(person));
        }
        for (const window of windowHits.slice(0, Look.searchMostWindows)) {
            list.push(windowEntry(window));
        }
        for (const action of actionHits.slice(0, Look.searchMostActions)) {
            list.push(actionEntry(action));
        }
        const filesFound = fileHits.slice(0, Look.searchMostFiles).map(fileEntry);
        if (list.length === 0 && filesFound.length > 0) {
            list.push(filesFound.shift());
        }
        for (const file of filesFound) {
            list.push(file);
        }
        for (const copy of copyHits.slice(0, Look.searchMostCopies)) {
            list.push(copyEntry(copy));
        }
        return list;
    }
    function inCategory(entry, chip) {
        if (chip === "Applications") {
            return entry.sort === "app";
        }
        if (chip === "Files") {
            return entry.sort === "file";
        }
        if (chip === "Clipboard") {
            return entry.sort === "copy";
        }
        if (chip === "Settings") {
            return entry.sort === "pane";
        }
        if (chip === "Contacts") {
            return entry.sort === "contact";
        }
        if (chip === "Windows") {
            return entry.sort === "window";
        }
        if (chip === "Actions") {
            return entry.sort === "action";
        }
        return entry.sort === "file" && entry.group === chip;
    }
    // The chips of a search of everything: the categories it found something in.
    readonly property var entryChips: {
        const sorts = new Set(allEntries.map(e => e.sort));
        const groups = new Set(allEntries.filter(e => e.sort === "file").map(e => e.group));
        const chips = [];
        if (sorts.has("app")) {
            chips.push("Applications");
        }
        if (sorts.has("pane")) {
            chips.push("Settings");
        }
        if (sorts.has("contact")) {
            chips.push("Contacts");
        }
        if (sorts.has("window")) {
            chips.push("Windows");
        }
        if (sorts.has("action")) {
            chips.push("Actions");
        }
        if (sorts.has("file")) {
            chips.push("Files");
        }
        for (const group of groupOrder) {
            if (groups.has(group)) {
                chips.push(group);
            }
        }
        if (sorts.has("copy")) {
            chips.push("Clipboard");
        }
        return chips;
    }
    // Files' chips: the kinds of file there are.
    readonly property var fileSuggestionsAll: mode === "files" && !searching ? files.suggestions.slice(0, Look.searchFileColumns) : []
    readonly property var fileRecentsAll: mode === "files" && !searching ? files.recents : []
    readonly property var fileChips: {
        if (mode !== "files") {
            return [];
        }
        // The apps the files open in, those most of them open in first (at most four), and
        // then their kinds, as the design's Files mixes them.
        const shown = fileHits.concat(fileSuggestionsAll, fileRecentsAll);
        const counts = {};
        for (const file of shown) {
            const app = file.opener ? appOf(file.opener) : null;
            if (app) {
                counts[app.name] = (counts[app.name] || 0) + 1;
            }
        }
        const apps = Object.keys(counts).sort((a, b) => counts[b] - counts[a] || a.localeCompare(b)).slice(0, Look.searchMostOpenerChips);
        const present = new Set(shown.map(groupOf));
        return apps.concat(groupOrder.filter(g => present.has(g) && apps.indexOf(g) < 0));
    }
    // Whether a file belongs under a chip of Files': its kind's, or its app's.
    function inFileChip(file, chip) {
        if (groupOf(file) === chip) {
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
                return catalog.matching(query).map(appEntry);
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
            return actionHits.map(actionEntry);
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
    onMarkedChanged: {
        for (const view of [results, browseList, browseGrid, copyList]) {
            if (view.visible && marked < view.count) {
                view.positionViewAtIndex(marked, view === browseGrid ? GridView.Contain : ListView.Contain);
            }
        }
        if (fileGrid) {
            fileView.reach(marked);
        }
    }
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
        } else if (item.sort === "contact") {
            ContactsIndex.open(item.data.uid);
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
        for (let i = 0; i < buttons.count; i++) {
            const button = buttons.itemAt(i);
            if (button) {
                button.go(showButtons, animated);
            }
        }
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

    // How wide a chip's words are.
    FontMetrics {
        id: chipMetrics
        font.pixelSize: Look.searchKindTextSize
        font.letterSpacing: D.Tokens.textSpacing(Look.searchKindTextSize)
    }

    // A sign drawn as lines on a square of 24.
    component Glyph: Shape {
        id: glyph
        property string path
        property color ink: Look.searchDim
        property real size: 24
        property real line: 1.6

        width: 24
        height: 24
        scale: size / 24
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: glyph.ink
            strokeWidth: glyph.line
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: glyph.path
            }
        }
    }

    // Search's glass: the shell's glass, whiter, with the design's edge: one faint line of
    // light along its top and left, none along its bottom and right, and no dark line on
    // either side of it (the rim a tenth white over the glass).
    component SpotGlass: Item {
        id: spotGlass
        property real radius: Look.searchRadius

        Glass {
            anchors.fill: parent
            radius: spotGlass.radius
            rimBright: Look.searchRim
            rimDim: "transparent"
            rimOneSided: true
            hairline: "transparent"
        }
        D.SquircleRect {
            anchors.fill: parent
            radius: spotGlass.radius
            color: Look.searchWash
        }
    }

    // A thin line across a panel, stopping short of its sides.
    component Hairline: Rectangle {
        x: Look.searchInset
        width: parent.width - 2 * Look.searchInset
        height: 1
        color: Look.searchHairline
    }

    // A page of text, as WaveOS draws a copy: white, a faint edge, grey lines of words
    // under a short first one.
    component Page: Item {
        width: Look.searchPageWidth
        height: Look.searchPageHeight

        Rectangle {
            anchors.fill: parent
            radius: 2
            color: "#ffffff"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.14)
            antialiasing: true
        }
        Repeater {
            model: 7
            Rectangle {
                required property int index
                x: parent.width * 0.18
                y: parent.height * (0.17 + index * 0.1)
                width: parent.width * (index === 0 ? 0.4 : index === 6 ? 0.5 : 0.64)
                height: Math.max(1, parent.height * 0.035)
                color: Qt.rgba(0, 0, 0, 0.25)
            }
        }
    }

    // What a copy looks like, in a box a page tall: a page for text, or the picture itself,
    // framed as a file's is; and the app it was copied in, its icon small at the lower
    // right, as the design's Clipboard marks every copy.
    component CopyPicture: Item {
        id: copyPicture
        property string picture: ""
        property string app: ""
        readonly property var fromApp: app.length > 0 ? window.appOf(app + ".desktop") || window.appOf(app) : null
        // What of the box the picture covers.
        readonly property real shownWidth: still.visible ? still.paintedWidth : page.width
        readonly property real shownHeight: still.visible ? still.paintedHeight : page.height

        width: Look.searchPageHeight
        height: Look.searchPageHeight

        Page {
            id: page
            anchors.centerIn: parent
            visible: copyPicture.picture.length === 0
        }
        Rectangle {
            visible: still.visible
            anchors.centerIn: parent
            width: copyPicture.shownWidth + 2 * Look.searchPictureFrame
            height: copyPicture.shownHeight + 2 * Look.searchPictureFrame
            radius: 2
            color: "white"
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.18)
        }
        Image {
            id: still
            anchors.fill: parent
            anchors.margins: Look.searchPictureFrame
            visible: copyPicture.picture.length > 0 && status === Image.Ready
            source: copyPicture.picture
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(width * 2, height * 2)
            asynchronous: true
        }
        AppIcon {
            visible: copyPicture.fromApp !== null
            x: (parent.width + copyPicture.shownWidth) / 2 - width * 0.7
            y: (parent.height + copyPicture.shownHeight) / 2 - height * 0.7
            width: Look.searchOpenerBadge
            height: width
            name: visible ? copyPicture.fromApp.icon : ""
        }
    }

    // A file's picture: what it looks like where there is a picture of it, else the
    // icon of its kind.
    component FilePicture: Item {
        id: filePicture
        property string icon
        property string preview
        // The launcher entry of the app it opens in: its icon, small, at the picture's
        // lower right, as the design marks every file in Files' grid.
        property string opener: ""
        readonly property var openerApp: opener.length > 0 ? window.appOf(opener) : null
        // What of its square the picture covers: a wide one only a band across it.
        readonly property real shownWidth: thumb.visible ? thumb.paintedWidth : width
        readonly property real shownHeight: thumb.visible ? thumb.paintedHeight : height

        // A picture of the file lies on a thin white frame with a faint edge, as Files
        // draws one, so that a wide picture reads as a picture and not as a strip.
        Rectangle {
            visible: thumb.visible && filePicture.width >= Look.searchFileIcon
            anchors.centerIn: parent
            width: filePicture.shownWidth + 2 * Look.searchPictureFrame
            height: filePicture.shownHeight + 2 * Look.searchPictureFrame
            radius: 2
            color: "white"
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.18)
        }
        Image {
            id: thumb
            anchors.fill: parent
            visible: status === Image.Ready
            source: filePicture.width > 0 ? filePicture.preview : ""
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(filePicture.width * 2, filePicture.height * 2)
            asynchronous: true
        }
        Image {
            anchors.fill: parent
            visible: !thumb.visible
            source: filePicture.icon.length > 0 && filePicture.width > 0 ? "image://icon/" + filePicture.icon : ""
            sourceSize: Qt.size(filePicture.width * 2, filePicture.height * 2)
        }
        AppIcon {
            visible: filePicture.openerApp !== null && filePicture.width >= Look.searchFileIcon
            // At the lower right of what is drawn, a little over its edge.
            x: (parent.width + filePicture.shownWidth) / 2 - width * 0.75
            y: (parent.height + filePicture.shownHeight) / 2 - height * 0.75
            width: Look.searchOpenerBadge
            height: width
            name: visible ? filePicture.openerApp.icon : ""
        }
    }
    // The picture of anything listed, in a square of its size: an app's icon, a file's
    // picture, or a page for a copy.
    component Picture: Item {
        id: picture
        property string sort
        property string icon
        property string preview
        // A pane's colour, by its name in the design's palette.
        property string tint: ""
        // An action's sign (shared/symbols).
        property string symbol: ""
        // The app a copy was copied in.
        property string app: ""

        AppIcon {
            anchors.fill: parent
            visible: picture.sort === "app" || picture.sort === "calc" || picture.sort === "window" || picture.sort === "contact"
                     || (picture.sort === "action" && picture.icon.length > 0)
            name: visible ? picture.icon : ""
        }
        // A pane of Settings, or an action of WaveOS's own: its sign in white on a tile of
        // its colour (grey for an action), as Settings' sidebar has it.
        D.SquircleRect {
            anchors.fill: parent
            anchors.margins: parent.width * 0.06
            visible: picture.sort === "pane" || (picture.sort === "action" && picture.icon.length === 0)
            radius: width * 0.23
            color: visible && picture.tint.length > 0 && D.Tokens.colors[picture.tint] !== undefined ? D.Tokens.colors[picture.tint] : D.Tokens.colors.graysGray
            D.SymbolIcon {
                anchors.centerIn: parent
                size: parent.width * 0.62
                color: "white"
                source: !parent.visible ? "" : picture.sort === "action" ? "qrc:/symbols/" + picture.symbol + ".svg"
                    // A pane's own symbol (Settings names it by its URL), or the icon theme's.
                    : picture.icon.indexOf(":") >= 0 ? picture.icon
                    : picture.icon.length > 0 ? "image://icon/" + picture.icon : ""
            }
        }
        FilePicture {
            anchors.fill: parent
            visible: picture.sort === "file"
            icon: visible ? picture.icon : ""
            preview: visible ? picture.preview : ""
        }
        CopyPicture {
            visible: picture.sort === "copy"
            anchors.centerIn: parent
            scale: picture.height / Look.searchPageHeight
            picture: visible ? picture.preview : ""
            app: visible ? picture.app : ""
        }
    }

    // A keycap with a word on it ("return").
    component Keycap: D.SquircleRect {
        property alias text: word.text
        property bool bright: false
        width: word.implicitWidth + 2 * Look.searchHitKeyPadding
        height: Look.searchHitKeyHeight
        radius: Look.searchHitKeyRadius
        color: bright ? Qt.rgba(1, 1, 1, 0.25) : Look.searchHitKeyFill
        Text {
            id: word
            anchors.centerIn: parent
            color: parent.bright ? D.Tokens.colors.labelsWhite : Look.searchKeyText
            font.pixelSize: Look.searchHitKeyTextSize
        }
    }

    // A row of chips, to narrow what is listed to one of them; the one chosen is the
    // accent, and choosing it again lets go of it. Where they all fit, `fill` spreads
    // them across the row, as Files' are.
    component Chips: ListView {
        id: chipRow
        property string chosen
        property bool fill: false
        signal choose(string name)
        // How much a row that is to fill, but whose words are too wide for it, sets them
        // smaller so that all of it shows: never below Look.searchKindSmallest.
        readonly property real squeeze: {
            const names = model || [];
            if (!fill || names.length === 0 || width <= 0) {
                return 1;
            }
            let words = 0;
            for (const name of names) {
                words += chipMetrics.advanceWidth(name);
            }
            const room = width - (names.length - 1) * spacing - names.length * 2 * Look.searchKindPadding;
            return Math.max(Look.searchKindSmallest / Look.searchKindTextSize, Math.min(1, room / words));
        }
        function naturalWidth(name) {
            return Math.max(Look.searchKindMinWidth, Math.ceil(chipMetrics.advanceWidth(name) * squeeze) + 2 * Look.searchKindPadding);
        }
        readonly property real natural: {
            let sum = 0;
            const names = model || [];
            for (const name of names) {
                sum += naturalWidth(name);
            }
            return sum + Math.max(0, names.length - 1) * spacing;
        }
        readonly property real extra: fill && count > 0 && natural < width ? (width - natural) / count : 0

        height: Look.searchKindHeight
        orientation: ListView.Horizontal
        spacing: Look.searchKindSpacing
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: chip
            required property string modelData
            readonly property bool chosen: chipRow.chosen === modelData

            width: chipRow.naturalWidth(modelData) + chipRow.extra
            height: chipRow.height

            D.SquircleRect {
                anchors.fill: parent
                radius: Look.searchKindRadius
                color: chip.chosen ? D.Tokens.colors.accent : Look.searchKindFill
            }
            D.SquircleRect {
                anchors.fill: parent
                radius: Look.searchKindRadius
                color: Look.searchQuiet
                visible: chipPointer.hovered && !chip.chosen
            }
            Text {
                anchors.centerIn: parent
                text: chip.modelData
                color: chip.chosen ? D.Tokens.colors.labelsWhite : Look.searchKindText
                font.pixelSize: Look.searchKindTextSize * chipRow.squeeze
                font.letterSpacing: D.Tokens.textSpacing(Look.searchKindTextSize)
            }
            HoverHandler {
                id: chipPointer
            }
            TapHandler {
                onTapped: {
                    chipRow.choose(chip.chosen ? "" : chip.modelData);
                    field.forceActiveFocus();
                }
            }
        }
    }

    // The highlight behind a marked row: shaded, or the accent once picked by hand.
    component RowMark: D.SquircleRect {
        property bool bright: false
        anchors {
            fill: parent
            leftMargin: Look.searchRowInset
            rightMargin: Look.searchRowInset
        }
        radius: Look.searchRowRadius
        color: bright ? D.Tokens.colors.accent : Look.searchQuiet
    }

    // An app as an icon with its name under it: in the grid and the suggested row.
    component Cell: Item {
        id: cell
        required property int index
        required property var modelData
        // Return would start it; nothing is marked in the suggested row.
        property bool marked: false
        readonly property bool bright: marked && window.picked
        signal pointedAt(point where)

        width: Look.searchCellWidth
        height: Look.searchCellHeight

        D.SquircleRect {
            anchors.fill: parent
            anchors.margins: 2
            radius: Look.searchCellRadius
            visible: cell.marked || cellPointer.hovered
            color: cell.bright ? D.Tokens.colors.accent : Look.searchQuiet
        }
        AppIcon {
            id: picture
            anchors.horizontalCenter: parent.horizontalCenter
            y: Look.searchCellIconTop
            width: Look.searchCellIcon
            height: width
            name: cell.modelData.icon
        }
        Text {
            anchors {
                baseline: picture.bottom
                baselineOffset: Look.searchCellBaseline
                left: parent.left
                right: parent.right
                leftMargin: 4
                rightMargin: 4
            }
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: cell.modelData.name
            textFormat: Text.PlainText
            color: cell.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
            font.pixelSize: Look.searchCellTextSize
            font.letterSpacing: D.Tokens.textSpacing(Look.searchCellTextSize)
        }
        HoverHandler {
            id: cellPointer
            onPointChanged: if (hovered) cell.pointedAt(point.scenePosition)
        }
        TapHandler {
            onTapped: {
                catalog.start(cell.modelData);
                search.open = false;
            }
        }
    }

    // An app as a row, in the Applications view's list.
    component AppRow: Item {
        id: row
        required property int index
        required property var modelData
        property bool marked: false
        readonly property bool bright: marked && window.picked

        width: ListView.view ? ListView.view.width : 0
        height: Look.searchRowHeight

        RowMark {
            visible: row.marked
            bright: row.bright
        }
        AppIcon {
            x: Look.searchRowIconLeft
            anchors.verticalCenter: parent.verticalCenter
            width: Look.searchRowIcon
            height: width
            name: row.modelData.icon
        }
        Text {
            anchors {
                left: parent.left
                leftMargin: Look.searchRowTextLeft
                right: parent.right
                rightMargin: Look.searchInset
                verticalCenter: parent.verticalCenter
            }
            elide: Text.ElideRight
            text: row.modelData.name
            textFormat: Text.PlainText
            color: row.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
            font.pixelSize: Look.searchRowTextSize
            font.weight: Look.searchTextWeight
            font.letterSpacing: D.Tokens.textSpacing(Look.searchRowTextSize)
        }
        HoverHandler {
            onPointChanged: if (hovered) window.pointed(row.index, point.scenePosition)
        }
        TapHandler {
            onTapped: {
                catalog.start(row.modelData);
                search.open = false;
            }
        }
    }

    // A thing found, as a row: its picture, its name, and quietly at its end where it is
    // (a file's folder) or when it was copied; on the marked row instead what Return
    // does, with its keycap.
    component ResultRow: Item {
        id: row
        required property int index
        required property var modelData
        property bool marked: false
        readonly property bool bright: marked && window.picked

        width: ListView.view ? ListView.view.width : 0
        height: Look.searchRowHeight

        RowMark {
            visible: row.marked
            bright: row.bright
        }
        Picture {
            x: Look.searchRowIconLeft
            anchors.verticalCenter: parent.verticalCenter
            width: Look.searchRowIcon
            height: width
            sort: row.modelData.sort
            icon: row.modelData.icon
            preview: row.modelData.preview
            tint: row.modelData.sort === "pane" ? (row.modelData.data.color || "") : ""
            symbol: row.modelData.symbol || ""
            app: row.modelData.sort === "copy" ? (row.modelData.data.app || "") : ""
        }
        Row {
            id: end
            anchors {
                right: parent.right
                rightMargin: Look.searchRowIconLeft
                verticalCenter: parent.verticalCenter
            }
            spacing: Look.searchHitGap

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !row.marked && text.length > 0
                width: Math.min(implicitWidth, row.width * 0.38)
                elide: Text.ElideMiddle
                text: row.modelData.detail
                textFormat: Text.PlainText
                color: Look.searchDim
                font.pixelSize: Look.searchRowKindSize
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: row.marked
                text: row.modelData.sort === "copy" || row.modelData.sort === "calc" ? "Copy" : row.modelData.sort === "window" ? "Show" : row.modelData.sort === "action" ? "Run" : row.modelData.sort === "file" && row.modelData.data.isDir ? "Open Folder" : "Open"
                color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchDim
                font.pixelSize: Look.searchHitTextSize
            }
            Keycap {
                anchors.verticalCenter: parent.verticalCenter
                visible: row.marked
                bright: row.bright
                text: "return"
            }
        }
        Text {
            id: titleText
            anchors {
                left: parent.left
                leftMargin: Look.searchRowTextLeft
                right: end.left
                rightMargin: Look.searchInset
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: row.modelData.snippet ? -9 : 0
            }
            elide: Text.ElideRight
            text: row.modelData.title
            textFormat: Text.PlainText
            color: row.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
            font.pixelSize: Look.searchRowTextSize
            font.weight: Look.searchTextWeight
            font.letterSpacing: D.Tokens.textSpacing(Look.searchRowTextSize)
        }
        // A file found by what it says: the line of it that has the words, under its name.
        Text {
            anchors {
                left: parent.left
                leftMargin: Look.searchRowTextLeft
                right: end.left
                rightMargin: Look.searchInset
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: 10
            }
            visible: text.length > 0
            elide: Text.ElideRight
            text: row.modelData.snippet || ""
            textFormat: Text.PlainText
            color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchDim
            font.pixelSize: Look.searchSnippetSize
        }
        HoverHandler {
            onPointChanged: if (hovered) window.pointed(row.index, point.scenePosition)
        }
        TapHandler {
            onTapped: window.act(row.index, false)
        }
    }

    // A file in Files' grid: its picture on a square that is shaded when marked, and
    // its name in up to two lines under it.
    component FileCell: Item {
        id: cell
        // Its place in what is listed (Suggestions, then Recents).
        property int place: 0
        property var file
        property bool marked: false
        readonly property bool bright: marked && window.picked

        width: Look.searchFileCellWidth
        height: Look.searchFileCellHeight

        D.SquircleRect {
            x: (parent.width - width) / 2
            y: Look.searchFileMarkTop
            width: Look.searchFileMark
            height: width
            radius: Look.searchFileMarkRadius
            visible: cell.marked || filePointer.hovered
            color: cell.bright ? D.Tokens.colors.accent : Look.searchQuiet
        }
        FilePicture {
            x: (parent.width - width) / 2
            y: Look.searchFileMarkTop + (Look.searchFileMark - height) / 2
            width: Look.searchFileIcon
            height: width
            icon: cell.file.icon
            preview: cell.file.preview
            opener: cell.file.opener || ""
        }
        Text {
            x: 4
            y: Look.searchFileNameTop
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeightMode: Text.FixedHeight
            lineHeight: Look.searchFileNameLine
            text: cell.file.name
            textFormat: Text.PlainText
            color: D.Tokens.colors.labelsVibrantPrimaryAlpha
            font.pixelSize: Look.searchFileNameSize
        }
        HoverHandler {
            id: filePointer
            onPointChanged: if (hovered) window.pointed(cell.place, point.scenePosition)
        }
        TapHandler {
            onTapped: window.act(cell.place, false)
            onDoubleTapped: window.act(cell.place, false)
        }
    }

    // A copy in Clipboard: a page, its first line, "Text · Copied 9:59 AM", and a round
    // button that puts it back on the clipboard.
    component CopyRow: Item {
        id: row
        required property int index
        required property var modelData
        property bool marked: false
        readonly property bool bright: marked && window.picked

        width: ListView.view ? ListView.view.width : 0
        height: Look.searchRowHeight

        RowMark {
            visible: row.marked
            bright: row.bright
        }
        CopyPicture {
            x: Look.searchPageLeft + (Look.searchPageWidth - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            picture: row.modelData.picture || ""
            app: row.modelData.app || ""
        }
        Text {
            id: copyTitle
            anchors {
                left: parent.left
                leftMargin: Look.searchRowTextLeft
                right: copyButton.left
                rightMargin: Look.searchInset
                baseline: parent.top
                baselineOffset: Look.searchCopyTitleBaseline
            }
            elide: Text.ElideRight
            text: window.copyTitle(row.modelData)
            textFormat: Text.PlainText
            color: row.bright ? D.Tokens.colors.labelsWhite : D.Tokens.colors.labelsVibrantPrimaryAlpha
            font.pixelSize: Look.searchCopyTitleSize
        }
        Text {
            anchors {
                left: copyTitle.left
                right: copyTitle.right
                baseline: parent.top
                baselineOffset: Look.searchCopyNoteBaseline
            }
            elide: Text.ElideRight
            text: (row.modelData.picture ? row.modelData.kind : "Text") + " · " + window.copiedAt(row.modelData.time)
            color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchDim
            font.pixelSize: Look.searchCopyNoteSize
        }
        Item {
            id: copyButton
            x: parent.width - Look.searchCopyButtonInset - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: Look.searchCopyButton
            height: width

            // A filled disc with a solid sign, as the design's.
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: row.bright ? Qt.rgba(1, 1, 1, 0.25) : Look.searchCopyButtonFill
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Look.searchQuiet
                visible: copyPointer.hovered
            }
            D.SymbolIcon {
                anchors.centerIn: parent
                size: Look.searchCopyButtonGlyph
                source: "qrc:/symbols/clipboard.svg"
                color: row.bright ? D.Tokens.colors.labelsWhite : Look.searchCopyButtonInk
            }
            HoverHandler {
                id: copyPointer
            }
            TapHandler {
                onTapped: window.act(row.index, false)
            }
        }
        HoverHandler {
            onPointChanged: if (hovered) window.pointed(row.index, point.scenePosition)
        }
        TapHandler {
            onTapped: window.act(row.index, false)
        }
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
        Repeater {
            id: buttons
            model: window.modes

            Item {
                id: button
                required property int index
                required property var modelData
                // 0 under the field's end, 1 in its place.
                property real out: 0
                readonly property real hiddenX: stage.fieldLeft + Look.searchShortWidth - width
                readonly property real placeX: stage.fieldLeft + Look.searchShortWidth + Look.searchButtonGap + index * (Look.searchButtonSize + Look.searchButtonGap)
                readonly property bool chosen: window.mode === modelData.key

                function go(shown, animated) {
                    coming.stop();
                    going.stop();
                    if (!animated) {
                        out = shown ? 1 : 0;
                    } else if (shown) {
                        coming.restart();
                    } else {
                        going.restart();
                    }
                }

                x: hiddenX + (placeX - hiddenX) * out
                width: Look.searchButtonSize
                height: width
                opacity: Math.max(0, Math.min(1, out * 4))
                // A slight settle to full size: never larger than 1, never bouncing.
                scale: 0.92 + 0.08 * Math.max(0, Math.min(1, out))
                visible: opacity > 0 && !window.apps

                SequentialAnimation {
                    id: coming
                    PauseAnimation {
                        duration: Look.searchButtonsDelay + button.index * Look.searchButtonsStagger
                    }
                    NumberAnimation {
                        target: button
                        property: "out"
                        to: 1
                        duration: D.Motion.control
                        easing.type: D.Motion.outCubic
                    }
                }
                NumberAnimation {
                    id: going
                    target: button
                    property: "out"
                    to: 0
                    duration: D.Motion.instant
                    easing.type: D.Motion.outCubic
                }

                SpotGlass {
                    anchors.fill: parent
                    radius: width / 2
                }
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: button.chosen ? D.Tokens.colors.accent : Look.searchQuiet
                    visible: (button.chosen || buttonPointer.hovered) && !window.leaving
                }
                // The symbol of the mode (shared/symbols); the Store's "A" of
                // Applications is drawn here.
                Glyph {
                    visible: button.modelData.key === "apps" && !window.leaving
                    anchors.centerIn: parent
                    size: Look.searchButtonGlyph
                    path: window.modes[0].glyph
                    ink: button.chosen ? D.Tokens.colors.labelsWhite : Look.searchDim
                }
                D.SymbolIcon {
                    visible: button.modelData.key !== "apps" && !window.leaving
                    anchors.centerIn: parent
                    size: Look.searchButtonGlyph
                    source: "qrc:/symbols/" + button.modelData.key + ".svg"
                    color: button.chosen ? D.Tokens.colors.labelsWhite : Look.searchDim
                }
                HoverHandler {
                    id: buttonPointer
                    onHoveredChanged: {
                        if (hovered) {
                            window.hint = button.modelData.key;
                        } else if (window.hint === button.modelData.key) {
                            window.hint = "";
                        }
                    }
                }
                TapHandler {
                    onTapped: window.choose(button.modelData.key)
                }
            }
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

            SpotGlass {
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
                    Glyph {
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
                                PauseAnimation { duration: 500 }
                                NumberAnimation { to: 0; duration: D.Motion.instant; easing.type: D.Motion.outCubic }
                                PauseAnimation { duration: 380 }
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
                    Picture {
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

                // The line under the field.
                Hairline {
                    visible: window.bodyHeight > 0
                    y: Look.searchHeadHeight
                }

                // The chips of what a search of everything found, or of Files' kinds.
                Chips {
                    id: foundChips
                    visible: !window.apps && (window.mode === "files" || (window.mode.length === 0 && window.searching)) && count > 0
                    x: Look.searchInset
                    y: Look.searchHeadHeight + (Look.searchChipsHeight - Look.searchKindHeight) / 2
                    width: parent.width - 2 * Look.searchInset
                    model: window.chips
                    chosen: window.chosenChip
                    fill: window.mode === "files" && !window.searching && count >= 4
                    onChoose: name => window.category = name
                }

                // What a search found, or in the Applications view what the words mean.
                ListView {
                    id: results
                    readonly property real startY: window.apps ? Look.searchHeadHeight + 1 + Look.searchListPadding : Look.searchHeadHeight + window.hitsTop
                    visible: (window.searching && (window.apps || window.mode.length === 0)) || (!window.apps && window.mode === "actions")
                    y: startY
                    width: parent.width
                    height: Math.max(0, panel.height - startY - (window.apps ? Look.searchListPadding : 0))
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: visible ? window.found : []
                    T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

                    delegate: ResultRow {
                        marked: index === window.marked
                    }
                }

                // Files: its kinds above a line, and the grid of files under it.
                Hairline {
                    visible: window.fileGrid
                    y: Look.searchHeadHeight + Look.searchChipsHeight
                }
                Flickable {
                    id: fileView
                    readonly property real startY: Look.searchHeadHeight + Look.searchChipsHeight + 1
                    readonly property int columns: Look.searchFileColumns
                    readonly property int split: window.searching ? 0 : window.fileSuggestions.length
                    readonly property real recentsTop: split > 0 ? Look.searchSectionHeight : 0
                    // Where the cell at that place in what is listed lies, from the top.
                    function cellY(place) {
                        if (window.searching) {
                            return Math.floor(place / columns) * Look.searchFileCellHeight;
                        }
                        if (place < split) {
                            return Look.searchSectionCellsTop;
                        }
                        return recentsTop + Look.searchSectionCellsTop + Math.floor((place - split) / columns) * Look.searchFileCellHeight;
                    }
                    // Scrolls so that the cell is in sight.
                    function reach(place) {
                        if (place < 0 || place >= window.found.length) {
                            return;
                        }
                        const y = cellY(place);
                        if (y < contentY) {
                            contentY = Math.max(0, y - (place < split || window.searching ? cellY(0) : Look.searchSectionCellsTop));
                        } else if (y + Look.searchFileCellHeight > contentY + height) {
                            contentY = Math.min(contentHeight - height, y + Look.searchFileCellHeight - height + Look.searchListPadding);
                        }
                    }

                    visible: window.fileGrid
                    y: startY
                    width: parent.width
                    height: Math.max(0, panel.height - startY)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: width
                    contentHeight: window.searching
                        ? Math.ceil(window.found.length / columns) * Look.searchFileCellHeight + Look.searchListPadding
                        : recentsTop + (window.fileRecents.length > 0 ? Look.searchSectionCellsTop + Math.ceil(window.fileRecents.length / columns) * Look.searchFileCellHeight + Look.searchListPadding : 0)
                    T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

                    // With words: the files they name.
                    Grid {
                        visible: window.searching
                        x: (fileView.width - fileView.columns * Look.searchFileCellWidth) / 2
                        columns: fileView.columns
                        Repeater {
                            model: window.fileGrid && window.searching ? window.found : []
                            FileCell {
                                required property int index
                                required property var modelData
                                place: index
                                file: modelData
                                marked: index === window.marked && (window.autoMark || window.picked)
                            }
                        }
                    }

                    // Without: Suggestions, and Recents under it.
                    Item {
                        visible: !window.searching && fileView.split > 0
                        width: fileView.width
                        height: Look.searchSectionHeight

                        Text {
                            x: Look.searchInset
                            y: Look.searchSectionBaseline - baselineOffset
                            text: "Suggestions"
                            color: D.Tokens.colors.labelsVibrantPrimaryAlpha
                            font.pixelSize: Look.searchSectionTitleSize
                            font.weight: Font.Bold
                        }
                        Row {
                            x: (fileView.width - fileView.columns * Look.searchFileCellWidth) / 2
                            y: Look.searchSectionCellsTop
                            Repeater {
                                model: window.fileGrid && !window.searching ? window.fileSuggestions : []
                                FileCell {
                                    required property int index
                                    required property var modelData
                                    place: index
                                    file: modelData
                                    marked: index === window.marked && window.picked
                                }
                            }
                        }
                        Hairline {
                            y: Look.searchSectionHeight - 1
                        }
                    }
                    Item {
                        visible: !window.searching && window.fileRecents.length > 0
                        y: fileView.recentsTop
                        width: fileView.width

                        Text {
                            x: Look.searchInset
                            y: Look.searchSectionBaseline - baselineOffset
                            text: "Recents"
                            color: D.Tokens.colors.labelsVibrantPrimaryAlpha
                            font.pixelSize: Look.searchSectionTitleSize
                            font.weight: Font.Bold
                        }
                        Grid {
                            x: (fileView.width - fileView.columns * Look.searchFileCellWidth) / 2
                            y: Look.searchSectionCellsTop
                            columns: fileView.columns
                            Repeater {
                                model: window.fileGrid && !window.searching ? window.fileRecents : []
                                FileCell {
                                    required property int index
                                    required property var modelData
                                    place: fileView.split + index
                                    file: modelData
                                    marked: fileView.split + index === window.marked && window.picked
                                }
                            }
                        }
                    }
                }

                // Clipboard: what was copied, newest first.
                ListView {
                    id: copyList
                    visible: !window.apps && window.mode === "clipboard"
                    y: Look.searchHeadHeight + 1 + Look.searchListPadding
                    width: parent.width
                    height: Math.max(0, panel.height - y - Look.searchListPadding)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: visible ? window.found : []
                    T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

                    delegate: CopyRow {
                        marked: index === window.marked && window.picked
                    }
                }

                // Nothing to list in Files or Clipboard.
                Text {
                    visible: !window.apps && window.found.length === 0
                        && (window.mode === "clipboard" || window.mode === "actions" || (window.mode === "files" && (window.searching ? !files.busy : true)))
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (window.mode === "files" ? fileView.startY : Look.searchHeadHeight) + Look.searchEmptyHeight / 2 - height / 2
                    text: window.mode === "actions" ? "No Actions" : window.mode === "clipboard" ? (clipboard.available || window.searching ? "No Items" : "The clipboard is not being kept")
                        : window.searching ? "No Results" : "No Recent Files"
                    color: D.Tokens.colors.labelsVibrantPrimaryAlpha
                    font.pixelSize: Look.searchEmptyTextSize
                }

                // The kinds of app, to narrow the Applications view to one of them.
                Chips {
                    id: kinds
                    visible: window.browsing
                    x: Look.searchInset
                    y: Look.searchHeadHeight + 1 + (Look.searchKindsHeight - Look.searchKindHeight) / 2
                    width: parent.width - 2 * Look.searchInset
                    model: catalog.kinds
                    chosen: window.kind
                    // Spread across the whole row, as the design's are (804 across).
                    fill: true
                    onChoose: name => window.kind = name
                }

                Hairline {
                    visible: window.browsing
                    y: Look.searchHeadHeight + 1 + Look.searchKindsHeight
                }

                // The row of the apps used last, over every app; not while narrowed.
                Component {
                    id: suggestedRow
                    Item {
                        readonly property bool shown: window.kind.length === 0
                        width: browseList.width
                        height: shown ? Look.searchSuggestedHeight + 1 + (window.asGrid ? Look.searchGridTop : 0) : 0
                        visible: shown

                        Repeater {
                            model: catalog.suggested
                            Cell {
                                x: Look.searchGridInset + index * Look.searchCellWidth
                            }
                        }
                        Hairline {
                            y: Look.searchSuggestedHeight
                        }
                    }
                }

                // Every app, as a list.
                ListView {
                    id: browseList
                    visible: window.browsing && !window.asGrid
                    y: Look.searchHeadHeight + 2 + Look.searchKindsHeight
                    width: parent.width
                    height: Math.max(0, window.bodyHeight - 2 - Look.searchKindsHeight)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: visible ? window.found : []
                    header: suggestedRow
                    T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

                    delegate: AppRow {
                        marked: index === window.marked && window.picked
                    }
                }

                // Every app, as icons.
                GridView {
                    id: browseGrid
                    visible: window.asGrid
                    y: browseList.y
                    width: parent.width
                    height: browseList.height
                    leftMargin: Look.searchGridInset
                    rightMargin: Look.searchGridInset
                    cellWidth: Look.searchCellWidth
                    cellHeight: Look.searchCellHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: visible ? window.found : []
                    header: Item {
                        // The suggested row is laid from the panel's edge, as the list's.
                        width: browseGrid.width - 2 * Look.searchGridInset
                        height: suggestedLoader.height
                        Loader {
                            id: suggestedLoader
                            x: -Look.searchGridInset
                            sourceComponent: suggestedRow
                        }
                    }
                    T.ScrollBar.vertical: D.ScrollBar { windowActive: true }

                    delegate: Cell {
                        marked: index === window.marked && window.picked
                        onPointedAt: where => window.pointed(index, where)
                    }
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
