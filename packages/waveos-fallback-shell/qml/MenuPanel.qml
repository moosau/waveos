import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Liquid Glass popover anchored under a Menu Bar item: WaveOS Menu, app menu
// or the global File / Edit / View / Window / Help menus.
Item {
    id: root

    property string panelName: ""
    readonly property var items: root.buildItems(root.panelName)

    width: 268
    implicitHeight: col.implicitHeight + 12
    height: implicitHeight

    // Swallow clicks on empty panel chrome so they don't dismiss the panel.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }

    GlassSurface {
        anchors.fill: parent
        tier: "floating"
        radius: 12
        shadowEnabled: true
    }

    Column {
        id: col
        x: 4
        y: 6
        width: root.width - 8

        MenuList {
            width: parent.width
            items: root.items
        }
    }

    function windowAppName(w) {
        if (!w || !w.appId)
            return "Application";
        const a = Shell.appForWindow(w.appId, w.resourceName || "");
        return a && a.name ? a.name : "Application";
    }

    function openNewWindow(win) {
        if (win && win.uuid && win.appId) {
            const a = Shell.appForWindow(win.appId, win.resourceName || "");
            if (a && a.id && !a.id.startsWith("win:")) {
                Shell.launchApp(a.id);
                return;
            }
        }
        Shell.launchApp("waveos.files");
    }

    function buildItems(panel) {
        const win = Windows.activeWindow || {};
        const hasWin = !!win.uuid;
        const appName = hasWin ? windowAppName(win) : "WaveOS";
        const app = hasWin ? Shell.appForWindow(win.appId || "", win.resourceName || "") : null;
        const appDesc = app && app.comment ? app.comment : "Application";

        if (panel === "waveosMenu") {
            return [
                { label: "About This WaveOS", icon: "info", action: () => ShellState.showAbout("WaveOS", "WaveOS 0.10.0") },
                { separator: true },
                { label: "System Settings…", icon: "settings", action: () => Shell.launchApp("waveos.settings") },
                { label: "WaveOS Gallery", icon: "store", action: () => Shell.launchApp("waveos.gallery") },
                { separator: true },
                { label: "Lock Screen", icon: "lock", shortcut: "⌃⌘Q", action: () => Shell.lockScreen() },
                { label: "Log Out…", icon: "logout", shortcut: "⇧⌘Q", action: () => ShellState.openConfirm("logout") },
                { separator: true },
                { label: "Sleep", icon: "moon", action: () => Shell.suspendSystem() },
                { label: "Restart…", icon: "restart", action: () => ShellState.openConfirm("restart") },
                { label: "Shut Down…", icon: "power", action: () => ShellState.openConfirm("shutdown") }
            ];
        }

        if (panel === "appMenu") {
            if (!hasWin) {
                return [
                    { label: "About This WaveOS", icon: "info", action: () => ShellState.showAbout("WaveOS", "WaveOS 0.10.0") },
                    { separator: true },
                    { label: "System Settings…", icon: "settings", action: () => Shell.launchApp("waveos.settings") }
                ];
            }
            return [
                { label: "About " + appName, icon: "info", action: () => ShellState.showAbout(appName, appDesc) },
                { separator: true },
                { label: "Hide " + appName, icon: "moon", shortcut: "⌘H", action: () => Windows.minimizeWindow(win.uuid) },
                { label: "Quit " + appName, icon: "close", shortcut: "⌘Q", action: () => Windows.closeWindow(win.uuid) }
            ];
        }

        if (panel === "fileMenu") {
            return [
                { label: hasWin ? "New Window" : "New Files Window", icon: "plus", shortcut: "⌘N", action: () => openNewWindow(win) },
                { label: "Home Folder", icon: "folder", action: () => Shell.openFolder("home") },
                { separator: true },
                { label: "Close Window", icon: "close", shortcut: "⌘W", disabled: !hasWin, action: () => Windows.closeWindow(win.uuid) }
            ];
        }

        if (panel === "editMenu") {
            return [
                { label: "Undo", shortcut: "⌘Z", disabled: true },
                { label: "Redo", shortcut: "⇧⌘Z", disabled: true },
                { separator: true },
                { label: "Cut", shortcut: "⌘X", disabled: true },
                { label: "Copy", shortcut: "⌘C", disabled: true },
                { label: "Paste", shortcut: "⌘V", disabled: true },
                { label: "Select All", shortcut: "⌘A", disabled: true }
            ];
        }

        if (panel === "viewMenu") {
            return [
                { label: win.fullscreen ? "Exit Full Screen" : "Enter Full Screen", icon: "apps", shortcut: "⌃⌘F", disabled: !hasWin,
                  action: () => Windows.toggleFullscreenWindow(win.uuid) },
                { separator: true },
                { label: ShellState.dockVisible ? "Hide Dock" : "Show Dock", icon: "folder", action: () => { ShellState.dockVisible = !ShellState.dockVisible; } },
                { label: Shell.dark ? "Use Light Appearance" : "Use Dark Appearance", icon: Shell.dark ? "sun" : "moon", action: () => Shell.toggleDark() },
                { separator: true },
                { label: "Overview", icon: "apps", shortcut: "⌘↑", action: () => ShellState.openPanel("missionControl") }
            ];
        }

        if (panel === "goMenu") {
            return [
                { label: "Home Folder", icon: "folder", shortcut: "⇧⌘H", action: () => Shell.openFolder("home") },
                { label: "Downloads", icon: "download", action: () => Shell.openFolder("downloads") },
                { label: "Trash", icon: "trash", action: () => Shell.openFolder("trash") },
                { separator: true },
                { label: "Applications", icon: "apps", action: () => ShellState.openPanel("launcher") }
            ];
        }

        if (panel === "windowMenu") {
            return [
                { label: "Minimize", icon: "moon", shortcut: "⌘M", disabled: !hasWin, action: () => Windows.minimizeWindow(win.uuid) },
                { label: "Zoom", icon: "plus", disabled: !hasWin, action: () => Windows.toggleMaximizeWindow(win.uuid) },
                { label: "Close", icon: "close", shortcut: "⌘W", disabled: !hasWin, action: () => Windows.closeWindow(win.uuid) },
                { separator: true },
                { label: Windows.showingDesktop ? "Exit Show Desktop" : "Show Desktop", icon: "apps", action: () => Windows.toggleShowDesktop() }
            ];
        }

        if (panel === "helpMenu") {
            return [
                { label: hasWin ? ("About " + appName) : "About This WaveOS", icon: "info", action: () => ShellState.showAbout(hasWin ? appName : "WaveOS", hasWin ? appDesc : "WaveOS 0.10.0") },
                { label: "System Settings", icon: "settings", action: () => Shell.launchApp("waveos.settings") }
            ];
        }

        return [];
    }
}
