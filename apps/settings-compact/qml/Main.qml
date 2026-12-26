import QtQuick
import QtQuick.Window
import WaveOS.Kit
import WaveOS.SettingsCompact

Window {
    id: rootWindow

    width: 1000
    height: 700
    minimumWidth: 840
    minimumHeight: 560
    visible: true
    title: "WaveOS Settings"
    color: KitTokens.bgWindow

    // Bind the shared design tokens to WaveOS preferences (live across apps)
    Binding { target: KitTokens; property: "dark"; value: Backend.dark }
    Binding { target: KitTokens; property: "accentName"; value: Prefs.accentName }
    Binding { target: KitTokens; property: "reducedTransparency"; value: Prefs.reducedTransparency }
    Binding { target: KitTokens; property: "reducedMotion"; value: Prefs.reducedMotion }

    property string currentPane: "appearance"
    property string searchQuery: ""
    Component.onCompleted: {
        if (Backend.initialPane && hasPane(Backend.initialPane))
            currentPane = Backend.initialPane;
    }

    readonly property var panes: [
        { id: "appearance",   title: "Appearance",        glyph: "◐", section: "",       desc: "Customize appearance, accent color and Liquid Glass accessibility.",
          keywords: "theme dark light auto accent colour color glass transparency motion reduce" },
        { id: "wallpaper",    title: "Wallpaper",         glyph: "▧", section: "",       desc: "Choose the desktop picture. Light and Dark appearances calibrate glass over it.",
          keywords: "desktop picture background golden gate dusk aurora photo" },
        { id: "dock",         title: "Desktop & Dock",    glyph: "▦", section: "",       desc: "Configure the Dock's size, magnification, position and indicators.",
          keywords: "dock size magnify magnification position bottom left right indicators launch folders animations" },
        { id: "menubar",      title: "Menu Bar",          glyph: "▤", section: "",       desc: "Choose what appears in the Menu Bar and how the clock is formatted.",
          keywords: "menu bar clock 24 hour weekday date search volume network icons" },
        { id: "notifications", title: "Notifications",    glyph: "◔", section: "",       desc: "Manage Focus, notification banners and Notification Center history.",
          keywords: "focus do not disturb dnd banners timeout duration test clear notifications" },
        { id: "sound",        title: "Sound",             glyph: "♪", section: "",       desc: "Control output volume and mute state.",
          keywords: "sound audio volume mute output speaker" },
        { id: "network",      title: "Network",           glyph: "◎", section: "",       desc: "Manage Wi-Fi and Bluetooth radios and see the active connection.",
          keywords: "network wifi wi-fi wireless bluetooth ethernet connection internet" },
        { id: "display",      title: "Displays",          glyph: "▣", section: "",       desc: "Adjust brightness and inspect display details.",
          keywords: "display screen monitor brightness resolution refresh rate scale" },
        { id: "general",      title: "General",           glyph: "⚙", section: "System", desc: "System information and resetting preferences.",
          keywords: "about system info reset settings memory kernel hostname user" },
        { id: "updates",      title: "Software Update",   glyph: "↻", section: "System", desc: "Check for package updates and review update channels.",
          keywords: "updates update apt packages software upgrade store" },
        { id: "shortcuts",    title: "Keyboard Shortcuts", glyph: "⌘", section: "System", desc: "Global shortcuts provided by WaveOS Shell and KWin.",
          keywords: "keyboard shortcuts keys meta space overview search" },
        { id: "accessibility", title: "Accessibility",    glyph: "◉", section: "System", desc: "Reduce transparency and motion across the interface.",
          keywords: "accessibility reduce transparency motion contrast" }
    ]

    readonly property var filteredPanes: {
        const q = searchQuery.trim().toLowerCase();
        if (!q)
            return panes;
        return panes.filter(p => (p.title + " " + p.keywords).toLowerCase().indexOf(q) !== -1);
    }

    function hasPane(id) {
        for (let i = 0; i < panes.length; ++i)
            if (panes[i].id === id) return true;
        return false;
    }

    function paneInfo(id) {
        for (let i = 0; i < panes.length; ++i)
            if (panes[i].id === id) return panes[i];
        return panes[0];
    }

    function selectPane(id) {
        if (!hasPane(id))
            return;
        currentPane = id;
        searchField.text = "";
        searchQuery = "";
        flick.contentY = 0;
    }

    function paneComponent(id) {
        switch (id) {
        case "wallpaper": return wallpaperComp;
        case "dock": return dockComp;
        case "menubar": return menubarComp;
        case "notifications": return notificationsComp;
        case "sound": return soundComp;
        case "network": return networkComp;
        case "display": return displayComp;
        case "general": return generalComp;
        case "updates": return updatesComp;
        case "shortcuts": return shortcutsComp;
        case "accessibility": return accessibilityComp;
        case "appearance":
        default: return appearanceComp;
        }
    }

    Connections {
        target: Backend
        function onPaneRequested(id) { if (id.length > 0) rootWindow.selectPane(id); }
        function onRaiseRequested() {
            rootWindow.show();
            rootWindow.raise();
            rootWindow.requestActivate();
        }
    }

    // Window background
    Rectangle {
        id: rootBg
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: KitTokens.bgGrouped }
            GradientStop { position: 0.45; color: KitTokens.bgWindow }
            GradientStop { position: 1.0; color: KitTokens.bgWindow }
        }
    }
    // Soft accent glow behind the sidebar glass
    Rectangle {
        x: -120; y: -80
        width: 420; height: 460; radius: 210
        color: KitTokens.accentPrimary
        opacity: KitTokens.dark ? 0.12 : 0.08
    }

    // Inset floating Liquid Glass sidebar
    FloatingSidebar {
        id: sidebar
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 10
        width: 238
        showTrafficLights: false
        backdropSource: rootBg

        Text {
            text: "Settings"
            font.family: KitTokens.fontSans
            font.pixelSize: 21
            font.weight: Font.Bold
            color: KitTokens.textPrimary
            leftPadding: 4
            topPadding: 4
            bottomPadding: 4
        }

        SearchField {
            id: searchField
            width: 212
            height: 32
            placeholderText: "Search settings"
            onTextUpdated: (text) => rootWindow.searchQuery = text
        }

        Item { width: 1; height: 2 }

        Repeater {
            model: rootWindow.filteredPanes

            delegate: Column {
                id: navDelegate
                required property var modelData
                required property int index
                width: 212
                spacing: 2

                readonly property var prevItem: index > 0 ? rootWindow.filteredPanes[index - 1] : null

                Item {
                    width: parent.width
                    height: (navDelegate.modelData.section.length > 0
                            && (!navDelegate.prevItem || navDelegate.prevItem.section !== navDelegate.modelData.section)) ? 24 : 0

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        text: navDelegate.modelData.section
                        font.family: KitTokens.fontSans
                        font.pixelSize: KitTokens.typeCaption
                        font.weight: Font.DemiBold
                        color: KitTokens.textTertiary
                    }
                }

                SidebarItem {
                    width: 212
                    height: 31
                    text: navDelegate.modelData.title
                    iconGlyph: navDelegate.modelData.glyph
                    selected: rootWindow.currentPane === navDelegate.modelData.id
                    onClicked: rootWindow.selectPane(navDelegate.modelData.id)
                }
            }
        }

        Item { width: 1; height: 8 }

        Text {
            width: 212
            horizontalAlignment: Text.AlignHCenter
            text: "WaveOS Settings  •  " + Backend.userName + "@" + Backend.hostName
            elide: Text.ElideRight
            font.family: KitTokens.fontSans
            font.pixelSize: KitTokens.typeCaption
            color: KitTokens.textTertiary
        }
    }

    // Right pane
    Item {
        anchors.left: sidebar.right
        anchors.leftMargin: 22
        anchors.right: parent.right
        anchors.rightMargin: 24
        anchors.top: parent.top
        anchors.topMargin: 20
        anchors.bottom: parent.bottom

        Column {
            id: headerCol
            width: parent.width
            spacing: 3

            Text {
                text: rootWindow.paneInfo(rootWindow.currentPane).title
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeLargeTitle
                font.weight: Font.Bold
                color: KitTokens.textPrimary
            }
            Text {
                width: parent.width
                text: rootWindow.paneInfo(rootWindow.currentPane).desc
                wrapMode: Text.WordWrap
                font.family: KitTokens.fontSans
                font.pixelSize: KitTokens.typeBody
                color: KitTokens.textSecondary
            }
        }

        Flickable {
            id: flick
            anchors.top: headerCol.bottom
            anchors.topMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            contentWidth: width
            contentHeight: paneLoader.item ? paneLoader.item.implicitHeight + 28 : 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Loader {
                id: paneLoader
                width: flick.width
                sourceComponent: rootWindow.paneComponent(rootWindow.currentPane)
            }
        }
    }

    // Pane components
    Component { id: appearanceComp;    PaneAppearance {} }
    Component { id: wallpaperComp;     PaneWallpaper {} }
    Component { id: dockComp;          PaneDock {} }
    Component { id: menubarComp;       PaneMenuBar {} }
    Component { id: notificationsComp; PaneNotifications {} }
    Component { id: soundComp;         PaneSound {} }
    Component { id: networkComp;       PaneNetwork {} }
    Component { id: displayComp;       PaneDisplay {} }
    Component { id: generalComp;       PaneGeneral {} }
    Component { id: updatesComp;       PaneUpdates {} }
    Component { id: shortcutsComp;     PaneShortcuts {} }
    Component { id: accessibilityComp; PaneAccessibility {} }
}
