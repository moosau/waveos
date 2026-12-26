import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSSettings

// The Settings window: the design system's sidebar at the left, its toolbar along the top
// with Back and Forward and the pane's name, and the chosen pane under it. The window draws
// its own frame, so that the sidebar's glass floats inside it with the window's buttons on
// it, as Settings' does.
Window {
    id: window

    // The panes, in the order the sidebar lists them: WaveOS's Settings blocks, a
    // gap between each, in its order, leaving out what WaveOS has no pane for. Every pane is written here; none is
    // borrowed from Plasma's Settings. The icons are symbolic icons of Breeze, drawn
    // white on the kit's icon tile in one of its accent colours (`colorName`, a colour of
    // WaveOS.Design's Palette), never the name of an app's icon, which the WaveOS icon theme
    // would answer with a full-colour tile. A pane `under` another is not in the sidebar:
    // it is a page of that pane's (General's list, Network's Firewall and VPN, Desktop &
    // Dock's Default Apps, Displays' Night Shift, Keyboard's shortcuts, Accessibility's
    // pages), the other pane's row chosen while
    // it shows, and a search still finds it. Accessibility's Keyboard page is listed as
    // Accessibility Keyboard, to tell it from the Keyboard pane; in the toolbar it is
    // Keyboard. `was` is a name a pane had before: --pane and the search still know it by it.
    readonly property var panes: [
        { title: "Wi-Fi", icon: "qrc:/symbols/wifi.svg", colorName: "accentsBlue", group: "network", source: "panes/WiFi.qml" },
        { title: "Bluetooth", icon: "qrc:/symbols/bluetooth.svg", colorName: "accentsBlue", group: "network", source: "panes/Bluetooth.qml" },
        { title: "Network", icon: "qrc:/symbols/pane-network.svg", colorName: "accentsBlue", group: "network", source: "panes/Network.qml" },
        { title: "Firewall", icon: "qrc:/symbols/pane-firewall.svg", colorName: "accentsOrange", group: "network", under: "Network", source: "panes/Firewall.qml" },
        { title: "VPN", icon: "qrc:/symbols/pane-lock.svg", colorName: "accentsBlue", group: "network", under: "Network", source: "panes/Vpn.qml" },
        { title: "Battery", icon: "qrc:/symbols/battery.svg", colorName: "accentsGreen", group: "network", source: "panes/Battery.qml" },

        { title: "General", icon: "qrc:/symbols/pane-general.svg", colorName: "graysGray", group: "general", source: "panes/General.qml" },
        { title: "About", icon: "qrc:/symbols/pane-about.svg", colorName: "graysGray", group: "general", under: "General", source: "panes/About.qml" },
        { title: "Software Update", icon: "qrc:/symbols/pane-general.svg", colorName: "graysGray", group: "general", under: "General", source: "panes/SoftwareUpdate.qml" },
        { title: "Storage", icon: "qrc:/symbols/pane-storage.svg", colorName: "graysGray", group: "general", under: "General", source: "panes/Storage.qml" },
        { title: "Date & Time", icon: "qrc:/symbols/clock.svg", colorName: "accentsBlue", group: "general", under: "General", source: "panes/DateTime.qml" },
        { title: "Language & Region", icon: "qrc:/symbols/pane-network.svg", colorName: "accentsBlue", group: "general", under: "General", source: "panes/Region.qml" },
        { title: "Login Items & Extensions", icon: "qrc:/symbols/pane-login-items.svg", colorName: "graysGray", group: "general", under: "General", source: "panes/LoginItems.qml" },
        { title: "Sharing", icon: "qrc:/symbols/share.svg", colorName: "graysGray", group: "general", under: "General", source: "panes/Sharing.qml" },
        { title: "Startup Disk", icon: "qrc:/symbols/pane-storage.svg", colorName: "graysGray", group: "general", under: "General", source: "panes/StartupDisk.qml" },
        { title: "Transfer or Reset", icon: "qrc:/symbols/restart.svg", colorName: "graysGray", group: "general", under: "General", source: "panes/TransferReset.qml" },
        { title: "Accessibility", icon: "qrc:/symbols/accessibility.svg", colorName: "accentsBlue", group: "general", source: "panes/Accessibility.qml" },
        { title: "Screen Reader", icon: "text-speak-symbolic", colorName: "graysBlack", group: "general", under: "Accessibility", source: "panes/AccessibilityScreenReader.qml" },
        { title: "Zoom", icon: "zoom-in-symbolic", colorName: "graysBlack", group: "general", under: "Accessibility", source: "panes/AccessibilityZoom.qml" },
        { title: "Display", icon: "monitor-symbolic", colorName: "accentsBlue", group: "general", under: "Accessibility", source: "panes/AccessibilityDisplay.qml" },
        { title: "Motion", icon: "speedometer-symbolic", colorName: "accentsGreen", group: "general", under: "Accessibility", source: "panes/AccessibilityMotion.qml" },
        { title: "Audio", icon: "audio-volume-high-symbolic", colorName: "accentsPink", group: "general", under: "Accessibility", source: "panes/AccessibilityAudio.qml" },
        { title: "Accessibility Keyboard", icon: "input-keyboard-symbolic", colorName: "graysBlack", group: "general", under: "Accessibility", source: "panes/AccessibilityKeyboard.qml" },
        { title: "Pointer Control", icon: "input-mouse-symbolic", colorName: "graysGray", group: "general", under: "Accessibility", source: "panes/AccessibilityPointer.qml" },
        { title: "Appearance", icon: "qrc:/symbols/pane-appearance.svg", colorName: "graysBlack", group: "general", source: "panes/Appearance.qml" },
        { title: "Menu Bar", icon: "qrc:/symbols/pane-menubar.svg", colorName: "graysGray", group: "general", source: "panes/MenuBar.qml" },
        { title: "Desktop & Dock", icon: "qrc:/symbols/desktop.svg", colorName: "graysBlack", group: "general", source: "panes/DesktopDock.qml" },
        { title: "Default Apps", icon: "qrc:/symbols/pane-apps.svg", colorName: "graysGray", group: "general", under: "Desktop & Dock", source: "panes/DefaultApps.qml" },
        { title: "Displays", icon: "qrc:/symbols/pane-displays.svg", colorName: "accentsBlue", group: "general", source: "panes/Displays.qml" },
        { title: "Night Shift", icon: "qrc:/symbols/nightshift.svg", colorName: "accentsOrange", group: "general", under: "Displays", source: "panes/NightShift.qml" },
        { title: "Search", icon: "qrc:/symbols/magnifier.svg", colorName: "accentsBlue", group: "general", source: "panes/Search.qml" },
        { title: "Wallpaper", icon: "qrc:/symbols/pane-wallpaper.svg", colorName: "accentsCyan", group: "general", source: "panes/Wallpaper.qml" },

        { title: "Notifications", icon: "qrc:/symbols/pane-notifications.svg", colorName: "accentsRed", group: "alerts", source: "panes/Notifications.qml" },
        { title: "Sound", icon: "qrc:/symbols/volume-high.svg", colorName: "accentsPink", group: "alerts", source: "panes/Sound.qml" },
        { title: "Focus", icon: "qrc:/symbols/focus.svg", colorName: "accentsIndigo", group: "alerts", source: "panes/Focus.qml" },
        { title: "Screen Time", icon: "qrc:/symbols/pane-screentime.svg", colorName: "accentsIndigo", group: "alerts", source: "panes/ScreenTime.qml" },
        { title: "App & Website Activity", icon: "qrc:/symbols/pane-activity.svg", colorName: "accentsBlue", group: "alerts", under: "Screen Time", source: "panes/AppActivity.qml" },

        { title: "Lock Screen", icon: "qrc:/symbols/pane-lock.svg", colorName: "graysBlack", group: "security", source: "panes/LockScreen.qml" },
        { title: "Privacy & Security", icon: "qrc:/symbols/pane-privacy.svg", colorName: "accentsBlue", group: "security", source: "panes/Privacy.qml" },
        { title: "Login Password", icon: "qrc:/symbols/pane-password.svg", colorName: "graysGray", group: "security", source: "panes/LoginPassword.qml" },
        { title: "Users & Groups", icon: "qrc:/symbols/pane-users.svg", colorName: "accentsBlue", group: "security", source: "panes/Users.qml" },

        { title: "Keyboard", icon: "qrc:/symbols/keyboard.svg", colorName: "graysGray", group: "input", source: "panes/Keyboard.qml" },
        { title: "Keyboard Shortcuts", icon: "preferences-desktop-keyboard-shortcut-symbolic", colorName: "graysGray", group: "input", under: "Keyboard", source: "panes/Shortcuts.qml" },
        { title: "Mouse", icon: "qrc:/symbols/mouse.svg", colorName: "graysGray", group: "input", source: "panes/Mouse.qml" },
        { title: "Trackpad", icon: "qrc:/symbols/pane-trackpad.svg", colorName: "graysGray", group: "input", source: "panes/Trackpad.qml" },
        { title: "Drawing Tablet", icon: "input-tablet-symbolic", colorName: "graysGray", group: "input", source: "panes/Tablet.qml" },
        { title: "Game Controllers", icon: "input-gamepad-symbolic", colorName: "graysGray", group: "input", source: "panes/Controllers.qml" },
        { title: "Printers & Scanners", icon: "qrc:/symbols/pane-printers.svg", colorName: "graysGray", group: "input", source: "panes/Printers.qml" },
    ]

    // As wide as WaveOS's settings window, which has one width; only its height changes.
    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowWidth
    maximumWidth: Look.windowWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Settings"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // The panes gone through, in order, and which of them is showing: what Back and
    // Forward walk along. Choosing a pane drops what was ahead of it.
    property var visited: []
    property int visitedAt: -1
    // Set while Back or Forward is choosing the pane, so that it is not added again.
    property bool walking: false
    readonly property bool canGoBack: visitedAt > 0
    readonly property bool canGoForward: visitedAt < visited.length - 1

    function indexOfPane(title) {
        const wanted = title.toLowerCase();
        return window.panes.findIndex(pane => pane.title.toLowerCase() === wanted || (pane.was ?? "").toLowerCase() === wanted && wanted !== "");
    }
    function noteVisit(index) {
        if (walking || (visitedAt >= 0 && visited[visitedAt] === index)) {
            return;
        }
        const kept = visited.slice(0, visitedAt + 1);
        kept.push(index);
        visited = kept;
        visitedAt = kept.length - 1;
    }
    function walk(step) {
        const at = visitedAt + step;
        if (at < 0 || at >= visited.length) {
            return;
        }
        walking = true;
        visitedAt = at;
        sidebar.current = visited[at];
        walking = false;
    }

    // The menus in the menu bar along the top of the screen.
    AppMenuBar {
        host: window
        sidebar: sidebar
    }

    Connections {
        target: system
        function onOpenRequested(title) {
            const index = window.indexOfPane(title);
            if (index >= 0) {
                sidebar.current = index;
            }
            window.show();
            window.raise();
            window.requestActivate();
        }
    }

    // The appearance and accent chosen in the Appearance pane, at once: the design system
    // follows them too, but from the settings file, a moment after they are written.
    Binding {
        target: Tokens
        property: "dark"
        value: appearance.dark
    }
    Binding {
        target: Tokens
        property: "chosenAccent"
        value: appearance.accent.valid ? appearance.accent : "transparent"
    }

    // The sidebar's glass: its margin inside the window's edge.
    readonly property var panel: Tokens.sidebarLooks.panel

    // The kit's window shadow (its wide shadow and the hairline round the window), drawn
    // by the window manager.
    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    // The window's shape. Everything in the window is drawn inside `content`, which is cut
    // to that shape, so nothing reaches past the rounded corners.
    Item {
        id: frame
        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized ? 0 : Tokens.windowRadius

        Rectangle {
            id: shape
            anchors.fill: parent
            radius: frame.radius
            visible: false
            layer.enabled: true
        }

        Item {
            id: content
            anchors.fill: parent

            layer.enabled: frame.radius > 0
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: shape
                // A hard cut with a smooth edge, rather than a fade.
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            // The window's own background, with a hole where the sidebar's glass is: the
            // desktop shows through the glass, blurred, and round it is the window's colour,
            // as Settings' window has it.
            WindowBackground {
                anchors.fill: parent
                color: Look.background
                sidebar: sidebar
            }

            Loader {
                id: paneLoader
                anchors {
                    fill: parent
                    leftMargin: Look.sidebarWidth
                }
                source: window.panes[sidebar.current].source
                // A pane takes another's place at once, with no fade, as in the design.
            }

            // Back and Forward, on one capsule of glass with a hairline between them, and
            // the pane's name after them.
            // The rest of the bar moves the window.
            Toolbar {
                x: Look.sidebarWidth + Look.navGap - Tokens.windowLooks.toolbar.padding[3]
                width: parent.width - x

                ToolbarGroup {
                    anchors.verticalCenter: parent.verticalCenter
                    controlSize: Look.navSize
                    divided: true

                    ToolbarButton {
                        controlSize: Look.navSize
                        glyph: "chevronLeft"
                        glyphSize: Look.navChevronSize
                        enabled: window.canGoBack
                        onClicked: window.walk(-1)
                    }
                    ToolbarButton {
                        controlSize: Look.navSize
                        glyph: "chevronRight"
                        glyphSize: Look.navChevronSize
                        enabled: window.canGoForward
                        onClicked: window.walk(1)
                    }
                }
                // The kit's toolbar puts its title 8 after its buttons; Settings, 14.
                // A pane with a line under its name (Battery's level) shows it under, as the
                // kit's title does a subtitle; a pane that opens with its own large name
                // (General) shows none until that has scrolled away.
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: titles.x + titles.implicitWidth
                    height: titles.implicitHeight
                    visible: paneLoader.item ? paneLoader.item.titleShown : false

                    WindowTitle {
                        id: titles
                        x: Look.titleGap - Tokens.windowLooks.toolbar.spacing
                        text: paneLoader.item ? paneLoader.item.title : ""
                        subtitle: paneLoader.item ? paneLoader.item.subtitle : ""
                    }
                }
            }

            // A pane asking for another: a row of General's list, Night Shift from Displays.
            Connections {
                target: paneLoader.item
                ignoreUnknownSignals: true
                function onOpenPane(title) {
                    const index = window.indexOfPane(title);
                    if (index >= 0) {
                        sidebar.current = index;
                    }
                }
            }

            Sidebar {
                id: sidebar
                // The glass's right edge where Settings' is; the kit's margin is
                // inside the panel.
                width: Look.sidebarWidth + window.panel.margin
                height: parent.height
                panes: window.panes
                // The pane asked for when Settings was started, or the first.
                current: Math.max(0, window.indexOfPane(initialPane || "Appearance"))
                onCurrentChanged: window.noteVisit(current)
                Component.onCompleted: window.noteVisit(current)
            }
        }

        // The line just inside a dark window, as WaveOS draws it (the palette's window
        // rim; none in Light).
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    // The top and bottom edges of the window resize it; its width is fixed.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge; sides: false }
}
