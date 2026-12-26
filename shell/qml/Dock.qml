pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import QtCore
import org.kde.kirigami.primitives as Kirigami
import org.kde.layershell as LayerShell
import org.kde.taskmanager as TaskManager
import WaveOS.Design as D
import WaveOSShell
import "DockZoom.js" as DockZoom

// The Dock: Files and Apps, the apps kept in it, the apps that are open but not kept, and
// after a line Downloads and the Trash, on a plate of Liquid Wave along the screen's bottom
// (or its left or right side: Settings > Desktop & Dock).
//
// Its measures are the design's, in points at 2x. They all follow from the size of an
// icon's square, 50 there:
// tiles of 40 drawn in it, 53 from one to the next and 24 more across a line; the plate 68
// thick with corners of 22, 9.5 beyond the first and last square, 6 from the screen's edge;
// the line 1 by 51; the dot 4 across with 3 of plate under it. How it grows under the
// pointer is in DockZoom.js.
Window {
    id: dock

    // ---- settings (waveosdockrc) ------------------------------------------------------

    function setting(key, fallback) {
        return dockStore.revision >= 0 ? dockStore.read(key, fallback) : fallback;
    }
    readonly property real tile: Math.max(16, Math.min(128, Number(setting("iconSize", 50))))
    readonly property real zoomAmount: Math.max(0, Math.min(1, Number(setting("magnification", 31)) / 100))
    readonly property bool showsDots: setting("showIndicators", true) === true
    readonly property bool bounces: setting("animateLaunch", true) === true
    readonly property string edge: ["left", "right"].includes(setting("position", "bottom")) ? setting("position", "bottom") : "bottom"
    readonly property bool autoHide: setting("autoHide", false) === true
    // A window minimized goes into its app's icon, not into a place of its own.
    readonly property bool intoIcon: setting("minimizeToApplication", false) === true
    readonly property bool showsRecents: setting("showRecents", true) === true

    readonly property bool dark: Look.dark
    readonly property bool vertical: edge !== "bottom"

    // ---- measures ---------------------------------------------------------------------

    readonly property real unit: tile / 50
    readonly property real spacing: Math.round(3 * unit)
    readonly property real separatorSize: Math.round(21 * unit)
    readonly property real platePad: 9.5 * unit
    readonly property real plateThickness: Math.round(tile + 18 * unit)
    readonly property real plateOffset: 6
    readonly property real iconOffset: Math.round(plateOffset + (plateThickness - tile) / 2)
    readonly property real dotSize: Math.max(3, Math.round(4 * unit))
    readonly property real dotOffset: plateOffset + Math.round(3 * unit)
    readonly property real maxZoom: 1 + zoomAmount
    // How far to either side of the pointer icons grow: 3.8 of them.
    readonly property real zoomReach: 3.8 * (tile + spacing)

    readonly property real length: vertical ? height : width
    readonly property int before: 2
    readonly property int firstAfterIndex: before + shownTasks + recentApps.length
    // After the line: Downloads, the windows minimized, the Trash.
    readonly property int total: firstAfterIndex + 2 + putAway.length
    readonly property real restContent: total * (tile + spacing) + separatorSize + (recentStart >= 0 ? separatorSize + spacing : 0)
    readonly property real restStart: Math.round((length - restContent) / 2)
    readonly property real plateStart: DockZoom.mapped(dock, restStart) - platePad
    readonly property real plateEnd: DockZoom.mapped(dock, restStart + restContent) + platePad

    function placeStart(place) {
        return DockZoom.itemPosition(dock, place);
    }
    function placeEnd(place) {
        return DockZoom.mapped(dock, DockZoom.restStart(dock, place) + dock.tile);
    }

    // ---- the window -------------------------------------------------------------------

    // Along the whole edge, see-through but for the Dock, and as deep as its largest icon
    // with room for a starting one to hop.
    readonly property int sides: edge === "bottom" ? LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
        : (edge === "left" ? LayerShell.Window.AnchorLeft : LayerShell.Window.AnchorRight) | LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
    readonly property real depth: Math.ceil(iconOffset + tile * Math.max(maxZoom, 1.5) + 8)

    width: vertical ? depth : Screen.width
    height: vertical ? Screen.height - Look.barHeight : depth
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    title: "Dock"

    LayerShell.Window.scope: "dock"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: dock.sides
    LayerShell.Window.exclusionZone: 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    // Only the plate, and what lies between it and the screen's edge, takes the pointer while
    // the Dock is at rest; all of the window along it once it is magnified, for the icons
    // that grow out of the plate; and while it is away, a strip at the edge that brings it
    // back.
    readonly property rect inputArea: {
        const start = Math.floor(plateStart);
        const along = Math.ceil(plateEnd) - start;
        const deep = away ? 2 : zoomProgress > 0 || dragged ? depth : plateOffset + plateThickness;
        // Away, the whole edge brings it back.
        const from = away ? 0 : start;
        const much = away ? length : along;
        return edge === "left" ? Qt.rect(0, from, deep, much)
             : edge === "right" ? Qt.rect(width - deep, from, deep, much) : Qt.rect(from, height - deep, much, deep);
    }
    onInputAreaChanged: dockStore.setInputArea(dock, inputArea)
    Component.onCompleted: dockStore.setInputArea(dock, inputArea)

    // ---- hiding -----------------------------------------------------------------------

    // It is away while a window covers its place, or always with "Automatically hide and
    // show the Dock"; the pointer at the screen's edge brings it over the windows, and it
    // goes again once the pointer has left it.
    property bool revealed: false
    readonly property bool busy: hover.hovered || menuOpen || stack.visible || dragged !== null
    readonly property bool away: (autoHide || covered) && !revealed && !menuOpen && !stack.visible
    // How far it has slid out, from 0 to 1.
    property real slid: away ? 1 : 0
    Behavior on slid {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }
    onBusyChanged: {
        if (busy) {
            leaving.stop();
            revealed = true;
        } else {
            leaving.restart();
        }
    }
    Timer {
        id: leaving
        interval: 350
        onTriggered: dock.revealed = false
    }

    // Whether a window covers the plate's place at rest.
    property bool covered: false
    function look() {
        const thick = plateOffset + plateThickness;
        const from = restStart - platePad;
        const much = restContent + 2 * platePad;
        const top = Screen.virtualY + Screen.height - (vertical ? height : 0);
        const x = edge === "bottom" ? Screen.virtualX + from : edge === "left" ? Screen.virtualX : Screen.virtualX + Screen.width - thick;
        const y = edge === "bottom" ? Screen.virtualY + Screen.height - thick : top + from;
        const w = vertical ? thick : much;
        const h = vertical ? much : thick;
        let found = false;
        for (let i = 0; i < open.count && !found; i++) {
            const window = open.objectAt(i);
            if (window && window.showing) {
                const g = window.area;
                found = g.x < x + w && g.x + g.width > x && g.y < y + h && g.y + g.height > y;
            }
        }
        covered = found;
    }
    onRestStartChanged: Qt.callLater(look)
    onEdgeChanged: Qt.callLater(look)
    onTileChanged: Qt.callLater(look)

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel {
        id: windows
        virtualDesktop: desktops.currentDesktop
        filterByVirtualDesktop: true
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    Instantiator {
        id: open
        model: windows
        delegate: QtObject {
            required property var model
            required property int index
            readonly property bool showing: model.IsWindow === true && model.IsMinimized !== true && model.IsHidden !== true
            readonly property rect area: model.Geometry ?? Qt.rect(0, 0, 0, 0)
            readonly property bool files: String(model.AppId ?? "").replace(/\.desktop$/, "") === dock.filesId
            readonly property bool active: model.IsActive === true
            readonly property bool minimized: model.IsMinimized === true
            readonly property bool isWindow: model.IsWindow === true
            readonly property string name: model.display ?? ""
            onShowingChanged: Qt.callLater(dock.look)
            onAreaChanged: Qt.callLater(dock.look)
            onFilesChanged: Qt.callLater(dock.findFiles)
            onIsWindowChanged: Qt.callLater(dock.findFiles)
        }
        onObjectAdded: { Qt.callLater(dock.look); Qt.callLater(dock.findFiles); }
        onObjectRemoved: { Qt.callLater(dock.look); Qt.callLater(dock.findFiles); }
    }

    // ---- the pointer ------------------------------------------------------------------

    property real pointerAt: -1
    property bool inside: false
    property real zoomProgress: inside && !menuOpen && dragged === null && zoomAmount > 0 ? 1 : 0
    // On and off in about six frames of sixty a second, gently at both ends, as counted
    // in the design.
    Behavior on zoomProgress {
        NumberAnimation {
            duration: 95
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.45, 0.1, 0.55, 1.0, 1.0, 1.0]
        }
    }
    // The number of the icon the pointer is on, -1 for none.
    property int pointed: -1

    function track(point) {
        const along = vertical ? point.y : point.x;
        const across = edge === "left" ? point.x : edge === "right" ? width - point.x : height - point.y;
        const tall = inside ? Math.max(plateThickness, platePad + tile * maxZoom) : plateThickness;
        if (away || across > plateOffset + tall || along < plateStart || along > plateEnd) {
            inside = false;
            pointed = -1;
            return;
        }
        pointerAt = along;
        inside = true;
        let found = -1;
        for (let i = 0; i < total && found < 0; i++) {
            // The gap to the next icon counts to the one before it, so the name does not blink.
            if (along >= placeStart(i) && along < placeEnd(i) + spacing) {
                found = i;
            }
        }
        pointed = found;
    }

    readonly property Item pointedItem: {
        if (pointed < 0) {
            return null;
        }
        if (pointed === 0) {
            return filesItem;
        }
        if (pointed === 1) {
            return appsItem;
        }
        if (pointed >= firstAfterIndex) {
            if (pointed === firstAfterIndex || pointed === total - 1) {
                return pointed === firstAfterIndex ? downloads : trash;
            }
            for (let i = 0; i < awayRow.count; i++) {
                const window = awayRow.itemAt(i);
                if (window && window.shown && window.place === pointed) {
                    return window;
                }
            }
            return null;
        }
        if (pointed >= before + shownTasks) {
            return recentsRow.itemAt(pointed - before - shownTasks);
        }
        for (let i = 0; i < tasksRow.count; i++) {
            const item = tasksRow.itemAt(i);
            if (item && item.shown && item.place === pointed) {
                return item;
            }
        }
        return null;
    }

    DockLabel {
        dock: root.owner
        text: dock.inside && !dock.menuOpen && !stack.visible && dock.dragged === null && dock.pointedItem ? dock.pointedItem.title : ""
        at: dock.pointed >= 0 ? (dock.placeStart(dock.pointed) + dock.placeEnd(dock.pointed)) / 2 : 0
    }

    // ---- the apps ---------------------------------------------------------------------

    readonly property string filesId: "org.waveos.Files"
    property int shownTasks: 0
    // The number of the first app that is open but not kept, which has a line before it;
    // -1 for none.
    property int recentStart: -1

    // The apps opened last, neither open nor kept: [{launcher, name, icon}].
    property var recentApps: []
    onShowsRecentsChanged: Qt.callLater(number)
    function openApps() {
        const open = [];
        for (let i = 0; i < tasksRow.count; i++) {
            const item = tasksRow.itemAt(i);
            if (item && item.shown) {
                open.push(String(item.model.LauncherUrlWithoutIcon ?? ""));
            }
        }
        return open;
    }

    // Numbers the apps along the Dock: Files's windows are Files's own icon's.
    function number() {
        let shown = 0;
        let recent = -1;
        for (let i = 0; i < tasksRow.count; i++) {
            const item = tasksRow.itemAt(i);
            if (!item) {
                continue;
            }
            item.place = before + shown;
            if (item.shown) {
                if (!item.pinned && recent < 0) {
                    recent = before + shown;
                } else if (item.pinned && recent >= 0) {
                    // A kept app after one that is not: no clean section to set apart.
                    recent = -2;
                }
                shown++;
            }
        }
        // Up to three of the apps opened last fill the section, those open among them.
        const last = [];
        const others = recent < 0 ? 0 : before + shown - recent;
        for (const launcher of showsRecents ? dockStore.recents : []) {
            if (last.length + others >= 3) {
                break;
            }
            if (tasks.launcherPosition(launcher) === -1 && !openApps().includes(launcher)) {
                const app = dockStore.about(launcher);
                if (app.name) {
                    last.push({ launcher: launcher, name: app.name, icon: app.icon });
                }
            }
        }
        if (JSON.stringify(last) !== JSON.stringify(recentApps)) {
            recentApps = last;
        }
        shownTasks = shown;
        recentStart = !showsRecents || recent === -2 ? -1 : recent >= 0 ? recent : last.length > 0 ? before + shown : -1;
        settle.restart();
    }

    TaskManager.TasksModel {
        id: tasks
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
        hideActivatedLaunchers: true
        separateLaunchers: true
        launchInPlace: true
        sortMode: TaskManager.TasksModel.SortManual
        groupMode: TaskManager.TasksModel.GroupApplications
        groupingWindowTasksThreshold: -1

        property bool ready: false
        onLauncherListChanged: {
            if (ready) {
                dockStore.launchers = launcherList;
            }
        }
        Component.onCompleted: {
            launcherList = dockStore.launchers;
            ready = true;
        }
    }
    Connections {
        target: dockStore
        function onChanged() {
            if (String(tasks.launcherList) !== String(dockStore.launchers)) {
                tasks.launcherList = dockStore.launchers;
            }
            Qt.callLater(dock.number);
        }
    }

    // ---- the windows minimized --------------------------------------------------------

    // Each has a place of its own before the Trash, in the order they came: their names.
    property var putAway: []
    function arrange() {
        const here = [];
        for (let i = 0; i < awayRow.count; i++) {
            const window = awayRow.itemAt(i);
            if (window && window.shown) {
                here.push(window.windowId);
            }
        }
        const next = putAway.filter(id => here.includes(id));
        next.push(...here.filter(id => !next.includes(id)));
        if (String(next) !== String(putAway)) {
            putAway = next;
        }
        settle.restart();
    }
    // Every window of every desktop, one by one.
    TaskManager.TasksModel {
        id: everyWindow
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    // Where the next window minimized will be: before the Trash, the Dock having grown by a
    // place, half of it to either side.
    function nextPlace() {
        const along = DockZoom.restStart(dock, total - 1) - (tile + spacing) / 2;
        const x = edge === "bottom" ? along : edge === "left" ? iconOffset : width - iconOffset - tile;
        const y = edge === "bottom" ? height - iconOffset - tile : along;
        const at = dock.contentItem.mapToGlobal(x, y);
        return Qt.rect(at.x, at.y, tile, tile);
    }

    // Tells the window manager where each app's icon is: where its windows go when put away.
    Timer {
        id: settle
        interval: 300
        onTriggered: {
            for (let i = 0; i < tasksRow.count; i++) {
                const item = tasksRow.itemAt(i);
                if (item) {
                    item.publish();
                }
            }
            for (let i = 0; i < awayRow.count; i++) {
                const window = awayRow.itemAt(i);
                if (window) {
                    window.publish();
                }
            }
        }
    }

    // An app's icon was pressed: its windows come forward (all of them back, if all were
    // put away), or it starts.
    function activate(item) {
        const index = tasks.makeModelIndex(item.index);
        const model = item.model;
        if (model.IsGroupParent === true) {
            const windows = [];
            for (let i = 0; i < tasks.rowCount(index); i++) {
                windows.push(tasks.makeModelIndex(item.index, i));
            }
            const is = role => window => tasks.data(window, role) === true;
            if (windows.some(is(TaskManager.AbstractTasksModel.IsActive))) {
                return;
            }
            if (windows.every(is(TaskManager.AbstractTasksModel.IsMinimized))) {
                windows.forEach(window => tasks.requestToggleMinimized(window));
                tasks.requestActivate(windows[0]);
                return;
            }
            // The one used last of those showing.
            const showing = windows.filter(window => !is(TaskManager.AbstractTasksModel.IsMinimized)(window));
            const when = window => Number(tasks.data(window, TaskManager.AbstractTasksModel.LastActivated) ?? 0);
            showing.sort((a, b) => when(b) - when(a));
            tasks.requestActivate(showing[0]);
        } else if (model.IsMinimized === true) {
            tasks.requestToggleMinimized(index);
            tasks.requestActivate(index);
        } else if (model.IsActive !== true) {
            tasks.requestActivate(index);
        }
    }

    // Files's windows, for its icon.
    property var filesWindows: []
    function findFiles() {
        const found = [];
        for (let i = 0; i < open.count; i++) {
            const window = open.objectAt(i);
            if (window && window.files && window.isWindow) {
                found.push(window);
            }
        }
        filesWindows = found;
    }
    function openFiles() {
        if (filesWindows.length === 0) {
            dockStore.run("waveos-files");
            return;
        }
        if (filesWindows.some(window => window.active)) {
            return;
        }
        const window = filesWindows.find(window => !window.minimized) ?? filesWindows[0];
        const index = windows.makeModelIndex(window.index);
        if (window.minimized) {
            windows.requestToggleMinimized(index);
        }
        windows.requestActivate(index);
    }

    // ---- the menus --------------------------------------------------------------------

    property bool menuOpen: false
    // What the entry chosen does, done once the menu has gone: a window that comes up while
    // it is going is taken for a part of the menu, and goes with it.
    property var chosen: null

    Component { id: entryPart; DropMenuItem {} }
    Component { id: linePart; DropMenuSeparator {} }
    Component { id: headingPart; DropMenuHeader {} }
    Component { id: menuPart; DropMenu {} }

    // Fills a menu from a list: "-" for a line, {heading}, {text, checked, enabled, action},
    // or {text, menu: [...]} for a further menu.
    function fill(menu, entries) {
        const ticks = entries.some(entry => entry.checked !== undefined);
        for (const entry of entries) {
            if (entry === "-") {
                menu.addItem(linePart.createObject(menu.contentItem));
            } else if (entry.heading !== undefined) {
                menu.addItem(headingPart.createObject(menu.contentItem, { text: entry.heading, ticks: ticks }));
            } else if (entry.menu !== undefined) {
                const further = menuPart.createObject(menu, { title: entry.text });
                fill(further, entry.menu);
                menu.addMenu(further);
            } else {
                const row = entryPart.createObject(menu.contentItem, {
                    text: entry.text, enabled: entry.enabled !== false,
                    checkable: entry.checked !== undefined, checked: entry.checked === true
                });
                row.triggered.connect(() => { dock.chosen = entry.action; });
                menu.addItem(row);
            }
        }
    }
    // Opens a menu of these over an icon.
    function openMenu(item, entries) {
        if (menuOpen) {
            return;
        }
        const menu = menuPart.createObject(root);
        fill(menu, entries);
        menu.closed.connect(() => {
            const action = dock.chosen;
            dock.chosen = null;
            dock.menuOpen = false;
            menu.destroy(1000);
            if (action) {
                Qt.callLater(action);
            }
        });
        menuOpen = true;
        const middle = (placeStart(item.place) + placeEnd(item.place)) / 2;
        const off = plateOffset + plateThickness + 6;
        const wide = menu.panelWidth;
        const tall = menu.implicitHeight - menu.roomTop - menu.roomBottom;
        let x, y;
        if (vertical) {
            y = Math.max(0, Math.min(height - tall - 8, middle - tall / 2));
            x = edge === "left" ? off : width - off - wide;
        } else {
            x = Math.max(8, Math.min(width - wide - 8, middle - wide / 2));
            y = height - off - tall;
            menu.roomBottom = Math.min(menu.roomBottom, off);
        }
        menu.roomLeft = vertical ? menu.roomLeft : Math.min(menu.roomLeft, x);
        menu.roomRight = vertical ? menu.roomRight : Math.max(0, Math.min(menu.roomRight, width - x - wide));
        menu.popup(root, x - menu.roomLeft, y - menu.roomTop);
    }

    function appMenu(item) {
        const index = tasks.makeModelIndex(item.index);
        const model = item.model;
        const launcher = model.LauncherUrlWithoutIcon;
        const entries = [];
        const running = model.IsWindow === true;
        const list = [];
        if (running) {
            if (model.IsGroupParent === true) {
                for (let i = 0; i < tasks.rowCount(index); i++) {
                    list.push(tasks.makeModelIndex(item.index, i));
                }
            } else {
                list.push(index);
            }
            for (const window of list) {
                entries.push({
                    text: tasks.data(window, Qt.DisplayRole) || model.AppName,
                    checked: tasks.data(window, TaskManager.AbstractTasksModel.IsActive) === true,
                    action: () => {
                        if (tasks.data(window, TaskManager.AbstractTasksModel.IsMinimized) === true) {
                            tasks.requestToggleMinimized(window);
                        }
                        tasks.requestActivate(window);
                    }
                });
            }
            entries.push("-");
        }
        const actions = dockStore.actions(launcher);
        if (actions.length > 0) {
            for (const action of actions) {
                entries.push({ text: action.name, action: () => dockStore.doAction(launcher, action.id) });
            }
            entries.push("-");
        } else if (running && model.CanLaunchNewInstance === true) {
            entries.push({ text: "New Window", action: () => tasks.requestNewInstance(index) });
            entries.push("-");
        }
        const options = [];
        const address = String(launcher ?? "");
        if (address.length > 0) {
            options.push({
                text: "Keep in Dock", checked: item.pinned,
                action: () => item.pinned ? tasks.requestRemoveLauncher(launcher) : tasks.requestAddLauncher(launcher)
            });
            const path = dockStore.entryPath(launcher);
            if (path.length > 0) {
                options.push({ text: "Show in Files", action: () => files.reveal(path) });
            }
            entries.push({ text: "Options", menu: options });
        }
        if (running) {
            const away = list.every(window => tasks.data(window, TaskManager.AbstractTasksModel.IsMinimized) === true);
            entries.push("-");
            entries.push({
                text: away ? "Show" : "Hide",
                action: () => list.filter(window => (tasks.data(window, TaskManager.AbstractTasksModel.IsMinimized) === true) === away)
                                  .forEach(window => {
                                      const id = tasks.data(window, TaskManager.AbstractTasksModel.WinIdList);
                                      if (!away && id && id.length) {
                                          ShellState.hide(String(id[0]));
                                      }
                                      tasks.requestToggleMinimized(window);
                                  })
            });
            entries.push({ text: "Quit", action: () => tasks.requestClose(index) });
        } else {
            entries.push("-");
            entries.push({ text: "Open", action: () => dock.activate(item) });
        }
        openMenu(item, entries);
    }

    function filesMenu() {
        const entries = filesWindows.map(window => ({
            text: window.name || "Files", checked: window.active,
            action: () => {
                const index = windows.makeModelIndex(window.index);
                if (window.minimized) {
                    windows.requestToggleMinimized(index);
                }
                windows.requestActivate(index);
            }
        }));
        if (entries.length > 0) {
            entries.push("-");
        }
        entries.push({ text: "New Window", action: () => dockStore.run("waveos-files", ["--new-window"]) });
        openMenu(filesItem, entries);
    }

    function stackMenu() {
        const choice = (key, value, now, text) => ({ text: text, checked: now === value, action: () => dockStore.write(key, value) });
        openMenu(downloads, [
            { heading: "Sort by" },
            choice("stackSortBy", "name", downloads.sortBy, "Name"),
            choice("stackSortBy", "modified", downloads.sortBy, "Date Modified"),
            choice("stackSortBy", "kind", downloads.sortBy, "Kind"),
            "-",
            { heading: "Display as" },
            choice("stackDisplayAs", "folder", downloads.displayAs, "Folder"),
            choice("stackDisplayAs", "stack", downloads.displayAs, "Stack"),
            "-",
            { heading: "View content as" },
            choice("stackViewAs", "fan", downloads.viewAs, "Fan"),
            choice("stackViewAs", "grid", downloads.viewAs, "Grid"),
            choice("stackViewAs", "list", downloads.viewAs, "List"),
            choice("stackViewAs", "automatic", downloads.viewAs, "Automatic"),
            "-",
            { text: "Open “" + downloads.title + "”", action: () => dock.openFolder() }
        ]);
    }

    function openFolder() {
        dockStore.run("waveos-files", [downloads.path]);
    }
    function openFile(address, folder) {
        if (folder) {
            dockStore.run("waveos-files", [decodeURIComponent(String(address).replace(/^file:\/\//, ""))]);
        } else {
            Qt.openUrlExternally(address);
        }
    }
    function openStack() {
        if (stack.visible) {
            stack.close();
            return;
        }
        const many = listing.count > stack.most;
        // A fan goes up from the bottom; beside the screen WaveOS shows a grid.
        const as = downloads.viewAs === "automatic" ? (many ? "grid" : "fan") : downloads.viewAs;
        if (as === "list") {
            const entries = [];
            for (let i = 0; i < Math.min(listing.count, 25); i++) {
                const address = listing.get(i, "fileUrl");
                const isFolder = listing.get(i, "fileIsDir");
                entries.push({ text: listing.get(i, "fileName"), action: () => dock.openFile(address, isFolder) });
            }
            if (entries.length === 0) {
                entries.push({ text: "No Items", enabled: false, action: () => {} });
            }
            entries.push("-", { text: "Open in Files", action: () => dock.openFolder() });
            openMenu(downloads, entries);
            return;
        }
        stack.show(as === "fan" && !vertical ? "fan" : "grid", (placeStart(downloads.place) + placeEnd(downloads.place)) / 2);
    }

    FolderListModel {
        id: listing
        folder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
        showDirs: true
        showDotAndDotDot: false
        sortCaseSensitive: false
        sortField: downloads.sortBy === "name" ? FolderListModel.Name : downloads.sortBy === "kind" ? FolderListModel.Type : FolderListModel.Time
    }
    DockStack {
        id: stack
        dock: root.owner
        items: listing
        name: downloads.title
        onOpened: (address, isFolder) => dock.openFile(address, isFolder)
        onFiles: dock.openFolder()
    }

    // Asks before the Trash is emptied. Made when first asked for, as a window with no
    // parent, and once the menu has gone, as the menu bar's dialogs are (MenuBar.qml): made
    // as a part of the Dock, the window manager never showed it.
    property var emptying: null
    Component {
        id: emptyingMaker

        Alert {
            id: ask

            title: "Empty Trash"
            LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
            onRaised: requestActivate()

            Shortcut {
                sequence: "Escape"
                onActivated: ask.shown = false
            }
            Alert.Words {
                Alert.Heading { text: "Are you sure you want to permanently erase the items in the Trash?" }
                Alert.Message { text: "You can’t undo this action." }
            }
            Alert.Buttons {
                id: choices
                Alert.Button {
                    width: choices.each
                    text: "Cancel"
                    onClicked: ask.shown = false
                }
                Alert.Button {
                    width: choices.each
                    primary: true
                    text: "Empty Trash"
                    onClicked: {
                        ask.shown = false;
                        dockStore.emptyTrash();
                    }
                }
            }
        }
    }
    Timer {
        id: emptyLater
        interval: 150
        onTriggered: {
            if (!dock.emptying) {
                dock.emptying = emptyingMaker.createObject(null);
            }
            dock.emptying.shown = true;
        }
    }

    // ---- dragging an app along the Dock, or out of it ---------------------------------

    property Item dragged: null

    // ---- what is seen -----------------------------------------------------------------

    function picture(name) {
        return "file:///usr/share/waveos/icons/" + (dark ? "dark" : "light") + "/" + name + ".png";
    }

    Item {
        id: root

        // The Dock, by a name none of its parts have for a property of their own.
        readonly property var owner: dock

        width: dock.width
        height: dock.height
        x: dock.edge === "left" ? -dock.slid * dock.depth : dock.edge === "right" ? dock.slid * dock.depth : 0
        y: dock.vertical ? 0 : dock.slid * dock.depth

        // The plate: what is behind it blurred, with no change of colour, and lightened by
        // white at 0.16 (darkened in Dark); a bright line round it, brightest along the top.
        Item {
            id: plate

            readonly property real start: Math.round(dock.plateStart)
            readonly property real along: Math.round(dock.plateEnd - dock.plateStart)
            readonly property real corner: 22 * dock.unit

            x: dock.edge === "left" ? dock.plateOffset : dock.edge === "right" ? parent.width - dock.plateOffset - width : start
            y: dock.vertical ? start : parent.height - dock.plateOffset - height
            width: dock.vertical ? dock.plateThickness : along
            height: dock.vertical ? along : dock.plateThickness

            D.GlassShadow {
                anchors.fill: parent
                anchors.margins: -16
                leftMargin: 16; rightMargin: 16; topMargin: 16; bottomMargin: 16
                radius: plate.corner
                color: Qt.rgba(0, 0, 0, dock.dark ? 0.30 : 0.07)
                offset: 0.5
                blur: 8
            }
            D.GlassBackdrop {
                id: backdrop
                anchors.fill: parent
                radius: plate.corner
                // As good as none, but said: left at 1 it is not set at all, and the window
                // manager strengthens the colours behind the plate by half.
                saturation: 1.001
            }
            D.GlassShaderFace {
                anchors.fill: parent
                anchors.margins: -1
                outset: 1
                radius: plate.corner
                fill: !backdrop.available ? (dock.dark ? "#e02a2a2e" : "#e0e6e8ec")
                    : dock.dark ? Qt.rgba(38 / 255, 38 / 255, 42 / 255, 0.42) : Qt.rgba(1, 1, 1, 0.16)
                rimWidth: 0.5
                rimBright: Qt.rgba(1, 1, 1, dock.dark ? 0.34 : 0.33)
                rimDim: Qt.rgba(1, 1, 1, dock.dark ? 0.19 : 0.18)
                innerWidth: 1
                innerBright: Qt.rgba(1, 1, 1, dock.dark ? 0.10 : 0.09)
                innerDim: Qt.rgba(1, 1, 1, dock.dark ? 0.10 : 0.09)
            }
        }

        // The lines: before the apps that are open but not kept, and before Downloads.
        component Line: Item {
            id: line
            property int before: -1
            readonly property real from: DockZoom.separatorStart(dock, Math.max(0, before))
            readonly property real start: DockZoom.mapped(dock, from)
            readonly property real room: DockZoom.mapped(dock, from + dock.separatorSize) - start
            readonly property real tall: Math.round(51 * dock.unit)
            readonly property real across: dock.plateOffset + Math.floor((dock.plateThickness - tall) / 2)

            visible: before >= 0
            anchors.fill: parent
            Rectangle {
                width: dock.vertical ? line.tall : 1
                height: dock.vertical ? 1 : line.tall
                x: dock.edge === "left" ? line.across : dock.edge === "right" ? line.width - line.across - width
                 : Math.round(line.start + (line.room - 1) / 2)
                y: dock.vertical ? Math.round(line.start + (line.room - 1) / 2) : line.height - line.across - height
                color: dock.dark ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(0, 0, 0, 0.43)
            }
        }
        Line { before: dock.recentStart }
        Line { before: dock.firstAfterIndex }

        DockItem {
            id: filesItem
            dock: root.owner
            place: 0
            title: "Files"
            picture: dock.picture("files")
            // Files is always running.
            running: true
            pressed: filesPress.pressed && filesPress.pressedButtons === Qt.LeftButton
            MouseArea {
                id: filesPress
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: mouse => { if (mouse.button === Qt.RightButton) dock.filesMenu(); }
                onClicked: mouse => { if (mouse.button === Qt.LeftButton) dock.openFiles(); }
            }
        }
        DockItem {
            id: appsItem
            dock: root.owner
            place: 1
            title: "Apps"
            picture: dock.picture("apps")
            pressed: appsPress.pressed
            MouseArea {
                id: appsPress
                anchors.fill: parent
                onClicked: dockStore.run("gdbus", ["call", "--session", "--dest", "org.waveos.Shell", "--object-path", "/Shell", "--method", "org.waveos.Shell.toggleApps"])
            }
        }

        Repeater {
            id: tasksRow
            model: tasks
            onItemAdded: Qt.callLater(dock.number)
            onItemRemoved: Qt.callLater(dock.number)

            delegate: DockItem {
                id: app

                required property var model
                required property int index
                readonly property string appId: String(model.AppId ?? "").replace(/\.desktop$/, "")
                readonly property bool shown: appId !== dock.filesId
                readonly property bool pinned: {
                    const kept = tasks.launcherList;
                    const launcher = model.LauncherUrlWithoutIcon;
                    return model.IsLauncher === true || (kept.length > 0 && !!launcher && tasks.launcherPosition(launcher) !== -1);
                }
                readonly property var published: dockStore.badges[appId + ".desktop"] ?? ({})

                dock: root.owner
                place: dock.before
                visible: shown
                title: model.AppName || model.display || ""
                picture: model.decoration
                running: model.IsWindow === true
                badge: published
                bouncing: (model.IsStartup === true && dock.bounces) || model.IsDemandingAttention === true || published.urgent === true
                pressed: press.pressed && press.pressedButtons === Qt.LeftButton && dock.dragged === null
                onIndexChanged: Qt.callLater(dock.number)
                onShownChanged: Qt.callLater(dock.number)
                onPinnedChanged: Qt.callLater(dock.number)
                onRunningChanged: { remember(); settle.restart(); }
                Component.onCompleted: remember()

                // Opened, and not kept: one of the apps opened last.
                function remember() {
                    if (running && shown && !pinned) {
                        dockStore.remember(String(model.LauncherUrlWithoutIcon ?? ""));
                    }
                }

                function publish() {
                    if (model.IsWindow !== true) {
                        return;
                    }
                    const target = shown ? square : filesItem.square;
                    const at = target.mapToGlobal(0, 0);
                    tasks.requestPublishDelegateGeometry(tasks.makeModelIndex(index), Qt.rect(at.x, at.y, target.width, target.height), app);
                }

                MouseArea {
                    id: press

                    property point from
                    // It has been dragged far enough off the Dock to be taken out of it.
                    readonly property bool out: dock.dragged === app && app.dragAcross > dock.tile * 1.4

                    anchors.fill: parent
                    enabled: app.shown
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onPressed: mouse => {
                        from = mapToItem(root, mouse.x, mouse.y);
                        if (mouse.button === Qt.RightButton) {
                            dock.appMenu(app);
                        }
                    }
                    onPositionChanged: mouse => {
                        if (!(pressedButtons & Qt.LeftButton)) {
                            return;
                        }
                        const now = mapToItem(root, mouse.x, mouse.y);
                        const across = dock.edge === "left" ? now.x - from.x : dock.edge === "right" ? from.x - now.x : from.y - now.y;
                        const along = dock.vertical ? now.y : now.x;
                        if (dock.dragged === null && Math.hypot(now.x - from.x, now.y - from.y) > 8) {
                            dock.dragged = app;
                        }
                        if (dock.dragged !== app) {
                            return;
                        }
                        app.dragAcross = Math.max(0, across);
                        // The app whose place it is over makes way for it.
                        for (let i = 0; i < tasksRow.count; i++) {
                            const other = tasksRow.itemAt(i);
                            if (other && other !== app && other.shown && other.pinned === app.pinned && along > other.start && along < other.start + other.size) {
                                tasks.move(app.index, other.index);
                                tasks.syncLaunchers();
                                break;
                            }
                        }
                        app.dragAlong = Qt.binding(() => dock.dragged === app ? along - app.start - app.size / 2 : 0);
                    }
                    onReleased: {
                        const take = out;
                        if (dock.dragged === app) {
                            app.dragAlong = 0;
                            app.dragAcross = 0;
                            dock.dragged = null;
                            dropped = true;
                            if (take && app.pinned) {
                                tasks.requestRemoveLauncher(app.model.LauncherUrlWithoutIcon);
                            }
                        }
                    }
                    onCanceled: {
                        app.dragAlong = 0;
                        app.dragAcross = 0;
                        if (dock.dragged === app) {
                            dock.dragged = null;
                        }
                    }
                    // Let go of after a drag, which is not a click.
                    property bool dropped: false
                    onClicked: mouse => {
                        if (dropped) {
                            dropped = false;
                        } else if (mouse.button === Qt.LeftButton) {
                            if (mouse.modifiers & Qt.ShiftModifier) {
                                tasks.requestNewInstance(tasks.makeModelIndex(app.index));
                            } else {
                                dock.activate(app);
                            }
                        } else if (mouse.button === Qt.MiddleButton) {
                            tasks.requestNewInstance(tasks.makeModelIndex(app.index));
                        }
                    }
                }
            }
        }

        Repeater {
            id: recentsRow
            model: dock.recentApps

            delegate: DockItem {
                id: recentApp
                required property var modelData
                required property int index

                dock: root.owner
                place: dock.before + dock.shownTasks + index
                title: modelData.name
                picture: modelData.icon
                pressed: recentPress.pressed && recentPress.pressedButtons === Qt.LeftButton
                MouseArea {
                    id: recentPress
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            const launcher = recentApp.modelData.launcher;
                            dock.openMenu(recentApp, [
                                { text: "Options", menu: [
                                    { text: "Keep in Dock", checked: false, action: () => tasks.requestAddLauncher(launcher) },
                                    { text: "Remove from Dock", action: () => dockStore.forget(launcher) },
                                    { text: "Show in Files", action: () => files.reveal(dockStore.entryPath(launcher)) }
                                ] },
                                "-",
                                { text: "Open", action: () => dockStore.start(launcher) }
                            ]);
                        }
                    }
                    onClicked: mouse => { if (mouse.button === Qt.LeftButton) dockStore.start(recentApp.modelData.launcher); }
                }
            }
        }

        // The windows minimized: each its picture, with its app's icon in the corner.
        Repeater {
            id: awayRow
            model: everyWindow
            onItemAdded: Qt.callLater(dock.arrange)
            onItemRemoved: Qt.callLater(dock.arrange)

            delegate: DockItem {
                id: put

                required property var model
                required property int index
                readonly property string windowId: model.WinIdList && model.WinIdList.length ? String(model.WinIdList[0]) : ""
                readonly property bool minimized: model.IsWindow === true && model.IsMinimized === true
                readonly property bool shown: minimized && !dock.intoIcon && ShellState.hiddenWindows[windowId] !== true
                readonly property string photo: windowPictures.revision >= 0 && shown ? windowPictures.address(windowId) : ""

                dock: root.owner
                place: dock.firstAfterIndex + 1 + Math.max(0, dock.putAway.indexOf(windowId))
                visible: shown && dock.putAway.includes(windowId)
                title: model.display || model.AppName || ""
                picture: model.decoration
                fills: true
                face: photo.length > 0 ? windowFace : null
                pressed: putPress.pressed && putPress.pressedButtons === Qt.LeftButton
                onShownChanged: {
                    if (shown) {
                        windowPictures.take(windowId);
                    }
                    Qt.callLater(dock.arrange);
                }
                onMinimizedChanged: {
                    if (!minimized) {
                        ShellState.unhide(windowId);
                        windowPictures.drop(windowId);
                    }
                }
                Component.onCompleted: if (shown) windowPictures.take(windowId)
                Component.onDestruction: windowPictures.drop(windowId)

                function publish() {
                    if (model.IsWindow !== true || dock.intoIcon || (minimized && !shown)) {
                        return;
                    }
                    let area = dock.nextPlace();
                    if (shown) {
                        const at = square.mapToGlobal(0, 0);
                        area = Qt.rect(at.x, at.y, square.width, square.height);
                    }
                    everyWindow.requestPublishDelegateGeometry(everyWindow.makeModelIndex(index), area, put);
                }
                function bringBack() {
                    const window = everyWindow.makeModelIndex(index);
                    everyWindow.requestToggleMinimized(window);
                    everyWindow.requestActivate(window);
                }

                Component {
                    id: windowFace
                    Item {
                        Image {
                            anchors.fill: parent
                            anchors.margins: parent.width * 0.04
                            source: put.photo
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                        }
                        Kirigami.Icon {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            width: parent.width * 0.42
                            height: width
                            source: put.model.decoration
                        }
                    }
                }
                MouseArea {
                    id: putPress
                    anchors.fill: parent
                    enabled: put.shown
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            dock.openMenu(put, [
                                { text: "Open", action: () => put.bringBack() },
                                "-",
                                { text: "Close", action: () => everyWindow.requestClose(everyWindow.makeModelIndex(put.index)) }
                            ]);
                        }
                    }
                    onClicked: mouse => { if (mouse.button === Qt.LeftButton) put.bringBack(); }
                }
            }
        }

        DockItem {
            id: downloads

            readonly property string path: decodeURIComponent(String(listing.folder).replace(/^file:\/\//, ""))
            readonly property string sortBy: dock.setting("stackSortBy", "modified")
            readonly property string displayAs: dock.setting("stackDisplayAs", "folder")
            readonly property string viewAs: dock.setting("stackViewAs", "automatic")

            dock: root.owner
            place: dock.firstAfterIndex
            title: path.split("/").pop() || "Downloads"
            picture: dock.picture("downloads")
            fills: true
            face: displayAs === "stack" && listing.count > 0 ? pile : null
            pressed: downloadsPress.pressed && downloadsPress.pressedButtons === Qt.LeftButton
            MouseArea {
                id: downloadsPress
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: mouse => { if (mouse.button === Qt.RightButton) dock.stackMenu(); }
                onClicked: mouse => { if (mouse.button === Qt.LeftButton) dock.openStack(); }
            }
        }
        // Display as Stack: the first three items piled up, the two under the first turned a
        // little either way.
        Component {
            id: pile
            Item {
                id: heap
                Repeater {
                    model: Math.min(3, listing.count)
                    DockStackIcon {
                        required property int index
                        readonly property int under: Math.min(3, listing.count) - 1 - index
                        width: heap.width * (0.84 - under * 0.08)
                        height: width
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -under * heap.height * 0.09
                        rotation: under === 0 ? 0 : under === 1 ? -8 : 8
                        dark: dock.dark
                        name: listing.get(under, "fileName") ?? ""
                        address: listing.get(under, "fileUrl") ?? ""
                        folder: listing.get(under, "fileIsDir") === true
                    }
                }
            }
        }
        DockItem {
            id: trash
            dock: root.owner
            place: dock.total - 1
            title: "Trash"
            picture: dock.picture("trash")
            fills: true
            pressed: trashPress.pressed && trashPress.pressedButtons === Qt.LeftButton
            MouseArea {
                id: trashPress
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        dock.openMenu(trash, [
                            { text: "Open", action: () => dockStore.run("waveos-files", ["trash:/"]) },
                            "-",
                            { text: "Empty Trash…", enabled: dockStore.trashCount > 0, action: () => emptyLater.restart() }
                        ]);
                    }
                }
                onClicked: mouse => { if (mouse.button === Qt.LeftButton) dockStore.run("waveos-files", ["trash:/"]); }
            }
        }

        // The pointer over the whole of it; the icons take the presses. It is the window's and
        // not this item's, which slides off the screen while the Dock is away.
        HoverHandler {
            id: hover
            parent: dock.contentItem
            onPointChanged: if (hovered) dock.track(point.position)
            onHoveredChanged: {
                if (hovered) {
                    dock.track(point.position);
                } else {
                    dock.inside = false;
                    dock.pointed = -1;
                }
            }
        }

        // Files dropped on an app open in it, on the Trash go into it; an app dropped
        // anywhere is kept in the Dock.
        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onPositionChanged: drag => dock.track(Qt.point(drag.x, drag.y))
            onExited: {
                dock.inside = false;
                dock.pointed = -1;
            }
            onDropped: drop => {
                const item = dock.pointedItem;
                const urls = drop.urls;
                dock.inside = false;
                dock.pointed = -1;
                if (urls.length === 0) {
                    return;
                }
                if (item === trash) {
                    dockStore.moveToTrash(urls);
                } else if (urls.every(url => dockStore.isApplication(url))) {
                    urls.forEach(url => tasks.requestAddLauncher(url));
                } else if (item && item.model !== undefined) {
                    tasks.requestOpenUrls(tasks.makeModelIndex(item.index), urls);
                } else {
                    return;
                }
                drop.accept(Qt.CopyAction);
            }
        }
    }
}
