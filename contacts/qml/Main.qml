pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Dialogs
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSContacts

// Contacts' window: All Contacts and each account (its All and its groups)
// in the sidebar's glass, the cards in a list beside it, and the card chosen at the right
// on a panel of its photo's colour, its photo and name large, its numbers, addresses and
// the rest in groups under them. Edit turns the card into fields; + makes a new one.
Window {
    id: window

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Contacts"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Settings {
        id: prefs
        property string scope: "all"
        property bool sidebarShown: true
        // Groups with no one in them yet, "<address book>|<name>".
        property var emptyGroups: []
    }

    PimSources {
        id: books
        kind: "contacts"
    }
    PimContacts {
        id: people
        sources: books.sources.map(s => s.uid)
    }

    property string selectedKey: ""
    property bool editing: false
    // The card being made or changed.
    property var draft: null
    readonly property var selected: people.contacts.find(c => c.key === selectedKey) || null

    // The groups of each address book: those its cards are in, and those made empty.
    function groupsOf(source) {
        const names = [];
        for (const c of people.contacts) {
            if (c.source !== source)
                continue;
            for (const g of c.groups) {
                if (names.indexOf(g) < 0)
                    names.push(g);
            }
        }
        for (const entry of prefs.emptyGroups) {
            const [book, name] = entry.split("|");
            if (book === source && names.indexOf(name) < 0)
                names.push(name);
        }
        return names.sort((a, b) => a.localeCompare(b));
    }

    // The cards the sidebar's choice and the search field leave.
    readonly property var shown: {
        const words = search.text.trim().toLowerCase();
        return people.contacts.filter(c => {
            if (prefs.scope.startsWith("book:") && c.source !== prefs.scope.slice(5))
                return false;
            if (prefs.scope.startsWith("group:")) {
                const [, book, name] = prefs.scope.split("|");
                if (c.source !== book || c.groups.indexOf(name) < 0)
                    return false;
            }
            if (words === "")
                return true;
            const haystack = [c.name, c.company, c.nickname, c.jobTitle, c.notes]
                .concat(c.phones.map(p => p.value), c.emails.map(e => e.value)).join(" ").toLowerCase();
            return words.split(/\s+/).every(w => haystack.indexOf(w) >= 0);
        });
    }
    // Where a new card goes: the address book chosen, or the default one.
    readonly property string newBook: {
        if (prefs.scope.startsWith("book:"))
            return prefs.scope.slice(5);
        if (prefs.scope.startsWith("group:"))
            return prefs.scope.split("|")[1];
        return books.defaultUid;
    }

    function refreshAll() {
        books.refresh();
        people.refresh();
    }
    function cardColor(photo) {
        return people.cardColor(photo);
    }
    function allContacts() {
        return people.contacts;
    }
    // A card's groups changed, and nothing else.
    function setGroups(c, groups) {
        const changed = JSON.parse(JSON.stringify(c));
        changed.birthday = c.birthday;
        changed.groups = groups;
        people.save(changed);
    }

    function initials(c) {
        if (!c)
            return "";
        if (c.isCompany || (!c.first && !c.last))
            return (c.company || c.name || "").charAt(0).toUpperCase();
        return ((c.first || "").charAt(0) + (c.last || "").charAt(0)).toUpperCase();
    }

    function newContact() {
        if (!newBook) {
            failure.show("There's no address book to add the card to.", "");
            return;
        }
        const group = prefs.scope.startsWith("group:") ? [prefs.scope.split("|")[2]] : [];
        draft = { source: newBook, uid: "", first: "", last: "", middle: "", prefix: "", suffix: "", nickname: "",
                  company: "", department: "", jobTitle: "", isCompany: false, photo: "", phones: [], emails: [],
                  urls: [], addresses: [], birthday: undefined, notes: "", groups: group };
        editing = true;
    }
    // A card asked for from outside, by --new or over D-Bus: made once the address book it
    // goes in has come from Evolution Data Server.
    property bool pendingNew: false
    function newContactFromOutside() {
        if (!newBook) {
            pendingNew = true;
            return;
        }
        pendingNew = false;
        newContact();
    }
    onNewBookChanged: if (pendingNew) Qt.callLater(window.newContactFromOutside)
    function edit() {
        if (!selected)
            return;
        draft = JSON.parse(JSON.stringify(selected));
        if (selected.birthday)
            draft.birthday = selected.birthday;
        editing = true;
    }
    function finishEditing(save) {
        if (save && draft) {
            const uid = people.save(draft);
            if (uid === "") {
                failure.show("The card couldn't be saved.", people.error);
                return;
            }
            selectedKey = draft.source + "|" + uid;
            // A group named in the card is no longer an empty one.
            prefs.emptyGroups = prefs.emptyGroups.filter(e => !draft.groups.some(g => e === draft.source + "|" + g));
        }
        editing = false;
        draft = null;
    }
    function removeSelected() {
        if (selected)
            deleteAlert.open();
    }
    function openWhat(what) {
        if (what.startsWith("contact:")) {
            const uid = what.slice(8);
            const found = people.contacts.find(c => c.uid === uid);
            if (found) {
                prefs.scope = "all";
                search.text = "";
                selectedKey = found.key;
            }
        } else if (what !== "") {
            const count = people.importFile(what, newBook);
            failure.show(count === 1 ? "1 card was added." : count + " cards were added.", "");
        }
        window.show();
        window.raise();
        window.requestActivate();
    }
    Component.onCompleted: {
        if (startWhat)
            Qt.callLater(window.openWhat, startWhat);
        if (startNew)
            Qt.callLater(window.newContactFromOutside);
    }
    Connections {
        target: door
        function onOpenRequested(what) {
            window.openWhat(what);
        }
        function onNewContactRequested() {
            window.show();
            window.raise();
            window.requestActivate();
            Qt.callLater(window.newContactFromOutside);
        }
    }
    // The first card is chosen when nothing is.
    onShownChanged: if (!editing && (!selected || shown.indexOf(selected) < 0) && shown.length > 0) selectedKey = shown[0].key

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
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
        sequences: ["Delete", "Backspace"]
        enabled: !window.editing && window.selected !== null && !(window.activeFocusItem instanceof TextInput)
        onActivated: window.removeSelected()
    }
    Shortcut {
        sequence: "Escape"
        enabled: window.editing
        onActivated: window.finishEditing(false)
    }

    // ---- the window's frame ----------------------------------------------------------

    readonly property color shadowColor: Tokens.windowShadow[0].color
    readonly property color hairlineColor: (Tokens.dark ? Tokens.shadowsDarkSecondary : Tokens.windowShadow)[1].color
    readonly property real sidebarWidth: prefs.sidebarShown ? Look.sidebarRight : 0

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
                sidebar: prefs.sidebarShown ? sidebar : null
            }

            Item {
                id: page
                x: window.sidebarWidth
                width: parent.width - x
                height: parent.height

                WindowMover {
                    width: parent.width
                    height: Look.cardTop
                }

                // The cards.
                ListView {
                    id: list
                    x: Look.listX
                    y: Look.listTop
                    width: Look.listWidth
                    height: parent.height - y - 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: window.shown
                    currentIndex: window.shown.findIndex(c => c.key === window.selectedKey)
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool current: window.selectedKey === modelData.key
                        readonly property string letter: (modelData.sortKey || "#").charAt(0).toUpperCase()
                        readonly property bool newLetter: index === 0 || (window.shown[index - 1].sortKey || "#").charAt(0).toUpperCase() !== letter
                        width: ListView.view.width
                        height: Look.contactRow + (newLetter && window.shown.length > 12 ? 22 : 0)
                        Text {
                            visible: row.newLetter && window.shown.length > 12
                            x: 10
                            y: 4
                            text: row.letter
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: 11
                            font.weight: Font.Bold
                        }
                        Item {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Look.contactRow
                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                visible: row.current
                                color: Tokens.colors.accent
                            }
                            Avatar {
                                x: Look.listAvatarCentre - width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: Look.listAvatar
                                height: Look.listAvatar
                                photo: row.modelData.photo
                                initials: window.initials(row.modelData)
                            }
                            Column {
                                x: Look.listTextX
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - 8
                                spacing: 2
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: row.modelData.name || "No Name"
                                    Accessible.role: Accessible.StaticText
                                    Accessible.name: text
                                    color: row.current ? "white" : Tokens.colors.labelsPrimary
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    visible: text !== ""
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: row.modelData.isCompany ? "" : row.modelData.company
                                    color: row.current ? Qt.rgba(1, 1, 1, 0.72) : Tokens.colors.labelsSecondary
                                    font.pixelSize: 11
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onPressed: mouse => {
                                    if (window.editing)
                                        window.finishEditing(true);
                                    window.selectedKey = row.modelData.key;
                                    // The keys go to the list (Delete deletes the card), not the search field.
                                    list.forceActiveFocus();
                                    if (mouse.button === Qt.RightButton)
                                        cardMenu.popup();
                                }
                                onDoubleClicked: window.edit()
                            }
                        }
                    }
                }
                Text {
                    visible: window.shown.length === 0
                    x: list.x + (list.width - width) / 2
                    y: list.y + 40
                    text: search.text !== "" ? "No Results" : "No Contacts"
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: 15
                }

                // The card, or its fields while it is edited.
                Item {
                    id: cardArea
                    x: list.x + list.width + Look.cardGap
                    y: Look.cardTop
                    width: parent.width - x - Look.cardEnd
                    height: parent.height - y - Look.cardEnd
                    ContactCard {
                        anchors.fill: parent
                        visible: !window.editing && window.selected !== null
                        host: window
                        contact: window.selected
                    }
                    CardEditor {
                        anchors.fill: parent
                        visible: window.editing && window.draft !== null
                        host: window
                        people: people
                    }
                    Text {
                        visible: !window.editing && window.selected === null
                        anchors.centerIn: parent
                        text: "No Card Selected"
                        color: Tokens.colors.labelsTertiary
                        font.pixelSize: 17
                    }
                }

                // Edit (or Done), New Contact and Search.
                Row {
                    x: parent.width - width - Look.barEnd
                    y: Look.controlsCentre - Look.glassButton / 2
                    spacing: Look.barGap
                    GlassButton {
                        width: window.editing ? 60 : Look.editWidth
                        height: Look.glassButton
                        text: window.editing ? "Done" : "Edit"
                        enabled: window.editing || window.selected !== null
                        onClicked: window.editing ? window.finishEditing(true) : window.edit()
                    }
                    GlassButton {
                        width: Look.glassButton
                        height: Look.glassButton
                        symbol: Look.sym("plus")
                        enabled: !window.editing
                        onClicked: window.newContact()
                    }
                    SearchField {
                        id: search
                        width: Look.searchWidth
                        height: Look.glassButton
                        toolbar: true
                        controlSize: Design.Large
                        placeholderText: "Search"
                        // As macOS: Escape empties the field first, then leaves it.
                        Keys.onEscapePressed: if (!search.clearFirst()) search.focus = false
                    }
                }
            }

            Sidebar {
                id: sidebar
                visible: prefs.sidebarShown
                width: Look.sidebarRight + Tokens.sidebarLooks.panel.margin
                height: parent.height
                host: window
                books: books
                prefs: prefs
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }
            // The design system's macOS sidebar toggle (SF Symbols' sidebar.left).
            SidebarToggle {
                x: prefs.sidebarShown ? Look.sidebarButtonCentre - width / 2 : 90
                y: Look.controlsCentre - height / 2
                width: 30
                height: 30
                style: GlassButton.Flat
                shown: prefs.sidebarShown
                showLabel: "Show Groups"
                hideLabel: "Hide Groups"
                shortcutText: "⌃⌥S"
                onToggleRequested: prefs.sidebarShown = !prefs.sidebarShown
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.windowRim
        }
    }

    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    // A card's menu: its groups, Export vCard, Delete.
    Menu {
        id: cardMenu
        popupType: T.Popup.Window
        MenuItem { text: "Edit Card"; onTriggered: window.edit() }
        MenuItem { text: "Export vCard…"; onTriggered: window.exportSelected() }
        MenuSeparator {}
        Repeater {
            model: window.selected ? window.groupsOf(window.selected.source) : []
            MenuItem {
                required property string modelData
                text: modelData
                checkable: true
                checked: window.selected !== null && window.selected.groups.indexOf(modelData) >= 0
                onTriggered: {
                    const c = JSON.parse(JSON.stringify(window.selected));
                    c.birthday = window.selected.birthday;
                    c.groups = c.groups.indexOf(modelData) >= 0 ? c.groups.filter(g => g !== modelData) : c.groups.concat([modelData]);
                    people.save(c);
                }
            }
        }
        MenuSeparator {}
        MenuItem { text: "Delete Card"; onTriggered: window.removeSelected() }
    }

    function exportSelected() {
        if (!selected)
            return;
        exportDialog.currentFolder = StandardPaths.writableLocation(StandardPaths.DocumentsLocation);
        exportDialog.selectedFile = exportDialog.currentFolder + "/" + (selected.name || "Contact") + ".vcf";
        exportDialog.keys = [selected.key];
        exportDialog.open();
    }
    function exportShown() {
        exportDialog.currentFolder = StandardPaths.writableLocation(StandardPaths.DocumentsLocation);
        exportDialog.selectedFile = exportDialog.currentFolder + "/Contacts.vcf";
        exportDialog.keys = shown.map(c => c.key);
        exportDialog.open();
    }
    function importCards() {
        importDialog.open();
    }
    function newGroup() {
        groupSheet.open();
        groupName.text = "";
        groupName.forceActiveFocus();
    }

    FileDialog {
        id: exportDialog
        property var keys: []
        title: "Export vCard"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "vcf"
        nameFilters: ["vCard (*.vcf)"]
        onAccepted: {
            if (!people.exportFile(keys, selectedFile.toString()))
                failure.show("The cards couldn't be exported.", "");
        }
    }
    FileDialog {
        id: importDialog
        title: "Import"
        fileMode: FileDialog.OpenFile
        nameFilters: ["vCard (*.vcf *.vcard)"]
        onAccepted: {
            const count = people.importFile(selectedFile.toString(), window.newBook);
            failure.show(count === 1 ? "1 card was added." : count + " cards were added.", "");
        }
    }

    Sheet {
        id: groupSheet
        parent: content
        function accept() {
            const name = groupName.text.trim();
            if (name !== "" && window.newBook) {
                prefs.emptyGroups = prefs.emptyGroups.concat([window.newBook + "|" + name]);
                prefs.scope = "group:|" + window.newBook + "|" + name;
            }
            close();
        }
        Column {
            width: 300
            spacing: 12
            Text {
                text: "New Group"
                color: Tokens.colors.labelsPrimary
                font.pixelSize: 13
                font.weight: Font.Bold
            }
            TextField {
                id: groupName
                width: parent.width
                placeholderText: "Name"
                Keys.onReturnPressed: groupSheet.accept()
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                PushButton { text: "Cancel"; onClicked: groupSheet.close() }
                PushButton { text: "Create"; style: PushButton.Preferred; onClicked: groupSheet.accept() }
            }
        }
    }

    AccountSheet {
        id: accountSheet
        parent: content
        calendars: books
    }
    property alias accountSheet: accountSheet
    property alias searchField: search

    Alert {
        id: deleteAlert
        parent: content
        title: "Are you sure you want to delete this card?"
        message: window.selected ? window.selected.name : ""
        buttons: ["Cancel", "Delete"]
        destructiveButton: 1
        defaultButton: 0
        onButtonClicked: index => {
            if (index === 1 && window.selected) {
                if (!people.remove(window.selected.source, window.selected.uid))
                    failure.show("The card couldn't be deleted.", people.error);
            }
        }
    }
    Alert {
        id: failure
        parent: content
        buttons: ["OK"]
        function show(what, why) {
            title = what;
            message = why || "";
            open();
        }
    }
}
