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
    readonly property string hideMode: shellPrefs.revision >= 0 ? D.ShellSettings.menuMode(
        shellPrefs.read("MenuBar", D.ShellSettings.menuHideKey, ""),
        shellPrefs.read("MenuBar", "AutoHide", false)) : "never"
    readonly property bool autoHide: D.ShellSettings.hidesMenu(hideMode, windows.appFullScreen)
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
        onPlaceChanged: {
            // An outstanding request for the previous window will never complete.
            if (bar.openItem && bar.openItem !== bar.trayOwner && bar.openItem.prepare)
                bar.shut(true);
        }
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
    // Keyboard and D-Bus entry points bypass the status button.
    Connections {
        target: search
        function onOpenChanged() {
            if (search.open) {
                controlCenter.close();
                notificationCenter.close();
            }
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
    property int menuRequest: 0
    function open(item, menu) {
        if (bar.openItem === item) {
            return;
        }
        bar.shut(true);
        notificationCenter.close();
        bar.openItem = item;
        // Filled first, so that how wide it is is known.
        const request = ++bar.menuRequest;
        const ready = () => {
            if (request === bar.menuRequest && item && bar.openItem === item)
                bar.showPrepared(item, menu);
        };
        if (item.prepare)
            item.prepare(ready);
        else
            ready();
    }
    function showPrepared(item, menu) {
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
    function fill(menu, entries, from) {
        while (menu.count > 0) {
            menu.removeItem(menu.itemAt(0));
        }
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

    function fillHelp(menu, entries, helpId) {
        bar.fill(menu, entries, appMenu);
        bar.helpFound = [];
        bar.helpQuery = "";
        bar.helpIndex = [];
        bar.helpMenu = menu;
        bar.menuEntries(helpId, entries => {
            if (bar.helpMenu === menu) {
                bar.helpIndex = entries;
                if (bar.helpQuery) bar.searchHelp(bar.helpQuery);
            }
        });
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
    function menuEntries(skipped, done) {
        const request = bar.menuRequest;
        const visited = new Set();
        function walk(list, finish) {
            const groups = list.map(() => []);
            let remaining = list.length;
            if (!remaining) { finish([]); return; }
            const complete = (index, values) => {
                groups[index] = values;
                if (--remaining === 0) finish([].concat(...groups));
            };
            list.forEach((entry, index) => {
                if (entry.separator || !entry.submenu || visited.has(entry.id)) {
                    complete(index, !entry.separator && !entry.submenu && entry.label ? [entry] : []);
                    return;
                }
                visited.add(entry.id);
                appMenu.requestEntries(entry.id, children => {
                    if (request === bar.menuRequest && bar.openItem)
                        walk(children, values => complete(index, values));
                });
            });
        }
        walk(appMenu.titles.filter(t => t.id !== skipped).map(t => ({id: t.id, submenu: true})), done);
    }
    property string helpQuery: ""
    function searchHelp(text) {
        bar.helpQuery = text;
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
            property int requestId: 0
            onAboutToShow: {
                const menu = this;
                const request = ++requestId;
                const source = owner;
                source.requestEntries(entryId, entries => {
                    if (menu && request === menu.requestId) bar.fill(menu, entries, source);
                });
            }
            onAboutToHide: ++requestId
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

        ApplicationMenus {
            owner: bar
            windowTracker: windows
            menuSource: appMenu
            itemFactory: choice
            separatorFactory: separator
            forceQuitDialog: forceQuitWindow
            aboutFactory: aboutDialogMaker
        }

        StatusItems {
            owner: bar
            menuForTray: trayMenu
            traySource: trayMenuSource
            controls: controlCenter
            notificationsPanel: notificationCenter
        }
    }
}
