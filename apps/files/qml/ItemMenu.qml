pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSFiles

// What a right click shows (and the toolbar's action button): for the items selected,
// Open, Open With, Move to Trash, Get Info, Rename, Duplicate, Make Alias, Copy and Tags,
// as Files's; in the trash Put Back and Delete Immediately; on the folder's background,
// New Folder, Get Info, Paste and Sort By.
FilesMenu {
    id: menu

    required property FileBrowser browser
    // The model the click was in, and the row clicked (-1 for the background).
    property FolderModel model: null
    property int row: -1
    property bool onBackground: false

    // What is known of the selection when the menu opens.
    property int selCount: 0
    property bool inTrash: false
    property bool inVirtual: false
    property bool allFolders: false
    property bool oneFolder: false
    property string firstName: ""
    property string firstMime: ""
    property var apps: []

    // Works out what applies, before the menu opens: its window is made at the height it
    // has then.
    function prepare() {
        inTrash = model ? model.isTrash : false;
        inVirtual = model ? model.isVirtual : false;
        selCount = onBackground || !model ? 0 : model.selectionCount;
        let folders = 0;
        let first = -1;
        if (model && !onBackground) {
            for (let r = 0; r < model.count; ++r) {
                if (!model.isSelected(r))
                    continue;
                if (first < 0)
                    first = r;
                if (model.isDirAt(r))
                    folders++;
            }
        }
        allFolders = selCount > 0 && folders === selCount;
        oneFolder = selCount === 1 && folders === 1;
        const item = first >= 0 ? model.itemAt(first) : ({});
        firstName = item.name || "";
        firstMime = item.mimeType || "";
        apps = selCount > 0 && !allFolders && firstMime ? FileOps.appsFor(firstMime)
             : oneFolder ? FileOps.appsFor("inode/directory") : [];
        // The submenus' rows: left out where they do not apply.
        for (let i = 0; i < menu.count; ++i) {
            const entry = menu.itemAt(i);
            if (entry && entry.subMenu && entry.shown !== undefined)
                entry.shown = entry.subMenu === sortMenu ? !onItems : (onItems && !inTrash);
        }
    }

    readonly property bool onItems: !onBackground && selCount > 0
    readonly property string countText: selCount === 1 ? "“" + firstName + "”" : selCount + " Items"

    // ---- On items ----
    FilesMenuItem {
        shown: menu.onItems && !menu.inTrash
        text: "Open"
        onTriggered: menu.browser.openSelection(false)
    }
    FilesMenu {
        id: openWith
        title: "Open With"

        Instantiator {
            model: menu.apps
            onObjectAdded: (index, object) => openWith.insertItem(index, object)
            onObjectRemoved: (index, object) => openWith.removeItem(object)
            delegate: FilesMenuItem {
                required property var modelData
                text: modelData.name + (modelData.isDefault ? " (default)" : "")
                onTriggered: FileOps.openWith(menu.browser.selectedUrls(), modelData.id)
            }
        }
        FilesMenuSeparator {}
        FilesMenuItem {
            text: "Other…"
            onTriggered: FileOps.chooseApp(menu.browser.selectedUrls())
        }
    }
    FilesMenuSeparator { shown: menu.onItems && !menu.inTrash }
    FilesMenuItem {
        shown: menu.onItems && menu.inTrash
        text: "Put Back"
        onTriggered: menu.browser.putBack()
    }
    FilesMenuItem {
        shown: menu.onItems && !menu.inTrash
        text: "Move to Trash"
        onTriggered: menu.browser.moveToTrash()
    }
    FilesMenuItem {
        shown: menu.onItems && menu.inTrash
        text: "Delete Immediately…"
        onTriggered: menu.browser.deleteImmediately()
    }
    FilesMenuSeparator { shown: menu.onItems }
    FilesMenuItem {
        shown: menu.onItems
        text: "Get Info"
        onTriggered: menu.browser.getInfo()
    }
    FilesMenuItem {
        shown: menu.onItems && menu.selCount === 1 && !menu.inTrash && !menu.inVirtual
        text: "Rename"
        onTriggered: menu.browser.startRename()
    }
    FilesMenuItem {
        shown: menu.onItems && !menu.inTrash && !menu.inVirtual
        text: "Duplicate"
        onTriggered: menu.browser.duplicate()
    }
    FilesMenuItem {
        shown: menu.onItems && !menu.inTrash && !menu.inVirtual
        text: "Make Alias"
        onTriggered: menu.browser.makeAlias()
    }
    FilesMenuSeparator { shown: menu.onItems }
    FilesMenuItem {
        shown: menu.onItems
        text: "Copy " + menu.countText
        onTriggered: menu.browser.copy()
    }
    FilesMenuItem {
        shown: menu.onItems && menu.oneFolder && FileOps.canPaste && !menu.inTrash
        text: "Paste Into Folder"
        onTriggered: {
            menu.browser.expectArrival = false;
            FileOps.paste(menu.browser.selectedUrls()[0]);
        }
    }
    FilesMenuSeparator { shown: menu.onItems && !menu.inTrash }
    TagMenu {
        title: "Tags"
        host: menu.browser
    }
    FilesMenuItem {
        shown: menu.onItems && menu.oneFolder && !menu.inTrash
        text: "New Terminal at Folder"
        onTriggered: FileOps.openTerminal(menu.browser.selectedUrls()[0])
    }

    // ---- On the background ----
    FilesMenuItem {
        shown: !menu.onItems && !menu.inTrash && !menu.inVirtual
        text: "New Folder"
        enabled: menu.browser.folderWritable
        onTriggered: menu.browser.newFolder()
    }
    FilesMenuItem {
        shown: !menu.onItems && menu.inTrash
        text: "Empty Trash"
        enabled: !FileOps.trashEmpty
        onTriggered: menu.browser.emptyTrash()
    }
    FilesMenuSeparator { shown: !menu.onItems }
    FilesMenuItem {
        shown: !menu.onItems
        text: "Get Info"
        onTriggered: menu.browser.getInfo()
    }
    FilesMenuSeparator { shown: !menu.onItems && !menu.inTrash && !menu.inVirtual }
    FilesMenuItem {
        shown: !menu.onItems && !menu.inTrash && !menu.inVirtual
        text: FileOps.clipboardCount > 1 ? "Paste " + FileOps.clipboardCount + " Items" : "Paste Item"
        enabled: FileOps.canPaste && menu.browser.folderWritable
        onTriggered: menu.browser.paste()
    }
    FilesMenuSeparator { shown: !menu.onItems }
    FilesMenu {
        id: sortMenu
        title: "Sort By"
        FilesMenuItem { text: "Name"; checkable: true; checked: menu.browser.sortColumn === 0; onTriggered: menu.browser.sortBy(0) }
        FilesMenuItem { text: "Kind"; checkable: true; checked: menu.browser.sortColumn === 3; onTriggered: menu.browser.sortBy(3) }
        FilesMenuItem { text: "Date Modified"; checkable: true; checked: menu.browser.sortColumn === 1; onTriggered: menu.browser.sortBy(1) }
        FilesMenuItem { text: "Size"; checkable: true; checked: menu.browser.sortColumn === 2; onTriggered: menu.browser.sortBy(2) }
    }
    FilesMenuItem {
        shown: !menu.onItems
        text: menu.browser.showHidden ? "Hide Hidden Files" : "Show Hidden Files"
        shortcut: "⌃⇧."
        onTriggered: menu.browser.toggleHidden()
    }
    FilesMenuItem {
        shown: !menu.onItems && !menu.inTrash && !menu.inVirtual
        text: "New Terminal at Folder"
        onTriggered: FileOps.openTerminal(menu.browser.currentUrl)
    }
}
