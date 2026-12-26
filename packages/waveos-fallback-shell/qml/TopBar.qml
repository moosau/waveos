import QtQuick
import WaveOS.Kit
import WaveOS.FallbackShell

// Global Menu Bar (top edge, 28px). Clear Liquid Glass over the wallpaper,
// automatically backed by compositor blur; adaptive text contrast via tokens.
Item {
    id: root
    width: parent ? parent.width : 1280
    height: 28

    readonly property var activeWin: Windows.activeWindow
    readonly property var activeApp: (activeWin && activeWin.appId)
        ? Shell.appForWindow(activeWin.appId, activeWin.resourceName || "") : null
    readonly property string appName: activeWin && activeWin.appId ? (activeApp ? activeApp.name : "Application") : "Desktop"
    readonly property var menuNames: [
        { label: "File",   panel: "fileMenu" },
        { label: "Edit",   panel: "editMenu" },
        { label: "View",   panel: "viewMenu" },
        { label: "Go",     panel: "goMenu" },
        { label: "Window", panel: "windowMenu" },
        { label: "Help",   panel: "helpMenu" }
    ]

    // The Golden Gate wallpaper's upper strip is a blue sunset sky, so the
    // clear Menu Bar always uses light ink with a soft dark scrim (clear-menu
    // adaptive menu bar treatment over the photo).
    readonly property color barInk: "#FFFFFF"
    readonly property color barHover: Qt.rgba(1, 1, 1, 0.18)
    readonly property color barActive: Qt.rgba(1, 1, 1, 0.26)

    property string clockText: formatClock(new Date())

    function formatClock(d) {
        const time = Prefs.menuClock24h ? Qt.formatDateTime(d, "HH:mm") : Qt.formatDateTime(d, "h:mm AP");
        if (Prefs.menuShowDate && Prefs.menuShowWeekday)
            return Qt.formatDateTime(d, "ddd MMM d") + "  " + time;
        if (Prefs.menuShowDate)
            return Qt.formatDateTime(d, "MMM d") + "  " + time;
        if (Prefs.menuShowWeekday)
            return Qt.formatDateTime(d, "ddd") + "  " + time;
        return time;
    }

    function updateBlur() {
        WindowBridge.setBlurRegion("topbar", [[0, 0, width, height, 0]]);
    }
    Connections {
        target: Prefs
        function onMenuClock24hChanged() { root.clockText = root.formatClock(new Date()); }
        function onMenuShowDateChanged() { root.clockText = root.formatClock(new Date()); }
        function onMenuShowWeekdayChanged() { root.clockText = root.formatClock(new Date()); }
    }

    Component.onCompleted: {
        updateBlur();
        clockText = formatClock(new Date());
    }
    onWidthChanged: updateBlur()

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.clockText = root.formatClock(new Date())
    }

    // Clear glass material over compositor-blurred wallpaper/content
    GlassSurface {
        anchors.fill: parent
        tier: "clear"
        radius: 0
        shadowEnabled: false
        specularMultiplier: 0.35
        customTint: KitTokens.dark
            ? Qt.rgba(8/255, 11/255, 18/255, 0.32)
            : Qt.rgba(14/255, 20/255, 30/255, 0.20)
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Qt.rgba(1, 1, 1, 0.14)
    }

    // Left: WaveOS menu, active app name, global app menus
    Row {
        id: leftRow
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        BarIconButton {
            icon: "waveos"
            iconSize: 15
            ink: root.barInk
            hoverColor: root.barHover
            activeColor: root.barActive
            activeInk: "#FFFFFF"
            active: ShellState.panel === "waveosMenu"
            onClicked: {
                const p = mapToItem(null, 0, 0);
                ShellState.menuFor("waveosMenu", Math.max(8, p.x));
            }
        }

        BarMenuLabel {
            label: root.appName
            bold: true
            isMenuLabel: false
            ink: root.barInk
            hoverColor: root.barHover
            openedColor: root.barActive
            openedInk: "#FFFFFF"
            opened: ShellState.panel === "appMenu"
            onTriggered: (x) => ShellState.menuFor("appMenu", Math.max(8, x - 8))
        }

        Repeater {
            model: root.menuNames
            delegate: BarMenuLabel {
                required property var modelData
                label: modelData.label
                isMenuLabel: true
                ink: root.barInk
                hoverColor: root.barHover
                openedColor: root.barActive
                openedInk: "#FFFFFF"
                opened: ShellState.panel === modelData.panel
                onTriggered: (x) => ShellState.menuFor(modelData.panel, Math.max(8, x - 8))
                onHoveredMenu: (x) => ShellState.hoverMenu(modelData.panel, Math.max(8, x - 8))
            }
        }
    }

    // Right: system status & quick controls
    Row {
        id: rightRow
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        BarIconButton {
            visible: Prefs.menuShowNetwork
            ink: root.barInk
            hoverColor: root.barHover
            activeColor: root.barActive
            activeInk: "#FFFFFF"
            icon: Shell.networkType === "ethernet" ? "ethernet"
                : (Shell.networkType === "wifi" ? "wifi" : (Shell.wifiEnabled ? "wifi" : "wifi-off"))
            onClicked: ShellState.togglePanel("controlCenter")
        }

        BarIconButton {
            visible: Prefs.menuShowVolume
            ink: root.barInk
            hoverColor: root.barHover
            activeColor: root.barActive
            activeInk: "#FFFFFF"
            icon: Shell.muted || Shell.volume < 0.01 ? "volume-muted" : "volume"
            onClicked: Shell.toggleMute()
        }

        Item { width: 3; height: 1 }

        BarIconButton {
            visible: Prefs.menuShowSearch
            ink: root.barInk
            hoverColor: root.barHover
            activeColor: root.barActive
            activeInk: "#FFFFFF"
            icon: "search"
            active: ShellState.panel === "spotlight"
            onClicked: ShellState.togglePanel("spotlight")
        }

        BarIconButton {
            ink: root.barInk
            hoverColor: root.barHover
            activeColor: root.barActive
            activeInk: "#FFFFFF"
            icon: "control"
            active: ShellState.panel === "controlCenter"
            onClicked: ShellState.togglePanel("controlCenter")
        }

        Item { width: 4; height: 1 }

        BarMenuLabel {
            label: root.clockText
            isMenuLabel: false
            ink: root.barInk
            hoverColor: root.barHover
            openedColor: root.barActive
            openedInk: "#FFFFFF"
            opened: ShellState.panel === "notificationCenter"
            onTriggered: ShellState.togglePanel("notificationCenter")
        }
    }
}
