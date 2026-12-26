import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Full-screen overlay layer hosting every popover, Spotlight, Mission Control,
// menus, the About sheet and confirmation dialogs. Only mapped while a panel
// is open; the compositor blurs exactly the panel regions through KWin.
Item {
    id: root
    width: parent ? parent.width : 1280
    height: parent ? parent.height : 800
    focus: true

    readonly property bool isSpotlight: ShellState.panel === "spotlight"
    readonly property bool isMission: ShellState.panel === "missionControl"
    readonly property bool isLauncher: ShellState.panel === "launcher"
    readonly property bool isMenu: ShellState.isMenu(ShellState.panel)

    function syncWindow() {
        if (ShellState.panel !== "") {
            WindowBridge.showWindow("overlay");
        } else {
            WindowBridge.hideWindow("overlay");
        }
        Qt.callLater(root.updateBlur);
        if (ShellState.panel === "spotlight") {
            Qt.callLater(function() {
                spotlightPanel.reset();
                spotlightPanel.focusInput();
            });
        } else if (ShellState.panel !== "") {
            Qt.callLater(function() {
                root.forceActiveFocus();
            });
        }
    }

    function updateBlur() {
        const rects = [];
        const p = ShellState.panel;
        if (p === "missionControl" || p === "launcher") {
            rects.push([0, 0, width, height, 0]);
        } else if (p === "spotlight" && spotlightPanel.visible) {
            rects.push([spotlightPanel.x, spotlightPanel.y, spotlightPanel.width,
                        Math.ceil(spotlightPanel.height), 24]);
        } else if (p === "controlCenter" && ccPanel.visible) {
            rects.push([ccPanel.x, ccPanel.y, ccPanel.width, Math.ceil(ccPanel.height), 18]);
        } else if (p === "notificationCenter" && ncPanel.visible) {
            rects.push([ncPanel.x, ncPanel.y, ncPanel.width, Math.ceil(ncPanel.height), 18]);
        } else if (p === "about" && aboutPanel.visible) {
            rects.push([aboutPanel.x, aboutPanel.y, aboutPanel.width, Math.ceil(aboutPanel.height), 20]);
        } else if (p === "confirm" && confirmPanel.visible) {
            rects.push([confirmPanel.x, confirmPanel.y, confirmPanel.width, Math.ceil(confirmPanel.height), 20]);
        } else if (root.isMenu && menuPanel.visible) {
            rects.push([menuPanel.x, menuPanel.y, menuPanel.width, Math.ceil(menuPanel.height), 12]);
        }
        WindowBridge.setBlurRegion("overlay", rects);
    }

    Connections {
        target: ShellState
        function onPanelChanged() { root.syncWindow(); }
    }

    Connections {
        target: Shell
        function onSpotlightToggleRequested() { ShellState.togglePanel("spotlight"); }
        function onControlCenterToggleRequested() { ShellState.togglePanel("controlCenter"); }
        function onNotificationCenterToggleRequested() { ShellState.togglePanel("notificationCenter"); }
        function onMissionControlRequested() { ShellState.openPanel("missionControl"); }
        function onLauncherRequested() { ShellState.openPanel("launcher"); }
    }

    Component.onCompleted: syncWindow()
    onWidthChanged: updateBlur()
    onHeightChanged: updateBlur()

    Timer {
        interval: 90
        repeat: true
        running: ShellState.panel !== "" && ShellState.panel !== "missionControl" && ShellState.panel !== "launcher"
        onTriggered: root.updateBlur()
    }

    Keys.onEscapePressed: (event) => {
        if (ShellState.panel === "about" || ShellState.panel === "confirm")
            ShellState.cancelSubPanel();
        else
            ShellState.closePanels();
        event.accepted = true;
    }

    // Backdrop tint for Search, Overview and the app launcher
    Rectangle {
        visible: root.isSpotlight || root.isMission || root.isLauncher
        anchors.fill: parent
        color: "#000000"
        opacity: root.isMission ? 0.26 : (root.isLauncher ? 0.10 : 0.12)
    }

    // Click-outside dismissal. Panels sit above this item and swallow their own
    // clicks, so only clicks on empty overlay space reach it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: (mouse) => {
            if (ShellState.panel === "about" || ShellState.panel === "confirm")
                ShellState.cancelSubPanel();
            else
                ShellState.closePanels();
            mouse.accepted = true;
        }
    }

    // Menus (WaveOS Menu, app menu, File / Edit / View / Window / Help)
    MenuPanel {
        id: menuPanel
        visible: root.isMenu
        panelName: ShellState.panel
        x: Math.min(root.width - width - 8, Math.max(8, ShellState.menuX))
        y: 32
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    // Control Center
    ControlCenterPanel {
        id: ccPanel
        visible: ShellState.panel === "controlCenter"
        x: root.width - width - 12
        y: 36
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    // Notification Center & Widgets
    NotificationCenterPanel {
        id: ncPanel
        visible: ShellState.panel === "notificationCenter"
        x: root.width - width - 12
        y: 36
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    // Search
    SpotlightPanel {
        id: spotlightPanel
        visible: root.isSpotlight
        x: (root.width - width) / 2
        y: 112
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    // Overview
    MissionControlPanel {
        id: missionPanel
        visible: root.isMission
        anchors.fill: parent
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    // Launchpad-style Applications grid
    AppLauncherPanel {
        id: launcherPanel
        visible: root.isLauncher
        anchors.fill: parent
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    // About This WaveOS
    AboutPanel {
        id: aboutPanel
        visible: ShellState.panel === "about"
        x: (root.width - width) / 2
        y: Math.max(60, (root.height - height) / 2 - 30)
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }

    // Confirm Restart / Shut Down / Log Out
    ConfirmPanel {
        id: confirmPanel
        visible: ShellState.panel === "confirm"
        x: (root.width - width) / 2
        y: Math.max(80, (root.height - height) / 2 - 40)
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: KitTokens.motionInstant } }
    }
}
