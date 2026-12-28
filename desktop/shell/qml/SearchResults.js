.pragma library

// Providers already rank their own hits. Keep category order and per-provider
// limits independent of the view and of the time each provider finishes.
function combine(providers) {
    const result = [];
    for (const [hits, limit, make] of providers) {
        for (const hit of hits.slice(0, limit))
            result.push(make(hit));
    }
    return result;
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
    if (chip === "Windows") {
        return entry.sort === "window";
    }
    if (chip === "Actions") {
        return entry.sort === "action";
    }
    return entry.sort === "file" && entry.group === chip;
}
// The chips of a search of everything: the categories it found something in.
function chips(allEntries, groupOrder) {
    const sorts = new Set(allEntries.map(e => e.sort));
    const groups = new Set(allEntries.filter(e => e.sort === "file").map(e => e.group));
    const chips = [];
    if (sorts.has("app")) {
        chips.push("Applications");
    }
    if (sorts.has("pane")) {
        chips.push("Settings");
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

function actionMatches(action, words) {
    return (action.title + " " + action.words).toLowerCase().split(/[\s\u2026]+/).some(w => w.startsWith(words))
        || action.title.toLowerCase().startsWith(words);
}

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

function firstLine(text) {
    for (const line of text.split("\n")) {
        const words = line.replace(/\s+/g, " ").trim();
        if (words.length > 0) {
            return words;
        }
    }
    return "";
}

function ago(time, now) {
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

function actions(dark, nightShift, dnd) {
    return [
        { key: "lock", title: "Lock Screen", symbol: "lock", words: "lock away" },
        { key: "sleep", title: "Sleep", symbol: "sleep", words: "suspend" },
        { key: "restart", title: "Restart\u2026", symbol: "restart", words: "reboot" },
        { key: "shutdown", title: "Shut Down\u2026", symbol: "power", words: "power off turn off" },
        { key: "logout", title: "Log Out\u2026", symbol: "logout", words: "sign out" },
        { key: "screenshot", title: "Take Screenshot", symbol: "screenshot", words: "capture screen record" },
        { key: "overview", title: "Overview", symbol: "overview", words: "windows overview spaces" },
        { key: "dark", title: dark ? "Turn Off Dark Mode" : "Turn On Dark Mode", symbol: "appearance", words: "dark mode light mode appearance" },
        { key: "nightshift", title: nightShift ? "Turn Off Night Shift" : "Turn On Night Shift", symbol: "nightshift", words: "night shift warm" },
        { key: "dnd", title: dnd ? "Turn Off Do Not Disturb" : "Turn On Do Not Disturb", symbol: "focus", words: "do not disturb focus dnd" },
        { key: "files", title: "New Files Window", app: "system-file-manager", words: "files files folder" }
    ];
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
function copyEntry(copy, now) {
    return { sort: "copy", title: copyTitle(copy), icon: "", preview: copy.picture || "", detail: ago(copy.time, now), data: copy, group: "Clipboard" };
}
// What a copy is called: its first line of words, or for a picture "Image (800 × 600)".
function copyTitle(copy) {
    return copy.picture ? "Image (" + copy.width + " \u00D7 " + copy.height + ")" : firstLine(copy.text);
}
function actionEntry(action, mode) {
    return { sort: "action", title: action.title, icon: action.app || "", symbol: action.symbol || "", preview: "", detail: mode === "actions" ? "" : "Action", data: action, group: "Actions" };
}
function calcEntry(hit) {
    return { sort: "calc", title: hit.text, icon: "accessories-calculator", preview: "", detail: hit.kind === "conversion" ? "Conversion" : "Calculator", data: hit, group: "" };
}
function paneEntry(pane) {
    return { sort: "pane", title: pane.title, icon: pane.icon, preview: "", detail: pane.under ? "Settings \u203A " + pane.under : "Settings", data: pane, group: "Settings" };
}
function windowEntry(window, catalog) {
    const app = catalog.find(a => a.id === window.appId + ".desktop" || a.id === window.appId);
    // Said at its end: its app, or "Window" where the window is named after its app, so
    // that it is told from the app above it.
    const detail = window.title === window.appName ? "Window" : window.appName;
    return { sort: "window", title: window.title, icon: app ? app.icon : "", preview: "", detail: detail, data: window, group: "Windows" };
}

// File chips rank the most common openers first, followed by the file kinds.
function fileChips(shown, appOf, limit, groupOrder) {
    const counts = new Map();
    for (const file of shown) {
        const app = file.opener ? appOf(file.opener) : null;
        if (app) counts.set(app.name, (counts.get(app.name) || 0) + 1);
    }
    const apps = Array.from(counts.keys())
        .sort((a, b) => counts.get(b) - counts.get(a) || a.localeCompare(b))
        .slice(0, limit);
    const present = new Set(shown.map(groupOf));
    return apps.concat(groupOrder.filter(g => present.has(g) && !apps.includes(g)));
}
