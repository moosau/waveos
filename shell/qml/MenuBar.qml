import QtQuick
import QtQuick.Effects
import org.kde.layershell as LayerShell
import WaveOS.Design as D
import WaveOSShell

// The menu bar along the top of the screen: the system's menu, the name and the menus of
// the app in use, and at the end the status signs and the clock. It has no fill: it is
// drawn straight on the wallpaper, white or dark by what the wallpaper is like there.
// While a window fills the screen under it, it is black, with white on it. With Settings >
// Menu Bar's "Show menu bar background" on, it has a frosted fill of its own, as WaveOS's
// bar had before 26, light or dark with the appearance.
Window {
    id: bar

    // The bar item whose menu is open, if one is.
    property Item openItem: null

    // A part of the clock at the end of the bar.
    component ClockText: Text {
        color: Look.barText
        font.pixelSize: Look.barTextSize
        font.weight: Look.barTextWeight
        font.letterSpacing: Look.barTextSpacing
    }

    width: Screen.width
    // Away, only a strip of the bar's window is left, for the pointer to find: the bar
    // itself is above the screen.
    height: autoHide && !revealed ? Look.barLiftStrip : Look.barHeight
    visible: true
    color: "transparent"
    title: "Menu Bar"

    // Kept along the top edge by the window manager, with windows placed below it.
    LayerShell.Window.scope: "waveos-menu-bar"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    // Away, the bar reserves nothing: windows and the desktop's icons have the whole
    // screen, and the bar lies over them when it is down.
    LayerShell.Window.exclusionZone: bar.autoHide ? 0 : Look.barHeight
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    // Notifications keep quiet while an app is full screen, if Settings says so.
    Binding {
        target: notifications
        property: "fullScreen"
        value: windows.appFullScreen
    }

    readonly property bool showsBackground: shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "ShowBackground", false) === true
    onShowsBackgroundChanged: machine.blurBehind(bar, showsBackground)

    // Settings > Menu Bar's "Automatically hide and show the menu bar": the bar is put
    // away, sliding up out of sight, until the pointer comes to the top edge, and goes
    // again a moment after the pointer leaves or a menu closes. While it is away it keeps
    // only a strip of its window at the edge, above other windows, for the pointer to find.
    readonly property bool autoHide: shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "AutoHide", false) === true
    // It is down: shown in full, as it always is when auto-hide is off.
    property bool revealed: true
    // How far up the bar is slid: its whole height while it is away.
    property real lift: autoHide && !revealed ? Look.barHeight : 0
    Behavior on lift {
        NumberAnimation {
            duration: D.Motion.control
            easing.type: D.Motion.outCubic
        }
    }
    // The window keeps the strip's height while the bar slides up, and grows again as it
    // comes down.
    Behavior on height {
        NumberAnimation {
            duration: D.Motion.control
            easing.type: D.Motion.outCubic
        }
    }
    // A menu that is open keeps the bar shown; the pointer over it does too.
    function showBar() {
        settle.stop();
        revealed = true;
    }
    // The pointer has left the bar, or its menu has closed: it goes a moment later, unless
    // the pointer has come back or another menu has opened meanwhile.
    function hideBarSoon() {
        settle.restart();
    }
    Timer {
        id: settle
        interval: 500
        onTriggered: {
            if (!bar.autoHide || bar.openItem || barPointer.hovered) {
                return;
            }
            bar.revealed = false;
        }
    }
    onAutoHideChanged: {
        if (autoHide) {
            if (!openItem && !barPointer.hovered) {
                hideBarSoon();
            }
        } else {
            settle.stop();
            revealed = true;
        }
    }
    onOpenItemChanged: {
        if (openItem) {
            showBar();
        } else if (!barPointer.hovered) {
            hideBarSoon();
        }
    }


    Binding {
        target: Look
        property: "barOnBright"
        value: windows.windowFillsScreen ? false : bar.showsBackground ? !D.Tokens.dark : machine.wallpaperBright
    }

    // The bar's room is the shell's, not the desktop's: Plasma's desktop, which keeps
    // its icons in what it takes for the free part of the screen, is told to keep them
    // under the bar. (Windows are kept under it by the exclusion zone above.) With
    // auto-hide on, the bar takes no room at all: windows and the icons keep the whole
    // screen, and the bar comes down over them as WaveOS's does.
    readonly property rect freeArea: Qt.rect(bar.screen.virtualX, bar.screen.virtualY + (autoHide ? 0 : Look.barHeight),
                                             bar.screen.width, bar.screen.height - (autoHide ? 0 : Look.barHeight))
    onFreeAreaChanged: struts.keepFree(bar.screen.name, freeArea)
    Component.onCompleted: {
        struts.keepFree(bar.screen.name, freeArea);
        machine.blurBehind(bar, showsBackground);
    }

    Windows {
        id: windows
        screenArea: Qt.rect(bar.screen.virtualX, bar.screen.virtualY, bar.screen.width, bar.screen.height)
    }

    AppMenu {
        id: appMenu
        service: windows.menuService
        path: windows.menuPath
    }

    // The Wi-Fi password dialog, made when first asked for, as a window with no parent, as
    // the About box is: made as a part of the bar, the window manager never showed it. It is
    // asked for once whatever asked (the Wi-Fi menu, Control Center) has gone, for the same
    // reason the About box waits (aboutLater).
    property var joinDialog: null
    property var joinWanted: ({})
    Component {
        id: joinDialogMaker
        JoinDialog {}
    }
    Timer {
        id: joinLater
        interval: Look.menuFadeTime + 150
        onTriggered: {
            if (!bar.joinDialog) {
                bar.joinDialog = joinDialogMaker.createObject(null);
            }
            if (bar.joinWanted.other) {
                bar.joinDialog.askOther();
            } else {
                bar.joinDialog.ask(bar.joinWanted.name, bar.joinWanted.why);
            }
        }
    }
    function askPassword(name, why) {
        bar.joinWanted = { name: name, why: why ?? "", other: false };
        joinLater.restart();
    }
    function askOtherNetwork() {
        bar.joinWanted = { other: true };
        joinLater.restart();
    }
    // The About box of an app with none of its own, made when first asked for, as a window
    // with no parent: made as a part of the bar, the window manager was never given it.
    property var aboutDialog: null
    Component {
        id: aboutDialogMaker
        AboutDialog {}
    }

    // The menu of another app's status icon, whichever is opened: one for them all, kept by
    // the bar. The icons are made again whenever an app changes one (StatusNotifier.items),
    // or goes, and a menu that was a part of one went with it while still on the screen,
    // and the shell with it.
    property Item trayOwner: null
    AppMenu {
        id: trayMenuSource
    }
    DropMenu {
        id: trayMenu
        onAboutToHide: bar.closed(bar.trayOwner)
    }
    // The icon whose menu is open has gone (its app went, or changed it and it was made
    // again): the menu goes too.
    Connections {
        target: statusNotifier
        function onItemsChanged() {
            // Once the icons have been made again.
            Qt.callLater(() => {
                if (trayMenu.visible && !bar.trayOwner) {
                    trayMenu.swift = true;
                    trayMenu.dismiss();
                }
            });
        }
    }
    ControlCenter {
        id: controlCenter
        onPasswordWanted: name => {
            controlCenter.close();
            bar.askPassword(name);
        }
        onOtherWanted: {
            controlCenter.close();
            bar.askOtherNetwork();
        }
    }
    NotificationCenter {
        id: notificationCenter
    }
    ForceQuit {
        id: forceQuitWindow
    }
    // Force Quit's key (⌃⌥⎋, Machine) opens the Force Quit Applications window, with
    // the app in front chosen in it.
    Connections {
        target: machine
        function onForceQuitWanted() {
            bar.shut(true);
            forceQuitWindow.openFor(windows.appName);
        }
    }
    // A network whose password is kept would not take it: it has been changed.
    Connections {
        target: network
        function onJoinFailed(name, passwordWanted, why) {
            if (passwordWanted && (!bar.joinDialog || bar.joinDialog.name.length === 0)) {
                bar.askPassword(name, "The password kept for this network was not accepted.");
            }
        }
    }

    // The item whose menu was the last to close, and when (closed).
    property Item lastShut: null
    property real lastShutAt: 0

    // Every item with a menu tells the bar of presses and of the pointer coming over it
    // here, and the bar alone opens and closes the menus.
    //
    // A press on an item opens its menu, and a press on the item whose menu is open
    // closes it, as on WaveOS, whether the menu came by a press or by pointing. Qt does
    // the closing itself: a menu in a window of its own goes for any press outside it,
    // its own item included, and that before the press reaches the item. The item used
    // to take that press for one to open the menu, while the menu was still going; Qt
    // does not open a menu that is still going, so the item stayed lit with no menu under
    // it until it was pressed again. So the bar hears of the menu closing first (closed),
    // and a press on an item whose menu closed a moment before (it comes within a frame
    // or two) is the press that closed it.
    function press(item, menu) {
        if (bar.lastShut === item && Date.now() - bar.lastShutAt < 100) {
            bar.lastShut = null;
            return;
        }
        if (bar.openItem === item) {
            bar.shut(true);
            return;
        }
        bar.open(item, menu);
    }
    // While a menu is open, the pointer coming over another item opens that one's.
    function point(item, menu) {
        if (bar.openItem && bar.openItem !== item) {
            bar.open(item, menu);
        }
    }

    // Opens `menu` under `item`, its edge under the edge of the item's capsule. A menu
    // that was open goes at once, without fading: the next one is already there.
    function open(item, menu) {
        if (bar.openItem === item) {
            return;
        }
        bar.shut(true);
        notificationCenter.close();
        bar.openItem = item;
        // Filled first, so that how wide it is is known.
        if (item.prepare) {
            item.prepare();
        }
        // An app's menu with nothing in it (an editor's Selection with no document open) is
        // not opened: it would be an empty sliver of glass.
        if (menu.count === 0) {
            bar.openItem = null;
            return;
        }
        bar.place(item, menu);
    }
    // Shows `menu` under `item`. A menu still going (fading out after an entry was
    // chosen) cannot be opened again until it has gone: Qt lets it go and the item would
    // be lit with nothing under it. Then the item is lit now, and its menu comes once the
    // old one has gone, unless another menu has been opened meanwhile.
    function place(item, menu) {
        if (menu.visible) {
            const again = () => {
                menu.closed.disconnect(again);
                Qt.callLater(() => {
                    if (bar.openItem === item && !menu.visible) {
                        bar.place(item, menu);
                    }
                });
            };
            menu.closed.connect(again);
            return;
        }
        // Kept on the screen here, and given only the shadow room there is between it
        // and the screen's edges and the bar: the window manager would move a menu
        // whose window reached past them, shadow room and all.
        const origin = item.mapToItem(null, 0, 0).x;
        const most = bar.width - Look.menuEdgeGap - menu.panelWidth;
        const left = Math.max(0, Math.min(origin - item.outset, most));
        menu.roomLeft = Math.min(Look.glassShadowSide, left);
        menu.roomRight = Math.max(0, Math.min(Look.glassShadowSide, bar.width - left - menu.panelWidth));
        menu.roomTop = Math.min(Look.glassShadowTop, Look.menuGap);
        // The room round the panel is part of the menu (DropMenu), so the menu starts that
        // far up and to the left of where its panel is to be.
        menu.popup(item, left - origin - menu.roomLeft, item.height + Look.menuGap - menu.roomTop);
    }
    // Closes the menu that is open, if one is: at once, or fading as a menu does.
    function shut(atOnce) {
        const item = bar.openItem;
        if (item) {
            bar.openItem = null;
            item.menu.swift = atOnce;
            item.menu.dismiss();
        }
    }
    // The menu of `item` has started to go: for a press outside it, Escape, or an entry
    // chosen. A menu the bar has already put away for another says so after the other
    // has opened, and is let be.
    function closed(item) {
        if (bar.openItem === item) {
            bar.openItem = null;
            bar.lastShut = item;
            bar.lastShutAt = Date.now();
        }
    }

    // The app's menu titles the bar shows. They follow the app's (appMenu.titles), but not
    // at once: when they change while one of their menus is open (the app quit, or another
    // came in front), the menu is shut first and the titles change a moment later, once it
    // has gone. Taken away together with an open menu, the menu went while the window was
    // still laying it out, and the shell crashed.
    property var titlesShown: appMenu.titles
    readonly property var titlesWanted: appMenu.titles
    onTitlesWantedChanged: {
        if (bar.openItem && bar.openItem.menu) {
            bar.shut(true);
            retitle.restart();
        } else {
            retitle.stop();
            bar.titlesShown = bar.titlesWanted;
        }
    }
    Timer {
        id: retitle
        interval: Look.menuFadeTime + 100
        onTriggered: bar.titlesShown = bar.titlesWanted
    }

    // Puts what the app has in its menu `parent` into `menu`: the app in front's, or that
    // of `owner` (an AppMenu: another app's status icon's). The entries are made with the
    // menu as their parent: made with none, they belong to the JavaScript engine, which can
    // collect them while the menu still shows them, and the shell crashed when it did.
    function fill(menu, parent, owner) {
        const from = owner ?? appMenu;
        while (menu.count > 0) {
            menu.removeItem(menu.itemAt(0));
        }
        const entries = from.entries(parent);
        menu.hasCheckColumn = entries.some(entry => entry.checkable || entry.checked);
        menu.perRowSymbols = true;
        for (const entry of entries) {
            if (entry.separator) {
                menu.addItem(separator.createObject(menu));
                continue;
            }
            const made = entry.submenu
                ? submenu.createObject(menu, { title: entry.label, enabled: entry.enabled, entryId: entry.id, owner: from })
                : choice.createObject(menu, {
                      text: entry.label,
                      enabled: entry.enabled,
                      checkable: entry.checkable,
                      checked: entry.checked,
                      shortcut: entry.shortcut,
                      entryId: entry.id,
                      owner: from,
                  });
            // A ticked entry has its tick where a symbol would be, and no symbol.
            if (!entry.checkable) {
                made.icon.source = bar.symbolFor(entry.label, entry.icon);
            }
            if (entry.submenu) {
                menu.addMenu(made);
            } else {
                menu.addItem(made);
            }
        }
    }

    // The symbol the design puts on an entry, by what the entry says (in WaveOS's own apps,
    // in KDE's and in others alike), as the design's apps have them: New, Open, Close, Save,
    // Print, Undo, Redo, Cut, Copy, Paste, Select All, Find, the zooms, Full Screen,
    // Minimize, Help and the like. An entry WaveOS gives no symbol keeps the icon its app
    // gives it, if any; most have none.
    readonly property var menuSymbols: ({
        "new": "menu-new", "new document": "menu-new", "new file": "menu-new", "new window": "menu-new",
        "new tab": "menu-tabs", "new folder": "files",
        "open": "menu-open", "open file": "menu-open", "open folder": "menu-open",
        "close": "menu-close", "close window": "menu-close", "close tab": "menu-close", "close all": "menu-close",
        "save": "menu-save", "save as": "menu-save", "save all": "menu-save", "duplicate": "menu-duplicate",
        "print": "menu-print", "share": "share", "export": "share", "export as pdf": "share",
        "undo": "menu-undo", "redo": "menu-redo",
        "cut": "menu-cut", "copy": "menu-copy", "paste": "menu-paste", "paste and match style": "menu-paste",
        "delete": "menu-delete", "move to trash": "menu-delete", "select all": "menu-selectall",
        "find": "magnifier", "search": "magnifier", "find and replace": "magnifier",
        "zoom in": "zoom-in", "bigger": "zoom-in", "zoom out": "zoom-out", "smaller": "zoom-out",
        "actual size": "zoom-actual", "reset zoom": "zoom-actual",
        "enter full screen": "menu-fullscreen", "exit full screen": "menu-fullscreen", "full screen mode": "menu-fullscreen",
        "minimize": "menu-minimize", "minimise": "menu-minimize", "zoom": "menu-zoom",
        "reload": "restart", "refresh": "restart", "reload page": "restart",
        "settings": "menu-settings", "preferences": "menu-settings",
        "rename": "menu-rename", "get info": "menu-info",
        "show sidebar": "sidebar", "hide sidebar": "sidebar",
        "spelling and grammar": "menu-spelling", "substitutions": "menu-substitutions",
        "help": "menu-help", "handbook": "menu-help",
    })
    function symbolFor(label, iconName) {
        const plain = label.replace(/(…|\.\.\.)$/, "").trim().toLowerCase();
        let name = bar.menuSymbols[plain];
        if (!name) {
            name = plain.startsWith("about ") ? "menu-info"
                 : plain.startsWith("quit") ? "menu-quit"
                 : plain.startsWith("configure ") ? "menu-settings"
                 : plain.endsWith(" help") || plain.endsWith(" handbook") ? "menu-help"
                 : "";
        }
        if (name) {
            return "qrc:/symbols/" + name + ".svg";
        }
        return iconName && iconName.length > 0 ? "image://icon/" + iconName : "";
    }

    // An app's Help menu, as on WaveOS: its first row a search field that finds the app's
    // menu entries by name, then what the app has in it. What is found shows under the
    // field, and choosing it does what the entry does.
    property var helpMenu: null
    property var helpRow: null
    // Every entry of the app's other menus: [{id, label, shortcut, enabled}].
    property var helpIndex: []
    property var helpFound: []

    // The app's menu named as the app is, if its first menu is that: shown under the app's
    // name (the app item), not along the bar.
    function ownMenu() {
        const first = appMenu.titles.length > 0 ? appMenu.titles[0] : null;
        return first && windows.appName.length > 0 && first.label === windows.appName ? first : null;
    }

    function fillHelp(menu, parent, helpId) {
        bar.fill(menu, parent);
        bar.helpFound = [];
        bar.helpIndex = bar.menuEntries(helpId);
        const row = helpSearch.createObject(menu);
        row.searched.connect(text => bar.searchHelp(text));
        row.accepted.connect(() => {
            const first = bar.helpFound.find(item => item.entryId !== undefined && item.enabled);
            if (first) {
                first.triggered();
            }
        });
        menu.insertItem(0, row);
        bar.helpMenu = menu;
        bar.helpRow = row;
    }
    // The entries of all of the app's menus but `skipped` (the Help menu itself), through
    // their further menus.
    function menuEntries(skipped) {
        const found = [];
        const walk = id => {
            for (const entry of appMenu.entries(id)) {
                if (entry.separator) {
                    continue;
                }
                if (entry.submenu) {
                    walk(entry.id);
                } else if (entry.label.length > 0) {
                    found.push(entry);
                }
            }
        };
        for (const title of appMenu.titles) {
            if (title.id !== skipped) {
                walk(title.id);
            }
        }
        return found;
    }
    // Shows under the field the entries whose names have `text` in them.
    function searchHelp(text) {
        const menu = bar.helpMenu;
        if (!menu) {
            return;
        }
        for (const item of bar.helpFound) {
            menu.removeItem(item);
        }
        const found = [];
        const wanted = text.trim().toLowerCase();
        if (wanted.length > 0) {
            // An entry in two menus (Files's New Files Window, in File and Window) is
            // found once.
            const matches = bar.helpIndex.filter((entry, i, all) => entry.label.toLowerCase().indexOf(wanted) >= 0
                                                 && all.findIndex(other => other.label === entry.label) === i)
                                         .slice(0, Look.helpSearchMost);
            found.push(helpHeader.createObject(menu, { text: matches.length > 0 ? "Menu Items" : "No Results" }));
            for (const entry of matches) {
                found.push(choice.createObject(menu, {
                    text: entry.label,
                    enabled: entry.enabled,
                    shortcut: entry.shortcut,
                    entryId: entry.id,
                }));
            }
            found.push(separator.createObject(menu));
        }
        found.forEach((item, i) => menu.insertItem(1 + i, item));
        bar.helpFound = found;
        if (bar.helpRow) {
            bar.helpRow.focusField();
        }
    }

    Component {
        id: helpSearch
        HelpSearch {}
    }
    Component {
        id: helpHeader
        DropMenuHeader {}
    }
    Component {
        id: separator
        DropMenuSeparator {}
    }
    Component {
        id: choice
        DropMenuItem {
            // The menus it is from: the app in front's, or a status icon's.
            property var owner: appMenu
            onTriggered: owner.choose(entryId)
        }
    }
    Component {
        id: submenu
        DropMenu {
            property int entryId: -1
            property var owner: appMenu
            onAboutToShow: bar.fill(this, entryId, owner)
        }
    }

    // The pointer anywhere on the bar, or on the strip while it is away, brings it
    // down; leaving it puts it away again a moment later.
    HoverHandler {
        id: barPointer
        onHoveredChanged: {
            if (hovered) {
                bar.showBar();
            } else if (!bar.openItem) {
                bar.hideBarSoon();
            }
        }
    }

    // Black behind the bar while a window fills the screen under it, as nothing of the
    // wallpaper shows there then.
    Rectangle {
        width: bar.width
        height: Look.barHeight
        y: -bar.lift
        visible: windows.windowFillsScreen
        color: "black"
    }
    // The bar's own fill, over the blurred wallpaper.
    Rectangle {
        width: bar.width
        height: Look.barHeight
        y: -bar.lift
        visible: bar.showsBackground && !windows.windowFillsScreen
        color: D.Tokens.dark ? Look.barFillDark : Look.barFillLight
    }

    // Everything on the bar. While it is white it has a soft shadow under it, so that
    // it can be read where the wallpaper is not dark.
    Item {
        id: face
        width: bar.width
        height: Look.barHeight
        y: -bar.lift
        layer.enabled: !Look.barOnBright
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(Look.barShadow.r, Look.barShadow.g, Look.barShadow.b, 1)
            shadowOpacity: Look.barShadow.a
            shadowBlur: 1
            blurMax: 2 * Look.barShadowBlur
            shadowVerticalOffset: Look.barShadowOffset
        }

        Row {
            id: start
            x: Look.barEdgePadding
            height: parent.height

            // The system's own menu.
            BarItem {
                id: systemItem
                readonly property D.Menu menu: systemMenu
                outset: Look.barCapsuleOutset
                rise: Look.barTextRise
                open: bar.openItem === systemItem
                onPressed: bar.press(systemItem, systemMenu)
                onEntered: bar.point(systemItem, systemMenu)

                WaveOSMark {
                    width: Look.markSize
                    height: Look.markSize
                    line: Look.markLine
                    color: Look.barText
                }

                DropMenu {
                    id: systemMenu
                    leastWidth: Look.systemMenuWidth
                    onAboutToHide: bar.closed(systemItem)

                    // As the design's system menu: a symbol on every entry, the updates in
                    // badges, the files opened lately, Force Quit, and the account's full
                    // name on Log Out. As on WaveOS, a release of the system itself is
                    // System Settings' badge ("1 update", opening Software Update), and the
                    // apps' updates the Store lists on its Updates page are the Store's
                    // ("3 updates", StoreUpdates).
                    DropMenuItem { text: "About WaveOS"; icon.source: "qrc:/symbols/menu-about.svg"; onTriggered: machine.openSettings("About") }
                    DropMenuSeparator {}
                    DropMenuItem {
                        text: "System Settings…"
                        icon.source: "qrc:/symbols/menu-settings.svg"
                        badge: updates.available ? "1 update" : ""
                        onTriggered: machine.openSettings(updates.available ? "Software Update" : "")
                    }
                    DropMenuItem {
                        text: "Store…"
                        icon.source: "qrc:/symbols/menu-store.svg"
                        badge: storeUpdates.count === 1 ? "1 update"
                             : storeUpdates.count > 1 ? storeUpdates.count + " updates" : ""
                        onTriggered: machine.openStore()
                    }
                    DropMenuSeparator {}
                    DropMenu {
                        id: recentMenu
                        title: "Recent Items"
                        icon.source: "qrc:/symbols/menu-recent.svg"
                        DropMenuHeader { text: "Documents" }
                        Instantiator {
                            // As many as Settings > Menu Bar's "Recent documents, applications,
                            // and servers" says.
                            model: files.recents.slice(0, shellPrefs.revision >= 0 ? Number(shellPrefs.read("MenuBar", "RecentItems", 10)) : 10)
                            delegate: DropMenuItem {
                                required property var modelData
                                text: modelData.name
                                onTriggered: files.open(modelData.path)
                            }
                            onObjectAdded: (index, object) => recentMenu.insertItem(index + 1, object)
                            onObjectRemoved: (index, object) => recentMenu.removeItem(object)
                        }
                    }
                    DropMenuSeparator {}
                    // Always there, as on WaveOS: with an app in front it ends that app at
                    // once; with none it opens the Force Quit Applications window, which is
                    // what ⌃⌥⎋ opens, so the key is shown only then.
                    DropMenuItem {
                        text: windows.appName.length > 0 ? "Force Quit " + windows.appName : "Force Quit…"
                        icon.source: "qrc:/symbols/menu-forcequit.svg"
                        shortcut: windows.appName.length > 0 ? "" : "⌃⌥⎋"
                        onTriggered: {
                            if (windows.appName.length > 0) {
                                windows.forceQuit();
                            } else {
                                forceQuitWindow.openFor("");
                            }
                        }
                    }
                    DropMenuSeparator {}
                    DropMenuItem { text: "Sleep"; icon.source: "qrc:/symbols/menu-sleep.svg"; onTriggered: machine.sleep() }
                    DropMenuItem { text: "Restart…"; icon.source: "qrc:/symbols/menu-restart.svg"; onTriggered: machine.restart() }
                    DropMenuItem { text: "Shut Down…"; icon.source: "qrc:/symbols/menu-shutdown.svg"; onTriggered: machine.shutDown() }
                    DropMenuSeparator {}
                    DropMenuItem { text: "Lock Screen"; icon.source: "qrc:/symbols/menu-lock.svg"; shortcut: "⌃⌥Q"; onTriggered: machine.lock() }
                    DropMenuItem { text: "Log Out " + machine.fullName + "…"; icon.source: "qrc:/symbols/menu-logout.svg"; shortcut: "⌃⇧Q"; onTriggered: machine.logOut() }
                }
            }

            // The app in use. Its name opens the menu of the app itself, as on WaveOS;
            // the desktop has none.
            BarItem {
                id: appItem
                readonly property D.Menu menu: appItemMenu
                readonly property bool app: windows.appName.length > 0
                outset: Look.barCapsuleOutset
                rise: Look.barTextRise
                open: bar.openItem === appItem
                onPressed: if (appItem.app) bar.press(appItem, appItemMenu)
                onEntered: if (appItem.app) bar.point(appItem, appItemMenu)

                // The menu under the app's name is the design's: About, Settings…, Services,
                // Hide, Hide Others, Show All and Quit, each with its symbol. What the app
                // has of these itself goes in their places, not twice: the entries of a first
                // menu named as the app (Calculator's About Calculator; that menu is then not
                // shown along the bar), or a KDE app's About and Configure entries from its
                // Help and Settings menus. Anything else in the app's own first menu comes
                // after Settings, as Calendar's Accounts… does.
                property int aboutId: -1
                property int settingsId: -1
                property string settingsShortcut: ""
                property var ownEntries: []
                property bool aboutWanted: false
                Timer {
                    id: aboutLater
                    interval: Look.menuFadeTime + 150
                    onTriggered: {
                        appItem.aboutWanted = false;
                        appItem.about();
                    }
                }
                // The app's entries were last looked through for this app and these menus.
                property string mergedFor: ""
                Connections {
                    target: appMenu
                    function onTitlesChanged() { appItem.mergedFor = ""; }
                }

                function prepare() {
                    const key = appMenu.service + appMenu.path + "|" + windows.appName;
                    if (key === appItem.mergedFor) {
                        return;
                    }
                    appItem.mergedFor = key;
                    for (const item of appItem.ownEntries) {
                        appItemMenu.removeItem(item);
                    }
                    appItem.aboutId = -1;
                    appItem.settingsId = -1;
                    appItem.settingsShortcut = "";
                    const name = windows.appName.toLowerCase();
                    const own = bar.ownMenu();
                    const extra = [];
                    const plain = label => label.replace(/(…|\.\.\.)$/, "").trim().toLowerCase();
                    const isSettings = label => /^(settings|preferences)\b/i.test(label) || plain(label) === "configure " + name;
                    if (own) {
                        for (const entry of appMenu.entries(own.id)) {
                            if (entry.separator) {
                                extra.push(entry);
                            } else if (plain(entry.label).startsWith("about ") && appItem.aboutId < 0) {
                                appItem.aboutId = entry.id;
                            } else if (isSettings(entry.label) && appItem.settingsId < 0) {
                                appItem.settingsId = entry.id;
                                appItem.settingsShortcut = entry.shortcut;
                            } else if (!/^(hide|quit|show all|services)\b/i.test(entry.label)) {
                                extra.push(entry);
                            }
                        }
                    } else if (appMenu.titles.length > 0) {
                        // A KDE app's About <App> (not About KDE or Qt) and Configure <App>…
                        // (not KDE's own Configure Keyboard Shortcuts…, Toolbars… and the
                        // like, nor Konsole's Configure or Rename Tab…: the app's own is
                        // "Configure" and one word), from anywhere in its menus. The app is matched by what its
                        // entries say, not by the name on the bar: WaveOS shows some apps under
                        // names of its own (Konsole is Terminal), and the app still says Konsole.
                        const kdeOwn = /^configure (keyboard shortcuts|shortcuts|toolbars|notifications|language|desktop|default)/;
                        for (const entry of bar.menuEntries(-1)) {
                            const label = plain(entry.label);
                            if (appItem.aboutId < 0 && label.startsWith("about ") && !/^about (kde|qt)$/.test(label)) {
                                appItem.aboutId = entry.id;
                            } else if (appItem.settingsId < 0 && (isSettings(entry.label)
                                       || (/^configure \S+$/.test(label) && !kdeOwn.test(label)))) {
                                appItem.settingsId = entry.id;
                                appItem.settingsShortcut = entry.shortcut;
                            }
                        }
                    }
                    // The app's other entries, with no line first, last or twice over.
                    while (extra.length > 0 && extra[0].separator) {
                        extra.shift();
                    }
                    while (extra.length > 0 && extra[extra.length - 1].separator) {
                        extra.pop();
                    }
                    const added = [];
                    for (const entry of extra) {
                        if (entry.separator) {
                            added.push(separator.createObject(appItemMenu));
                            continue;
                        }
                        const made = choice.createObject(appItemMenu, {
                            text: entry.label,
                            enabled: entry.enabled,
                            shortcut: entry.shortcut,
                            entryId: entry.id,
                        });
                        made.icon.source = bar.symbolFor(entry.label, entry.icon);
                        added.push(made);
                    }
                    // After Settings… (the third entry), with a line between the two when
                    // the app has settings, as Calendar's Add Account… is.
                    if (added.length > 0 && appItem.settingsId >= 0) {
                        added.unshift(separator.createObject(appItemMenu));
                    }
                    added.forEach((item, i) => appItemMenu.insertItem(3 + i, item));
                    appItem.ownEntries = added;
                }
                // About: the app's own, or the shell's for an app with none.
                function about() {
                    if (appItem.aboutId >= 0) {
                        appMenu.choose(appItem.aboutId);
                        return;
                    }
                    const about = frontWindow.about(windows.appEntry);
                    if (!about.name) {
                        about.name = windows.appName;
                        about.icon = "";
                        about.version = "";
                    }
                    if (!bar.aboutDialog) {
                        bar.aboutDialog = aboutDialogMaker.createObject(null);
                    }
                    bar.aboutDialog.tell(about);
                }

                Text {
                    text: appItem.app ? windows.appName : Look.desktopName
                    color: Look.barText
                    font.pixelSize: Look.barTextSize
                    font.weight: Look.barAppWeight
                    textFormat: Text.PlainText
                }

                DropMenu {
                    id: appItemMenu
                    perRowSymbols: true
                    onAboutToHide: bar.closed(appItem)
                    // The About box comes once the menu has gone: a window opened while the
                    // menu still holds the pointer is made the menu's, and goes with it. Even
                    // when the menu says it has closed, its window is still the one that holds
                    // the pointer for a moment (seen in the VM: the box came up and went at
                    // once), so the box waits a little longer.
                    onClosed: if (appItem.aboutWanted) aboutLater.restart()

                    // The key hints are WaveOS's, with ⌃ for ⌘.
                    DropMenuItem {
                        text: "About " + windows.appName
                        icon.source: "qrc:/symbols/menu-info.svg"
                        onTriggered: appItem.aboutWanted = true
                    }
                    DropMenuSeparator {}
                    DropMenuItem {
                        present: appItem.settingsId >= 0
                        text: "Settings…"
                        icon.source: "qrc:/symbols/menu-settings.svg"
                        shortcut: appItem.settingsShortcut.length > 0 ? appItem.settingsShortcut : "⌃,"
                        onTriggered: appMenu.choose(appItem.settingsId)
                    }
                    // (The app's other entries go in here: prepare.)
                    DropMenuSeparator {
                        present: appItem.settingsId >= 0 || appItem.ownEntries.length > 0
                    }
                    // WaveOS's Services: WaveOS has none to offer, and says so when none
                    // applies.
                    DropMenu {
                        title: "Services"
                        icon.source: "qrc:/symbols/menu-services.svg"
                        DropMenuItem { text: "No Services Apply"; enabled: false }
                    }
                    DropMenuSeparator {}
                    DropMenuItem {
                        text: "Hide " + windows.appName
                        icon.source: "qrc:/symbols/menu-hide.svg"
                        shortcut: "⌃H"
                        onTriggered: windows.hide()
                    }
                    DropMenuItem {
                        text: "Hide Others"
                        icon.source: "qrc:/symbols/menu-hideothers.svg"
                        shortcut: "⌥⌃H"
                        onTriggered: windows.hideOthers()
                    }
                    DropMenuItem {
                        text: "Show All"
                        icon.source: "qrc:/symbols/menu-showall.svg"
                        enabled: windows.hiddenCount > 0
                        onTriggered: windows.showAll()
                    }
                    DropMenuSeparator {}
                    DropMenuItem {
                        text: "Quit " + windows.appName
                        icon.source: "qrc:/symbols/menu-quit.svg"
                        shortcut: "⌃Q"
                        onTriggered: windows.quit()
                    }
                }
            }

            // Its menus.
            Repeater {
                model: bar.titlesShown

                BarItem {
                    id: title
                    required property var modelData
                    required property int index
                    readonly property D.Menu menu: titleMenu
                    // The last menu, Help, has the search field (fillHelp).
                    readonly property bool help: title.modelData.label === "Help" && title.index === bar.titlesShown.length - 1
                    // The app's own menu goes under its name (bar.ownMenu), not here.
                    visible: !(title.index === 0 && title.modelData.label === windows.appName)
                    outset: Look.barCapsuleOutset
                    rise: Look.barTextRise
                    open: bar.openItem === title
                    onPressed: bar.press(title, titleMenu)
                    onEntered: bar.point(title, titleMenu)
                    function prepare() {
                        if (title.help) {
                            bar.fillHelp(titleMenu, title.modelData.id, title.modelData.id);
                        } else {
                            bar.fill(titleMenu, title.modelData.id);
                        }
                    }

                    Text {
                        text: title.modelData.label
                        color: Look.barText
                        font.pixelSize: Look.barTextSize
                        font.weight: Look.barTextWeight
                        font.letterSpacing: Look.barTextSpacing
                        textFormat: Text.PlainText
                    }

                    DropMenu {
                        id: titleMenu
                        onAboutToHide: bar.closed(title)
                        // The search field takes the keys as soon as Help opens, as on WaveOS.
                        onOpened: if (title.help && bar.helpRow) bar.helpRow.focusField()
                        onClosed: if (bar.helpMenu === titleMenu) {
                            bar.helpMenu = null;
                            bar.helpRow = null;
                            bar.helpFound = [];
                        }
                    }
                }
            }
        }

        // The status signs, in WaveOS's order: what belongs to the machine first, then
        // Search, Control Center, and the clock at the very end.
        Row {
            anchors.right: parent.right
            anchors.rightMargin: Look.barEndPadding
            height: parent.height
            spacing: Look.statusSpacing

            // While the screen is being recorded, WaveOS's stop button: a square in a ring.
            // Pressed, the recording ends and is saved (Screenshot.cpp).
            BarItem {
                visible: screenshot.recording
                padding: Look.statusPadding
                onPressed: screenshot.stopRecording()

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 1.5
                        border.color: Look.barText
                        antialiasing: true
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        radius: 1
                        color: Look.barText
                        antialiasing: true
                    }
                }
            }
            // Other apps' status icons (StatusNotifier), first, left of WaveOS's own, as
            // WaveOS puts third-party menu bar extras. An icon in one colour is drawn in the
            // bar's, as a template image is; one in colour as it is. A press opens the
            // app's menu for it as one of the bar's own menus (or, with no menu, tells the
            // app it was pressed); the middle button and the wheel are the app's to use.
            Repeater {
                model: statusNotifier.items

                BarItem {
                    id: trayItem
                    required property var modelData
                    readonly property D.Menu menu: trayMenu
                    readonly property bool hasMenu: trayItem.modelData.menuPath.length > 0
                    padding: Look.statusPadding
                    takesOtherButtons: true
                    open: bar.openItem === trayItem
                    // Where it is on the screen, for the app.
                    function spot() {
                        const at = trayItem.mapToGlobal(trayItem.width / 2, trayItem.height);
                        return Qt.point(Math.round(at.x), Math.round(at.y));
                    }
                    function prepare() {
                        bar.trayOwner = trayItem;
                        trayMenuSource.service = trayItem.modelData.service;
                        trayMenuSource.path = trayItem.modelData.menuPath;
                        bar.fill(trayMenu, 0, trayMenuSource);
                    }
                    onPressed: {
                        controlCenter.close();
                        notificationCenter.close();
                        if (trayItem.hasMenu) {
                            bar.press(trayItem, trayMenu);
                        } else {
                            bar.shut(true);
                            const at = trayItem.spot();
                            statusNotifier.activate(trayItem.modelData.key, at.x, at.y);
                        }
                    }
                    onEntered: if (trayItem.hasMenu) bar.point(trayItem, trayMenu)
                    onOtherPressed: button => {
                        const at = trayItem.spot();
                        if (button === Qt.MiddleButton) {
                            statusNotifier.secondaryActivate(trayItem.modelData.key, at.x, at.y);
                        } else if (trayItem.hasMenu) {
                            controlCenter.close();
                            notificationCenter.close();
                            bar.press(trayItem, trayMenu);
                        } else {
                            statusNotifier.contextMenu(trayItem.modelData.key, at.x, at.y);
                        }
                    }

                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Look.trayIconSize
                        height: Look.trayIconSize
                        sourceSize: Qt.size(2 * Look.trayIconSize, 2 * Look.trayIconSize)
                        fillMode: Image.PreserveAspectFit
                        cache: false
                        source: "image://tray/" + trayItem.modelData.key + "/" + Look.barText.toString().replace("#", "")
                                + "/" + trayItem.modelData.revision
                    }
                    WheelHandler {
                        onWheel: event => statusNotifier.scroll(trayItem.modelData.key,
                                                                event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x,
                                                                event.angleDelta.y === 0)
                    }

                }
            }
            // The input menu, as WaveOS shows it once there is more than one input
            // source: the short name of the layout typed with, and a menu to switch.
            BarItem {
                id: inputItem
                readonly property D.Menu menu: inputMenu
                visible: inputSources.sources.length > 1
                padding: Look.statusPadding
                rise: Look.barTextRise
                open: bar.openItem === inputItem
                onPressed: {
                    controlCenter.close();
                    notificationCenter.close();
                    bar.press(inputItem, inputMenu);
                }
                onEntered: bar.point(inputItem, inputMenu)

                Text {
                    text: (inputSources.sources[inputSources.current] ?? { label: "" }).label
                    color: Look.barText
                    font.pixelSize: Look.statusTextSize
                    font.weight: Look.barTextWeight
                    font.letterSpacing: Look.barTextSpacing
                }

                DropMenu {
                    id: inputMenu
                    hasCheckColumn: true
                    onAboutToHide: bar.closed(inputItem)

                    Instantiator {
                        model: inputSources.sources
                        delegate: DropMenuItem {
                            required property var modelData
                            required property int index
                            text: modelData.name
                            checkable: true
                            checked: index === inputSources.current
                            onTriggered: inputSources.select(index)
                        }
                        onObjectAdded: (index, object) => inputMenu.insertItem(index, object)
                        onObjectRemoved: (index, object) => inputMenu.removeItem(object)
                    }
                    DropMenuSeparator {}
                    DropMenuItem {
                        text: "Keyboard Settings…"
                        onTriggered: machine.openSettings("Keyboard")
                    }
                }
            }
            // The network: its sign says how the machine is connected, and its menu has
            // the Wi-Fi networks to join. Sound lives in Control Center, not here.
            StatusIcon {
                id: networkItem
                readonly property D.Menu menu: networkMenu
                // Settings > Menu Bar's Wi-Fi: the network's item, unless left out there.
                visible: shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "WiFi", true)
                // The shell's own signs for a cable and for Wi-Fi, by what the network
                // says its sign is; a hotspot keeps the icon set's.
                readonly property string kind: network.icon
                shape: kind.indexOf("hotspot") >= 0 ? "" : kind.indexOf("wired") >= 0 ? "wired" : "wifi"
                icon: kind
                bars: kind.indexOf("excellent") >= 0 ? 3 : kind.indexOf("good") >= 0 ? 2
                    : kind.indexOf("signal-ok") >= 0 || kind.indexOf("weak") >= 0 ? 1 : 0
                off: kind.indexOf("offline") >= 0 || kind.indexOf("disabled") >= 0
                open: bar.openItem === networkItem
                onPressed: {
                    controlCenter.close();
                    notificationCenter.close();
                    bar.press(networkItem, networkMenu);
                }
                onEntered: bar.point(networkItem, networkMenu)

                NetworkMenu {
                    id: networkMenu
                    onAboutToHide: bar.closed(networkItem)
                    onPasswordWanted: name => bar.askPassword(name)
                    onOtherWanted: bar.askOtherNetwork()
                }
            }
            // The battery, with how full it is in figures before it if that is asked for.
            // Its menu says what the machine runs on and has the energy modes.
            BarItem {
                id: batteryItem
                readonly property D.Menu menu: batteryMenu
                visible: battery.present && shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "Battery", true)
                padding: Look.statusPadding
                spacing: 4
                open: bar.openItem === batteryItem
                onPressed: {
                    controlCenter.close();
                    notificationCenter.close();
                    bar.press(batteryItem, batteryMenu);
                }
                onEntered: bar.point(batteryItem, batteryMenu)

                BatteryMenu {
                    id: batteryMenu
                    onAboutToHide: bar.closed(batteryItem)
                }

                Text {
                    visible: battery.showPercent
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -Look.barTextRise
                    text: battery.percent + "%"
                    color: Look.barText
                    font.pixelSize: Look.barTextSize
                    font.weight: Look.barTextWeight
                    font.letterSpacing: Look.barTextSpacing
                }
                Sign {
                    anchors.verticalCenter: parent.verticalCenter
                    shape: "battery"
                    level: battery.percent / 100
                    ink: Look.barText
                }
            }
            // Search: a magnifying glass, unless Settings > Menu Bar leaves it out.
            StatusIcon {
                visible: shellPrefs.revision >= 0 && shellPrefs.read("MenuBar", "Search", true)
                shape: "search"
                open: search.open
                onPressed: {
                    controlCenter.close();
                    notificationCenter.close();
                    bar.shut(true);
                    search.open = !search.open;
                }
            }
            // Do Not Disturb is on: a moon, as the design shows while a Focus is on. Its menu
            // is a small Focus menu: Do Not Disturb, ticked, to turn it off, and the
            // notifications' settings.
            BarItem {
                id: focusItem
                readonly property D.Menu menu: focusMenu
                // Settings > Menu Bar: Focus shown while it is on (as WaveOS's "Show When
                // Active"), always, or not at all.
                readonly property string showing: shellPrefs.revision >= 0 ? shellPrefs.read("MenuBar", "Focus", "active") : "active"
                visible: showing === "always" || (showing === "active" && notifications.doNotDisturb)
                padding: Look.statusPadding
                open: bar.openItem === focusItem
                onPressed: {
                    controlCenter.close();
                    notificationCenter.close();
                    bar.press(focusItem, focusMenu);
                }
                onEntered: bar.point(focusItem, focusMenu)

                D.SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Look.focusMoonSize
                    source: "qrc:/symbols/focus.svg"
                    color: Look.barText
                }

                DropMenu {
                    id: focusMenu
                    hasCheckColumn: true
                    onAboutToHide: bar.closed(focusItem)

                    DropMenuItem {
                        text: "Do Not Disturb"
                        checked: notifications.doNotDisturb
                        onTriggered: notifications.doNotDisturb = !notifications.doNotDisturb
                    }
                    DropMenuSeparator {}
                    DropMenuItem {
                        text: "Focus Settings…"
                        onTriggered: machine.openSettings("Notifications")
                    }
                }
            }
            // Control Center: two switches, as on WaveOS.
            StatusIcon {
                shape: "toggles"
                open: controlCenter.shown
                onPressed: {
                    notificationCenter.close();
                    bar.shut(true);
                    controlCenter.toggle();
                }
            }
            // The date and time, which open Notification Center. Unlike the status signs
            // while their menus are open, it is not lit while Notification Center is:
            // measured on the design, the bar round the clock is the bare bar, no capsule.
            BarItem {
                padding: Look.statusPadding
                rise: Look.barTextRise
                onPressed: {
                    controlCenter.close();
                    bar.shut(true);
                    notificationCenter.toggle();
                }

                // The date, the time and AM or PM apart, for the gaps between them that
                // WaveOS has (Look.clockDateGap, clockHalfGap).
                ClockText {
                    id: clockDate
                    visible: text.length > 0
                }
                Item {
                    visible: clockDate.visible
                    width: Look.clockDateGap
                    height: 1
                }
                ClockText {
                    id: clock
                    function tell() {
                        const now = new Date();
                        clockDate.text = Look.clockDateFormat ? Qt.formatDate(now, Look.clockDateFormat) : "";
                        text = Look.clockTime(now, Look.clockSeconds);
                        clockHalf.text = Look.clockShowsHalf ? Qt.formatTime(now, "AP") : "";
                    }
                    Component.onCompleted: tell()
                    Connections {
                        target: shellPrefs
                        function onChanged() {
                            clock.tell();
                        }
                    }
                }
                Item {
                    visible: clockHalf.text.length > 0
                    width: Look.clockHalfGap
                    height: 1
                }
                ClockText {
                    id: clockHalf
                    visible: text.length > 0
                }
                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: clock.tell()
                }
            }
        }
    }
}
