import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Floating Liquid Glass Dock on the bottom, left or right screen edge: pinned
// apps, running unpinned apps, Downloads and Trash stacks. Live settings come
// from Prefs (size, magnification, position, indicators, folders). The layer
// surface spans the whole edge so it stays perfectly centred; only the capsule
// area is interactive and receives KWin backdrop blur.
Item {
    id: root

    readonly property string position: Prefs.dockPosition || "bottom"
    readonly property bool vertical: position === "left" || position === "right"
    // Shrink the icons slightly when a vertical Dock would otherwise overflow
    // the screen height (e.g. many open apps at maximum Dock size).
    readonly property int iconSize: {
        const base = Prefs.dockSize;
        if (!vertical)
            return base;
        const n = Math.max(1, slots.length);
        const iconCount = Math.max(1, n - 1);
        const avail = root.height - 8 - 16 - 11 - 2 * (n - 1);
        const maxIcon = Math.floor((avail / iconCount) - 10);
        return Math.max(28, Math.min(base, maxIcon));
    }

    width: parent ? parent.width : 1280
    height: parent ? parent.height : 800

    property int hoveredSlot: -1
    property var iconRefs: ({})
    property bool _ready: false

    onPositionChanged: { if (_ready) syncLayout(); }
    onWidthChanged: syncWindow()
    onHeightChanged: syncWindow()

    function syncLayout() {
        WindowBridge.setDockPlacement(root.position);
        Qt.callLater(root.syncWindow);
    }

    function windowsForEntry(entry) {
        const wins = Windows.windows || [];
        const out = [];
        if (!entry)
            return out;
        for (let i = 0; i < wins.length; ++i) {
            const w = wins[i];
            const a = Shell.appForWindow(w.appId || "", w.resourceName || "");
            if (a && a.id === entry.id)
                out.push(w);
        }
        return out;
    }

    readonly property var slots: {
        const arr = [];
        const pinned = Shell.pinnedApps || [];
        const pinnedIds = {};
        for (let i = 0; i < pinned.length; ++i) {
            pinnedIds[pinned[i].id] = true;
            arr.push({ kind: "app", app: pinned[i] });
        }
        const wins = Windows.windows || [];
        const seen = {};
        let extras = 0;
        for (let i = 0; i < wins.length; ++i) {
            const w = wins[i];
            const a = Shell.appForWindow(w.appId || "", w.resourceName || "");
            if (!a || pinnedIds[a.id] || seen[a.id])
                continue;
            seen[a.id] = true;
            if (extras === 0)
                arr.push({ kind: "sep" });
            arr.push({ kind: "app", app: a });
            ++extras;
        }
        if (Prefs.dockShowFolders) {
            arr.push({ kind: "sep" });
            arr.push({ kind: "folder", app: { id: "__downloads", name: "Downloads", icon: "waveos-downloads" }, folder: "downloads" });
            arr.push({ kind: "folder", app: { id: "__trash", name: "Trash", icon: "waveos-trash" }, folder: "trash" });
        }
        return arr;
    }

    function slotWidth(slot) {
        return slot && slot.kind === "sep" ? 11 : iconSize;
    }
    function slotHeight(slot) {
        return slot && slot.kind === "sep" ? 11 : iconSize + 10;
    }
    function slotX(index) {
        let x = 0;
        for (let i = 0; i < index; ++i)
            x += (slots[i] && slots[i].kind === "sep" ? 11 : iconSize) + 2;
        return x;
    }
    function slotY(index) {
        let y = 0;
        for (let i = 0; i < index; ++i)
            y += (slots[i] && slots[i].kind === "sep" ? 11 : iconSize + 10) + 2;
        return y;
    }
    readonly property real gridW: {
        if (vertical)
            return iconSize;
        let w = 0;
        for (let i = 0; i < slots.length; ++i)
            w += (slots[i].kind === "sep" ? 11 : iconSize);
        return w + Math.max(0, slots.length - 1) * 2;
    }
    readonly property real gridH: {
        if (!vertical)
            return iconSize + 10;
        let h = 0;
        for (let i = 0; i < slots.length; ++i)
            h += (slots[i].kind === "sep" ? 11 : iconSize + 10);
        return h + Math.max(0, slots.length - 1) * 2;
    }

    function magnifyFor(slotIndex) {
        if (!Prefs.dockMagnification || KitTokens.reducedMotion || hoveredSlot < 0)
            return 1.0;
        const d = slotIndex - hoveredSlot;
        if (Math.abs(d) > 3)
            return 1.0;
        return 1.0 + (Prefs.dockMagnifyAmount || 0.34) * Math.exp(-(d * d) / 3.4);
    }

    function normalizeApp(a) {
        if (!a)
            return {};
        return {
            id: a.id || "",
            name: a.name || "",
            icon: a.icon || "application-x-executable",
            exec: a.exec || "",
            comment: a.comment || "",
            desktopId: a.desktopId || ""
        };
    }

    function onAppClicked(entry, slotIndex) {
        if (!entry)
            return;
        if (entry.id === "__downloads" || entry.id === "__trash") {
            Shell.openFolder(entry.id === "__trash" ? "trash" : "downloads");
            return;
        }
        const wins = windowsForEntry(entry);
        if (wins.length === 0) {
            Shell.launchApp(entry.id);
            if (Prefs.dockAnimateLaunch && iconRefs[slotIndex] && iconRefs[slotIndex].bounce)
                iconRefs[slotIndex].bounce();
            return;
        }
        let target = null;
        for (let i = 0; i < wins.length; ++i) {
            if (!wins[i].minimized && !wins[i].active) {
                target = wins[i];
                break;
            }
        }
        if (!target) {
            let current = null;
            for (let i = 0; i < wins.length; ++i)
                if (wins[i].active) { current = wins[i]; break; }
            if (current && wins.length === 1 && !current.minimized) {
                Windows.minimizeWindow(current.uuid);
                return;
            }
            for (let i = 0; i < wins.length; ++i)
                if (wins[i].minimized) { target = wins[i]; break; }
            if (!target)
                target = wins[0];
        }
        Windows.activateWindow(target.uuid);
    }

    function syncWindow() {
        if (!_ready || capsule.width <= 0 || capsule.height <= 0 || root.width <= 0)
            return;
        const rect = [[capsule.x, capsule.y, Math.ceil(capsule.width), Math.ceil(capsule.height), KitTokens.radiusDock]];
        WindowBridge.setInputRegion("dock", rect);
        WindowBridge.setBlurRegion("dock", rect);
    }

    Component.onCompleted: {
        _ready = true;
        syncLayout();
        syncWindow();
    }

    Connections {
        target: ShellState
        function onDockVisibleChanged() {
            if (ShellState.dockVisible)
                WindowBridge.showWindow("dock");
            else
                WindowBridge.hideWindow("dock");
        }
    }

    Item {
        id: capsule
        readonly property real edgeGap: 8
        width: root.vertical ? root.iconSize + 16 : root.gridW + 16
        height: root.vertical ? root.gridH + 16 : root.iconSize + 16
        x: Math.round((root.width - width) / 2)
        y: root.vertical
            ? Math.round((root.height - height) / 2)
            : root.height - height - edgeGap
        onWidthChanged: root.syncWindow()
        onHeightChanged: root.syncWindow()
        onXChanged: root.syncWindow()
        onYChanged: root.syncWindow()

        GlassSurface {
            anchors.fill: parent
            tier: "floating"
            radius: KitTokens.radiusDock
            shadowEnabled: true
        }

        Item {
            id: grid
            anchors.centerIn: parent
            width: root.gridW
            height: root.gridH

            Repeater {
                id: dockRepeater
                model: root.slots

                delegate: Item {
                    id: slotItem
                    required property var modelData
                    required property int index

                    x: root.vertical ? 0 : root.slotX(slotItem.index)
                    y: root.vertical ? root.slotY(slotItem.index) : 0
                    width: slotItem.modelData.kind === "sep" ? (root.vertical ? root.iconSize : 11) : root.iconSize
                    height: slotItem.modelData.kind === "sep" ? (root.vertical ? 11 : root.iconSize) : root.iconSize + 10

                    // Divider
                    Rectangle {
                        visible: slotItem.modelData.kind === "sep"
                        anchors.centerIn: parent
                        width: root.vertical ? Math.round(root.iconSize * 0.72) : 1
                        height: root.vertical ? 1 : Math.round(root.iconSize * 0.72)
                        color: KitTokens.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
                    }

                    DockAppIcon {
                        id: dockIcon
                        visible: slotItem.modelData.kind !== "sep"
                        anchors.fill: parent
                        iconSize: root.iconSize
                        vertical: root.vertical
                        showIndicator: Prefs.dockShowIndicators
                        app: slotItem.modelData.kind === "folder"
                            ? { id: slotItem.modelData.app.id, name: slotItem.modelData.app.name, icon: slotItem.modelData.app.icon }
                            : root.normalizeApp(slotItem.modelData.app)
                        windows: slotItem.modelData.kind === "app"
                            ? root.windowsForEntry(slotItem.modelData.app) : []
                        magnify: root.magnifyFor(slotItem.index)
                        onHoveredChanged: (hovered) => {
                            if (hovered)
                                root.hoveredSlot = slotItem.index;
                            else if (root.hoveredSlot === slotItem.index)
                                root.hoveredSlot = -1;
                        }
                        onClicked: root.onAppClicked(slotItem.modelData.app, slotItem.index)
                    }

                    Component.onCompleted: {
                        if (slotItem.modelData.kind !== "sep")
                            root.iconRefs[slotItem.index] = dockIcon;
                    }
                }
            }
        }
    }
}
