import QtQuick
import org.kde.taskmanager as TaskManager
import WaveOSShell

// Dock menus share one popup lifetime. Dispatch after dismissal so an activated
// application receives focus after the popup releases its grab.
Item {
    id: menus
    required property var dock
    required property Item surface
    required property var taskModel
    required property var windowModel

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
                row.triggered.connect(() => { menus.chosen = entry.action; });
                menu.addItem(row);
            }
        }
    }
    // Opens a menu of these over an icon.
    function openMenu(item, entries) {
        if (menuOpen) {
            return;
        }
        const menu = menuPart.createObject(surface);
        fill(menu, entries);
        menu.closed.connect(() => {
            const action = menus.chosen;
            menus.chosen = null;
            menus.menuOpen = false;
            menu.destroy(1000);
            if (action) {
                Qt.callLater(action);
            }
        });
        menuOpen = true;
        const middle = (dock.placeStart(item.place) + dock.placeEnd(item.place)) / 2;
        const off = dock.plateOffset + dock.plateThickness + 6;
        const wide = menu.panelWidth;
        const tall = menu.implicitHeight - menu.roomTop - menu.roomBottom;
        let x, y;
        if (dock.vertical) {
            y = Math.max(0, Math.min(surface.height - tall - 8, middle - tall / 2));
            x = dock.edge === "left" ? off : surface.width - off - wide;
        } else {
            x = Math.max(8, Math.min(surface.width - wide - 8, middle - wide / 2));
            y = surface.height - off - tall;
            menu.roomBottom = Math.min(menu.roomBottom, off);
        }
        menu.roomLeft = dock.vertical ? menu.roomLeft : Math.min(menu.roomLeft, x);
        menu.roomRight = dock.vertical ? menu.roomRight : Math.max(0, Math.min(menu.roomRight, surface.width - x - wide));
        menu.popup(surface, x - menu.roomLeft, y - menu.roomTop);
    }

    function appMenu(item) {
        const index = taskModel.makeModelIndex(item.index);
        const model = item.model;
        const launcher = model.LauncherUrlWithoutIcon;
        const entries = [];
        const running = model.IsWindow === true;
        const list = [];
        if (running) {
            if (model.IsGroupParent === true) {
                for (let i = 0; i < taskModel.rowCount(index); i++) {
                    list.push(taskModel.makeModelIndex(item.index, i));
                }
            } else {
                list.push(index);
            }
            for (const window of list) {
                entries.push({
                    text: taskModel.data(window, Qt.DisplayRole) || model.AppName,
                    checked: taskModel.data(window, TaskManager.AbstractTasksModel.IsActive) === true,
                    action: () => {
                        if (taskModel.data(window, TaskManager.AbstractTasksModel.IsMinimized) === true) {
                            taskModel.requestToggleMinimized(window);
                        }
                        taskModel.requestActivate(window);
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
            entries.push({ text: "New Window", action: () => taskModel.requestNewInstance(index) });
            entries.push("-");
        }
        const options = [];
        const address = String(launcher ?? "");
        if (address.length > 0) {
            options.push({
                text: "Keep in Dock", checked: item.pinned,
                action: () => item.pinned ? taskModel.requestRemoveLauncher(launcher) : taskModel.requestAddLauncher(launcher)
            });
            const path = dockStore.entryPath(launcher);
            if (path.length > 0) {
                options.push({ text: "Show in Files", action: () => files.reveal(path) });
            }
            entries.push({ text: "Options", menu: options });
        }
        if (running) {
            const away = list.every(window => taskModel.data(window, TaskManager.AbstractTasksModel.IsMinimized) === true);
            entries.push("-");
            entries.push({
                text: away ? "Show" : "Hide",
                action: () => list.filter(window => (taskModel.data(window, TaskManager.AbstractTasksModel.IsMinimized) === true) === away)
                                  .forEach(window => {
                                      const id = taskModel.data(window, TaskManager.AbstractTasksModel.WinIdList);
                                      if (!away && id && id.length) {
                                          ShellState.hide(String(id[0]));
                                      }
                                      taskModel.requestToggleMinimized(window);
                                  })
            });
            entries.push({ text: "Quit", action: () => taskModel.requestClose(index) });
        } else {
            entries.push("-");
            entries.push({ text: "Open", action: () => dock.activate(item) });
        }
        openMenu(item, entries);
    }

    function filesMenu(filesItem) {
        const entries = dock.filesWindows.map(window => ({
            text: window.name || "Files", checked: window.active,
            action: () => {
                const index = windowModel.makeModelIndex(window.index);
                if (window.minimized) {
                    windowModel.requestToggleMinimized(index);
                }
                windowModel.requestActivate(index);
            }
        }));
        if (entries.length > 0) {
            entries.push("-");
        }
        entries.push({ text: "New Window", action: () => dockStore.run("waveos-files", ["--new-window"]) });
        openMenu(filesItem, entries);
    }

    function stackMenu(downloads) {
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
}
