pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSPasswords

// The Passwords window: the design system's sidebar at the left with the
// categories as tiles (All, Codes, Wi-Fi, Security, Deleted), the list of the category
// chosen in the middle under its name and count, with Sort and Add, and the entry chosen
// at the right on grey cards, under Edit and the search field. Until the account's password
// is given it shows only that it is locked (LockedView). The window draws its own frame,
// with the kit's corners and shadow.
//
// Passkeys are left out: nothing on WaveOS makes them, so the tile would only ever say 0;
// so are Shared Groups and the Share button, which belong to a sync service WaveOS does not have.
Window {
    id: window

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Passwords"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // ---- what is shown ---------------------------------------------------------------

    // The category chosen: all, codes, wifi, security, deleted.
    property string category: "all"
    // The entry (its keyring path) or network (its NetworkManager path) chosen.
    property string chosen: ""
    property bool editing: false
    readonly property bool sidebarShown: prefs.sidebarShown
    readonly property string searchText: search.text.trim().toLowerCase()

    readonly property var live: Keyring.entries.filter(e => e.deleted === 0)
    readonly property var counts: ({
        all: live.length,
        codes: live.filter(e => e.code !== "").length,
        wifi: Keyring.networks.length,
        security: live.filter(e => e.weak || e.reused).length,
        deleted: Keyring.entries.filter(e => e.deleted > 0).length
    })
    readonly property var categoryNames: ({ all: "All", codes: "Codes", wifi: "Wi-Fi", security: "Security", deleted: "Deleted" })

    function matches(item) {
        if (searchText === "")
            return true;
        const fields = [item.title, item.website, item.user, item.ssid, item.notes];
        return fields.some(f => f && f.toLowerCase().indexOf(searchText) >= 0);
    }
    function sortKey(e) {
        switch (prefs.sortBy) {
        case "website": return (e.website || e.title || "").toLowerCase();
        case "created": return e.created;
        case "modified": return e.modified;
        }
        return (e.title || e.ssid || "").toLowerCase();
    }
    readonly property var shown: {
        let list;
        switch (category) {
        case "codes": list = live.filter(e => e.code !== ""); break;
        case "wifi": list = Keyring.networks.slice(); break;
        case "security": list = live.filter(e => e.weak || e.reused); break;
        case "deleted": list = Keyring.entries.filter(e => e.deleted > 0); break;
        default: list = live.slice();
        }
        list = list.filter(window.matches);
        const by = category === "wifi" ? "title" : prefs.sortBy;
        list.sort((a, b) => {
            const x = window.sortKey(a), y = window.sortKey(b);
            const order = typeof x === "string" ? x.localeCompare(y) : x - y;
            return prefs.ascending ? order : -order;
        });
        return list;
    }
    readonly property var current: {
        const list = category === "wifi" ? Keyring.networks : Keyring.entries;
        for (let i = 0; i < list.length; ++i) {
            if (list[i].path === chosen)
                return list[i];
        }
        return null;
    }

    function choose(category) {
        editing = false;
        window.category = category;
        chosen = shown.length > 0 ? shown[0].path : "";
    }
    // The first entry of the list, when the one chosen is not in it.
    onShownChanged: {
        if (!shown.some(e => e.path === chosen) && !editing)
            chosen = shown.length > 0 ? shown[0].path : "";
    }
    function addEntry() {
        if (!Keyring.unlocked)
            return;
        sheet.openNew();
    }
    function editEntry() {
        if (current && category !== "wifi" && current.deleted === 0)
            editing = true;
    }
    function deleteEntry() {
        if (!current || category === "wifi")
            return;
        if (current.deleted > 0) {
            eraseAlert.open();
        } else {
            deleteAlert.open();
        }
    }
    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function lock() {
        editing = false;
        sheet.close();
        Keyring.lock();
    }
    function importPasswords() {
        if (!Keyring.unlocked)
            return;
        const file = Keyring.chooseImportFile();
        if (file === "")
            return;
        const count = Keyring.importCsv(file);
        notice.title = count < 0 ? "The passwords couldn't be imported." : count === 1 ? "1 password was imported." : count + " passwords were imported.";
        notice.message = count < 0 ? "The file isn't a CSV file of passwords with a Password column." : "";
        notice.open();
    }
    function exportPasswords() {
        if (Keyring.unlocked)
            exportAlert.open();
    }

    Settings {
        id: prefs
        property bool sidebarShown: true
        // title, website, created, modified.
        property string sortBy: "title"
        property bool ascending: true
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    Connections {
        target: door
        function onRaiseRequested() {
            window.show();
            window.raise();
            window.requestActivate();
        }
    }

    // Unused for a while (the window not in front), Passwords locks itself.
    Timer {
        interval: Look.lockAfter
        running: Keyring.unlocked && !window.active
        onTriggered: window.lock()
    }

    AppMenuBar {
        host: window
        prefs: prefs
    }
    Shortcut {
        sequences: [StandardKey.Quit]
        onActivated: Qt.quit()
    }
    Shortcut {
        sequences: [StandardKey.Close]
        onActivated: window.close()
    }
    Shortcut {
        sequences: [StandardKey.Find]
        onActivated: window.focusSearch()
    }

    // ---- the window's frame ----------------------------------------------------------

    readonly property var panel: Tokens.sidebarLooks.panel
    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    WindowShadow {
        window: window
        shown: window.visibility !== Window.Maximized && window.visibility !== Window.FullScreen
        radius: Tokens.windowRadius
        blur: Tokens.windowShadow[0].blur
        offset: Tokens.windowShadow[0].y
        strength: window.shadowColor.a
        edge: window.hairlineColor.a
    }

    Item {
        id: frame
        anchors.fill: parent

        readonly property real radius: window.visibility === Window.Maximized || window.visibility === Window.FullScreen ? 0 : Tokens.windowRadius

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
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            WindowBackground {
                anchors.fill: parent
                sidebar: window.sidebarShown && Keyring.unlocked ? sidebar : null
            }

            // The top of the window moves it, where nothing else is.
            WindowMover {
                width: parent.width
                height: Look.rowsTop - 8
            }

            Item {
                id: body
                anchors.fill: parent
                visible: Keyring.unlocked
                readonly property real listX: window.sidebarShown ? Look.sidebarRight : 0

                EntryList {
                    id: list
                    x: body.listX + (window.sidebarShown ? 0 : 80)
                    width: Look.listWidth - (window.sidebarShown ? 0 : 80)
                    height: parent.height
                    host: window
                    prefs: prefs
                }

                // The line between the list and the detail.
                Rectangle {
                    x: body.listX + Look.listWidth
                    width: 1
                    height: parent.height
                    color: Tokens.colors.separatorVibrant
                    opacity: Look.columnLine
                }

                Detail {
                    id: detail
                    x: body.listX + Look.listWidth + 1
                    width: parent.width - x
                    height: parent.height
                    host: window
                    entry: window.current
                    wifi: window.category === "wifi"
                }

                // Edit (Done while editing) and the search field, along the detail's top.
                Row {
                    id: detailBar
                    anchors.right: parent.right
                    anchors.rightMargin: Look.searchEnd
                    y: Look.barTop
                    spacing: Look.buttonGap

                    ToolbarButton {
                        controlSize: Design.Large
                        text: window.editing ? "Done" : "Edit"
                        visible: window.current !== null && window.category !== "wifi" && window.current.deleted === 0
                        onClicked: window.editing ? detail.commit() : window.editEntry()
                    }
                    SearchField {
                        id: search
                        toolbar: true
                        controlSize: Design.Large
                        width: Math.min(Look.searchWidth, detail.width - 80)
                        placeholderText: "Search"
                        // As macOS: Escape empties the field first, then leaves it.
                        Keys.onEscapePressed: {
                            if (search.text.length > 0)
                                search.clear();
                            else
                                search.focus = false;
                        }
                    }
                }
            }

            Sidebar {
                id: sidebar
                visible: window.sidebarShown && Keyring.unlocked
                width: Look.sidebarRight + window.panel.margin
                height: parent.height
                host: window
            }

            LockedView {
                anchors.fill: parent
                visible: !Keyring.unlocked
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }

            // Shows and hides the sidebar, at its top right, or after the window buttons
            // while it is hidden.
            // The design system's macOS sidebar toggle (SF Symbols' sidebar.left).
            SidebarToggle {
                style: GlassButton.Flat
                visible: Keyring.unlocked
                x: window.sidebarShown ? Look.sidebarButtonCentre - width / 2 : 80
                y: Look.controlsCentre - height / 2
                shown: prefs.sidebarShown
                shortcutText: "⌃⌥S"
                onToggleRequested: prefs.sidebarShown = !prefs.sidebarShown
            }
        }

        // The line just inside a dark window (none in Light).
        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    // Every edge and corner resizes the window.
    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    EntrySheet {
        id: sheet
        parent: content
        onSaved: path => {
            window.category = window.category === "deleted" || window.category === "wifi" ? "all" : window.category;
            window.chosen = path;
        }
    }

    // Deleting asks first; a deleted entry goes to Deleted for 30 days.
    Alert {
        id: deleteAlert
        parent: content
        title: window.current ? "Delete the password for “" + window.current.title + "”?" : ""
        message: "You can recover it from Deleted for 30 days."
        buttons: ["Delete", "Cancel"]
        defaultButton: 1
        destructiveButton: 0
        onButtonClicked: index => {
            if (index === 0 && window.current) {
                window.editing = false;
                Keyring.remove(window.current.path);
            }
        }
    }
    Alert {
        id: eraseAlert
        parent: content
        title: window.current ? "Delete “" + window.current.title + "” for good?" : ""
        message: "It will be taken out of your saved passwords. This can't be undone."
        buttons: ["Delete", "Cancel"]
        defaultButton: 1
        destructiveButton: 0
        onButtonClicked: index => {
            if (index === 0 && window.current)
                Keyring.erase(window.current.path);
        }
    }
    Alert {
        id: exportAlert
        parent: content
        title: "Are you sure you want to export your saved passwords?"
        message: "Your passwords will be exported to a file that is not encrypted. Anyone who can read the file will be able to see them."
        buttons: ["Export Passwords…", "Cancel"]
        defaultButton: 1
        layout: Alert.Stacked
        onButtonClicked: index => {
            if (index !== 0)
                return;
            const file = Keyring.chooseExportFile();
            if (file === "")
                return;
            const count = Keyring.exportCsv(file);
            notice.title = count < 0 ? "The passwords couldn't be exported." : count === 1 ? "1 password was exported." : count + " passwords were exported.";
            notice.message = "";
            notice.open();
        }
    }
    Alert {
        id: notice
        parent: content
        buttons: ["OK"]
    }
}
