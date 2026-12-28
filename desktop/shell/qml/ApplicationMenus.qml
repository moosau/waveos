import QtQuick
import QtQuick.Effects
import WaveOS.Design as D
import WaveOSShell

Row {
    id: start
    required property var owner
    required property var windowTracker
    required property var menuSource
    required property var itemFactory
    required property var separatorFactory
    required property var forceQuitDialog
    required property var aboutFactory
    x: Look.barEdgePadding
    height: parent.height

    AboutMachine { id: aboutMachine }

    // The system's own menu.
    BarItem {
        id: systemItem
        readonly property D.Menu menu: systemMenu
        outset: Look.barCapsuleOutset
        rise: Look.barTextRise
        open: start.owner.openItem === systemItem
        onPressed: start.owner.press(systemItem, systemMenu)
        onEntered: start.owner.point(systemItem, systemMenu)

        WaveOSMark {
            width: Look.markSize
            height: Look.markSize
            line: Look.markLine
            color: Look.barText
        }

        DropMenu {
            id: systemMenu
            leastWidth: Look.systemMenuWidth
            onAboutToHide: start.owner.closed(systemItem)

            // As the design's system menu: a symbol on every entry, the updates in
            // badges, the files opened lately, Force Quit, and the account's full
            // name on Log Out. As on WaveOS, a release of the system itself is
            // System Settings' badge ("1 update", opening Software Update), and the
            // apps' updates the Store lists on its Updates page are the Store's
            // ("3 updates", StoreUpdates).
            DropMenuItem { text: "About WaveOS"; icon.source: "qrc:/symbols/menu-about.svg"; onTriggered: aboutMachine.open() }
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
                text: start.windowTracker.appName.length > 0 ? "Force Quit " + start.windowTracker.appName : "Force Quit…"
                icon.source: "qrc:/symbols/menu-forcequit.svg"
                shortcut: start.windowTracker.appName.length > 0 ? "" : "⌃⌥⎋"
                onTriggered: {
                    if (start.windowTracker.appName.length > 0) {
                        start.windowTracker.forceQuit();
                    } else {
                        start.forceQuitDialog.openFor("");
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
        readonly property bool app: start.windowTracker.appName.length > 0
        outset: Look.barCapsuleOutset
        rise: Look.barTextRise
        open: start.owner.openItem === appItem
        onPressed: if (appItem.app) start.owner.press(appItem, appItemMenu)
        onEntered: if (appItem.app) start.owner.point(appItem, appItemMenu)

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
            target: start.menuSource
            function onTitlesChanged() { appItem.mergedFor = ""; }
        }

        function prepare(ready) {
            const key = start.menuSource.service + start.menuSource.path + "|" + start.windowTracker.appName;
            if (key === appItem.mergedFor) {
                ready();
                return;
            }
            const request = start.owner.menuRequest;
            const own = start.owner.ownMenu();
            const complete = entries => {
                if (request !== start.owner.menuRequest || start.owner.openItem !== appItem) return;
                appItem.merge(key, own, entries);
                ready();
            };
            if (own) start.menuSource.requestEntries(own.id, complete);
            else start.owner.menuEntries(-1, complete);
        }
        function merge(key, own, entries) {
            appItem.mergedFor = key;
            for (const item of appItem.ownEntries) {
                appItemMenu.removeItem(item);
            }
            appItem.aboutId = -1;
            appItem.settingsId = -1;
            appItem.settingsShortcut = "";
            const name = start.windowTracker.appName.toLowerCase();
            const extra = [];
            const plain = label => label.replace(/(…|\.\.\.)$/, "").trim().toLowerCase();
            const isSettings = label => /^(settings|preferences)\b/i.test(label) || plain(label) === "configure " + name;
            if (own) {
                for (const entry of entries) {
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
            } else if (start.menuSource.titles.length > 0) {
                // A KDE app's About <App> (not About KDE or Qt) and Configure <App>…
                // (not KDE's own Configure Keyboard Shortcuts…, Toolbars… and the
                // like, nor Konsole's Configure or Rename Tab…: the app's own is
                // "Configure" and one word), from anywhere in its menus. The app is matched by what its
                // entries say, not by the name on the bar: WaveOS shows some apps under
                // names of its own (Konsole is Terminal), and the app still says Konsole.
                const kdeOwn = /^configure (keyboard shortcuts|shortcuts|toolbars|notifications|language|desktop|default)/;
                for (const entry of entries) {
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
                    added.push(start.separatorFactory.createObject(appItemMenu));
                    continue;
                }
                const made = start.itemFactory.createObject(appItemMenu, {
                    text: entry.label,
                    enabled: entry.enabled,
                    shortcut: entry.shortcut,
                    entryId: entry.id,
                });
                made.icon.source = start.owner.symbolFor(entry.label, entry.icon);
                added.push(made);
            }
            // After Settings… (the third entry), with a line between the two when
            // the app has settings, as Calendar's Add Account… is.
            if (added.length > 0 && appItem.settingsId >= 0) {
                added.unshift(start.separatorFactory.createObject(appItemMenu));
            }
            added.forEach((item, i) => appItemMenu.insertItem(3 + i, item));
            appItem.ownEntries = added;
        }
        // About: the app's own, or the shell's for an app with none.
        function about() {
            if (appItem.aboutId >= 0) {
                start.menuSource.choose(appItem.aboutId);
                return;
            }
            pendingName = start.windowTracker.appName;
            frontWindow.requestAbout(start.windowTracker.appEntry);
        }
        property string pendingName: ""
        Connections {
            target: frontWindow
            function onAboutReady(details) { appItem.showAbout(details); }
        }
        function showAbout(about) {
            if (!about.name) {
                about.name = appItem.pendingName;
                about.icon = "";
                about.version = "";
            }
            if (!start.owner.aboutDialog) {
                start.owner.aboutDialog = start.aboutFactory.createObject(null);
            }
            start.owner.aboutDialog.tell(about);
        }

        Text {
            text: appItem.app ? start.windowTracker.appName : Look.desktopName
            color: Look.barText
            font.pixelSize: Look.barTextSize
            font.weight: Look.barAppWeight
            textFormat: Text.PlainText
        }

        DropMenu {
            id: appItemMenu
            perRowSymbols: true
            onAboutToHide: start.owner.closed(appItem)
            // The About box comes once the menu has gone: a window opened while the
            // menu still holds the pointer is made the menu's, and goes with it. Even
            // when the menu says it has closed, its window is still the one that holds
            // the pointer for a moment (seen in the VM: the box came up and went at
            // once), so the box waits a little longer.
            onClosed: if (appItem.aboutWanted) aboutLater.restart()

            // The key hints are WaveOS's, with ⌃ for ⌘.
            DropMenuItem {
                text: "About " + start.windowTracker.appName
                icon.source: "qrc:/symbols/menu-info.svg"
                onTriggered: appItem.aboutWanted = true
            }
            DropMenuSeparator {}
            DropMenuItem {
                present: appItem.settingsId >= 0
                text: "Settings…"
                icon.source: "qrc:/symbols/menu-settings.svg"
                shortcut: appItem.settingsShortcut.length > 0 ? appItem.settingsShortcut : "⌃,"
                onTriggered: start.menuSource.choose(appItem.settingsId)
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
                text: "Hide " + start.windowTracker.appName
                icon.source: "qrc:/symbols/menu-hide.svg"
                shortcut: "⌃H"
                onTriggered: start.windowTracker.hide()
            }
            DropMenuItem {
                text: "Hide Others"
                icon.source: "qrc:/symbols/menu-hideothers.svg"
                shortcut: "⌥⌃H"
                onTriggered: start.windowTracker.hideOthers()
            }
            DropMenuItem {
                text: "Show All"
                icon.source: "qrc:/symbols/menu-showall.svg"
                enabled: start.windowTracker.hiddenCount > 0
                onTriggered: start.windowTracker.showAll()
            }
            DropMenuSeparator {}
            DropMenuItem {
                text: "Quit " + start.windowTracker.appName
                icon.source: "qrc:/symbols/menu-quit.svg"
                shortcut: "⌃Q"
                onTriggered: start.windowTracker.quit()
            }
        }
    }

    // Its menus.
    Repeater {
        model: start.owner.titlesShown

        BarItem {
            id: title
            required property var modelData
            required property int index
            readonly property D.Menu menu: titleMenu
            // The last menu, Help, has the search field (fillHelp).
            readonly property bool help: title.modelData.label === "Help" && title.index === start.owner.titlesShown.length - 1
            // The app's own menu goes under its name (start.owner.ownMenu), not here.
            visible: !(title.index === 0 && title.modelData.label === start.windowTracker.appName)
            outset: Look.barCapsuleOutset
            rise: Look.barTextRise
            open: start.owner.openItem === title
            onPressed: start.owner.press(title, titleMenu)
            onEntered: start.owner.point(title, titleMenu)
            function prepare(ready) {
                const request = start.owner.menuRequest;
                const id = title.modelData.id;
                start.menuSource.requestEntries(id, entries => {
                    if (request !== start.owner.menuRequest || start.owner.openItem !== title) return;
                    if (title.help) start.owner.fillHelp(titleMenu, entries, id);
                    else start.owner.fill(titleMenu, entries, start.menuSource);
                    ready();
                });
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
                onAboutToHide: start.owner.closed(title)
                // The search field takes the keys as soon as Help opens, as on WaveOS.
                onOpened: if (title.help && start.owner.helpRow) start.owner.helpRow.focusField()
                onClosed: if (start.owner.helpMenu === titleMenu) {
                    start.owner.helpMenu = null;
                    start.owner.helpRow = null;
                    start.owner.helpFound = [];
                }
            }
        }
    }
}
