import QtQuick
import QtQml.Models
import org.kde.taskmanager as TaskManager

// What the menu bar needs to know about the windows that are open: which app is in use,
// where that app publishes its menus, and whether a window fills the screen under the bar.
Item {
    id: windows

    // The screen the bar is on, as a rectangle of the desktop.
    required property rect screenArea

    property string appName: ""
    // The launcher entry of the app in use (org.kde.konsole.desktop), for its About box.
    property string appEntry: ""
    // How many windows are hidden: Show All has something to show.
    property int hiddenCount: 0
    property string menuService: ""
    property string menuPath: ""
    // A window on this screen is maximized or full screen, and showing.
    property bool windowFillsScreen: false
    // The window in use is full screen (not only maximized): notifications keep quiet then,
    // as Settings > Notifications says.
    property bool appFullScreen: false

    visible: false

    // Puts the window in use away in the Dock, and closes it.
    function hide() {
        const id = tasks.data(tasks.activeTask, TaskManager.AbstractTasksModel.WinIdList);
        if (id && id.length) {
            ShellState.hide(String(id[0]));
        }
        tasks.requestToggleMinimized(tasks.activeTask);
    }
    // Puts away every window of every other app, as Hide Others does on WaveOS (WaveOS
    // hides an app's windows by putting them away in the Dock).
    function hideOthers() {
        const front = windows.appWindow();
        if (!front) {
            return;
        }
        for (let i = 0; i < open.count; i++) {
            const window = open.objectAt(i);
            if (window && window.isWindow && !window.minimized && !window.sameApp(front)) {
                ShellState.hide(window.windowId);
                tasks.requestToggleMinimized(tasks.makeModelIndex(i));
            }
        }
    }
    // Brings back every window hidden (not those minimized), and leaves the app in use in front.
    function showAll() {
        const active = tasks.activeTask;
        for (let i = 0; i < open.count; i++) {
            const window = open.objectAt(i);
            if (window && window.hiddenAway) {
                tasks.requestToggleMinimized(tasks.makeModelIndex(i));
            }
        }
        if (active && active.valid) {
            Qt.callLater(() => tasks.requestActivate(active));
        }
    }
    // The window of the app in use: the one the window manager says is in front, or the
    // one Plasma's list has as active.
    function appWindow() {
        let active = null;
        for (let i = 0; i < open.count; i++) {
            const window = open.objectAt(i);
            if (!window) {
                continue;
            }
            if (frontWindow.known && !frontWindow.desktop && window.belongsTo(frontWindow.desktopFile, frontWindow.appClass)) {
                return window;
            }
            if (window.inUse) {
                active = window;
            }
        }
        return active;
    }

    function quit() {
        tasks.requestClose(tasks.activeTask);
    }
    // Ends the app in use at once (Force Quit).
    function forceQuit() {
        const pid = tasks.data(tasks.activeTask, TaskManager.AbstractTasksModel.AppPid);
        if (pid > 0) {
            machine.forceQuit(pid);
        }
    }

    function look() {
        let name = "";
        let service = "";
        let path = "";
        let fills = false;
        let entry = "";
        let hidden = 0;
        // The window manager's word on which app is in front (desktop/front-window), when
        // it has given one: the desktop, or the app a window (or a dialog of it) belongs to.
        let front = null;
        let full = false;
        for (let i = 0; i < open.count; i++) {
            const window = open.objectAt(i);
            if (!window) {
                continue;
            }
            fills = fills || window.fillsScreen;
            full = full || (window.inUse && window.fullScreen);
            if (window.hiddenAway) {
                hidden++;
            }
            if (window.inUse) {
                entry = window.appId;
                name = window.name;
                service = window.menuService;
                path = window.menuPath;
            }
            // The app's window in use, or failing that its first: an app with several
            // windows has a menu for each (Files's Merge All Windows works on the one it
            // is chosen from), and the first was taken even with another in use.
            if (frontWindow.known && !frontWindow.desktop && window.belongsTo(frontWindow.desktopFile, frontWindow.appClass)
                    && (!front || (window.inUse && !front.inUse))) {
                front = window;
            }
        }
        if (frontWindow.known && frontWindow.desktop) {
            name = "";
            service = "";
            path = "";
            entry = "";
        } else if (front) {
            entry = front.appId;
            name = front.name;
            service = front.menuService;
            path = front.menuPath;
        }
        appName = name;
        appEntry = entry;
        hiddenCount = hidden;
        menuService = service;
        menuPath = path;
        windowFillsScreen = fills;
        appFullScreen = full;
    }

    Connections {
        target: frontWindow
        function onChanged() {
            windows.look();
        }
    }

    TaskManager.VirtualDesktopInfo {
        id: desktops
    }
    // Not filtered by activity: WaveOS has none, and while KDE's activity service was down
    // or starting again every window was filtered out, so the bar said "Desktop" with an
    // app full screen in front.
    TaskManager.TasksModel {
        id: tasks
        screenGeometry: windows.screenArea
        virtualDesktop: desktops.currentDesktop
        filterByScreen: true
        filterByVirtualDesktop: true
        filterByActivity: false
        groupMode: TaskManager.TasksModel.GroupDisabled
    }
    Instantiator {
        id: open
        model: tasks
        delegate: QtObject {
            required property var model
            readonly property bool inUse: model.IsActive === true
            readonly property bool fillsScreen: model.IsWindow === true && (model.IsMaximized === true || model.IsFullScreen === true) && model.IsMinimized !== true
            readonly property bool fullScreen: model.IsWindow === true && model.IsFullScreen === true && model.IsMinimized !== true
            readonly property string name: model.AppName ?? ""
            readonly property string menuService: model.ApplicationMenuServiceName ?? ""
            readonly property string menuPath: model.ApplicationMenuObjectPath ?? ""
            readonly property string appId: model.AppId ?? ""
            readonly property bool isWindow: model.IsWindow === true
            readonly property bool minimized: model.IsMinimized === true
            readonly property string windowId: model.WinIdList && model.WinIdList.length ? String(model.WinIdList[0]) : ""
            readonly property bool hiddenAway: isWindow && minimized && ShellState.hiddenWindows[windowId] === true
            onHiddenAwayChanged: windows.look()
            // Another window of the same app as `other`.
            function sameApp(other) {
                return other === this || (appId.length > 0 && appId === other.appId)
                    || (appId.length === 0 && name === other.name);
            }
            // Whether this window is the app the window manager says is in front: by its
            // launcher entry's name, or by its window class where it has no entry.
            function belongsTo(desktopFile, appClass) {
                const id = appId.replace(/\.desktop$/, "").toLowerCase();
                const file = desktopFile.replace(/\.desktop$/, "").toLowerCase();
                const cls = appClass.toLowerCase();
                return id.length > 0 && ((file.length > 0 && id === file) || (cls.length > 0 && (id === cls || id.endsWith("." + cls))));
            }
            onInUseChanged: windows.look()
            onFillsScreenChanged: windows.look()
            onFullScreenChanged: windows.look()
            onMinimizedChanged: windows.look()
            onNameChanged: windows.look()
            onMenuServiceChanged: windows.look()
            onMenuPathChanged: windows.look()
        }
        onObjectAdded: windows.look()
        onObjectRemoved: windows.look()
    }
}
