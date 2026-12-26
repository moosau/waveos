pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSReminders

// Reminders' window: the smart lists (Today, Scheduled, All, Flagged,
// Completed) as coloured tiles with their counts, and the user's lists under My Lists, in
// the sidebar's glass; the list chosen at the right, its name in its colour, each reminder
// with the circle that marks it done, its notes, its date, its flag and its priority, and
// an inspector for the rest. The lists are task lists in Evolution Data Server, on this
// computer or on a CalDAV account, whose server they are kept in step with.
Window {
    id: window

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Reminders"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    Settings {
        id: prefs
        property string current: "today"
        property bool showCompleted: false
        property bool sidebarShown: true
    }

    PimSources {
        id: lists
        kind: "tasks"
    }
    PimCalendar {
        id: store
        kind: "tasks"
    }

    // What is shown: a smart list's name or a list's uid.
    readonly property string current: prefs.current
    readonly property bool smart: ["today", "scheduled", "all", "flagged", "completed"].indexOf(current) >= 0
    readonly property var currentList: smart ? null : lists.source(current)
    property string selectedUid: ""
    property var recentlyDone: ({})
    readonly property bool searching: search.text.trim().length > 0

    // Every reminder of every list, read again whenever anything changes.
    readonly property var reminders: {
        void store.revision;
        const found = store.tasks(lists.sources.map(s => s.uid));
        const byUid = {};
        for (const r of found)
            byUid[r.uid] = r;
        for (const r of found) {
            const list = lists.sources.find(s => s.uid === r.source);
            r.color = list && list.color ? list.color : "#007aff";
            r.listName = list ? list.name : "";
            // A subtask whose parent has gone is shown on its own.
            if (r.parent && !byUid[r.parent])
                r.parent = "";
            r.subtasks = 0;
        }
        for (const r of found) {
            if (r.parent)
                byUid[r.parent].subtasks++;
        }
        return found;
    }

    readonly property date todayEnd: new Date(new Date().getFullYear(), new Date().getMonth(), new Date().getDate() + 1)
    function dueToday(r) {
        return r.due && !isNaN(r.due.getTime()) && r.due < todayEnd;
    }
    function hasDate(r) {
        return !!r.due && !isNaN(r.due.getTime());
    }
    function inSmart(name, r) {
        switch (name) {
        case "today": return !r.completed && dueToday(r);
        case "scheduled": return !r.completed && hasDate(r);
        case "all": return !r.completed;
        case "flagged": return !r.completed && r.flagged;
        case "completed": return r.completed;
        }
        return false;
    }
    function count(name) {
        return reminders.filter(r => inSmart(name, r)).length;
    }
    function listCount(uid) {
        return reminders.filter(r => r.source === uid && !r.completed).length;
    }

    // The rows shown: headings and reminders, a reminder's subtasks under it.
    readonly property var rows: {
        const shown = r => (searching ? (r.title + " " + r.notes).toLowerCase().indexOf(search.text.trim().toLowerCase()) >= 0
                                      : smart ? inSmart(current, r) : r.source === current)
                           && (current === "completed" || searching || !r.completed || prefs.showCompleted || recentlyDone[r.uid]);
        const visible = reminders.filter(shown);
        const result = [];
        const add = (list, heading, color) => {
            if (heading && list.length > 0)
                result.push({ kind: "heading", title: heading, color: color });
            const tops = list.filter(r => !r.parent || !list.some(p => p.uid === r.parent));
            for (const r of tops) {
                result.push({ kind: "reminder", reminder: r, level: 0 });
                for (const child of list.filter(c => c.parent === r.uid))
                    result.push({ kind: "reminder", reminder: child, level: 1 });
            }
        };
        const byCreated = (a, b) => (a.created || 0) - (b.created || 0);
        const byDue = (a, b) => (a.due || 0) - (b.due || 0);
        if (searching || current === "all" || current === "completed" || current === "flagged") {
            // By list, each under its name in its colour.
            for (const list of lists.sources) {
                const mine = visible.filter(r => r.source === list.uid)
                                    .sort(current === "completed" ? (a, b) => (b.completedAt || 0) - (a.completedAt || 0) : byCreated);
                add(mine, list.name, list.color);
            }
        } else if (current === "scheduled") {
            // By day.
            const sorted = visible.slice().sort(byDue);
            const days = [];
            const dayOf = d => new Date(d.getFullYear(), d.getMonth(), d.getDate());
            for (const r of sorted) {
                const key = dayOf(r.due).getTime();
                if (days.indexOf(key) < 0)
                    days.push(key);
            }
            for (const key of days)
                add(sorted.filter(r => dayOf(r.due).getTime() === key), dayHeading(new Date(key)), "");
        } else if (current === "today") {
            add(visible.slice().sort(byDue), "", "");
        } else {
            add(visible.slice().sort(byCreated), "", "");
        }
        return result;
    }
    function dayHeading(date) {
        const today = new Date(todayEnd.getTime() - 86400000);
        const days = Math.round((date - new Date(today.getFullYear(), today.getMonth(), today.getDate())) / 86400000);
        if (days < 0)
            return "Past Due";
        if (days === 0)
            return "Today";
        if (days === 1)
            return "Tomorrow";
        // The month before the day where the computer writes it so.
        const format = Qt.locale().dateFormat(Locale.ShortFormat);
        return date.toLocaleDateString(Qt.locale(), format.indexOf("M") < format.indexOf("d") ? "dddd, MMMM d" : "dddd d MMMM");
    }

    readonly property string listTitle: searching ? "Results for “" + search.text.trim() + "”"
        : current === "today" ? "Today" : current === "scheduled" ? "Scheduled" : current === "all" ? "All"
        : current === "flagged" ? "Flagged" : current === "completed" ? "Completed" : currentList ? currentList.name : ""
    readonly property color listColor: searching ? Tokens.colors.labelsPrimary
        : current === "today" ? Look.today : current === "scheduled" ? Look.scheduled : current === "all" ? Tokens.colors.labelsPrimary
        : current === "flagged" ? Look.flagged : current === "completed" ? Look.completed
        : currentList && currentList.color ? currentList.color : Look.today
    readonly property int shownCount: rows.filter(r => r.kind === "reminder" && !r.reminder.completed).length
    readonly property int completedHere: smart ? 0 : reminders.filter(r => r.source === current && r.completed).length

    // ---- doing things --------------------------------------------------------------

    // Where a new reminder goes: the list shown, or (in a smart list) the default one.
    readonly property string newListUid: currentList && !currentList.readOnly ? currentList.uid : lists.defaultUid

    // A reminder asked for from outside, by --new or over D-Bus, at the foot of the list
    // shown, once there is a list to put it in.
    property bool pendingNew: false
    function newReminderFromOutside() {
        if (!newListUid) {
            pendingNew = true;
            return;
        }
        pendingNew = false;
        newReminder();
    }
    onNewListUidChanged: if (pendingNew) Qt.callLater(window.newReminderFromOutside)

    function choose(name) {
        prefs.current = name;
        search.text = "";
        selectedUid = "";
        newRowActive = false;
        newRowText = "";
    }
    // A new reminder, typed into a row at the foot of the list; in Today it is due today,
    // in Flagged flagged, as Reminders makes them there.
    function newReminder() {
        if (!newListUid) {
            failure.show("There's no list to add the reminder to.", "Make a list with File > New List.");
            return;
        }
        if (searching)
            search.text = "";
        if (current === "completed" || current === "all" || current === "scheduled")
            choose(newListUid);
        newRowActive = true;
        newRowParent = "";
        listView.positionViewAtEnd();
        newRowFocusRequested();
    }
    function addReminder(title, parentUid) {
        if (title.trim() === "")
            return "";
        const fields = { source: newListUid, uid: "", title: title.trim(), parent: parentUid || "" };
        if (current === "today") {
            fields.due = new Date(todayEnd.getTime() - 86400000);
            fields.dueAllDay = true;
        }
        if (current === "flagged")
            fields.flagged = true;
        const uid = store.saveTask(fields);
        if (uid === "")
            failure.show("The reminder couldn't be added.", store.error);
        return uid;
    }
    function update(reminder, fields) {
        if (store.saveTask(Object.assign({ source: reminder.source, uid: reminder.uid }, fields)) === "")
            failure.show("The reminder couldn't be changed.", store.error);
    }
    function toggleDone(reminder) {
        const done = !reminder.completed;
        if (done) {
            // It stays in view a moment, ticked, as in Reminders.
            const kept = Object.assign({}, recentlyDone);
            kept[reminder.uid] = true;
            recentlyDone = kept;
            forgetDone.restart();
        }
        if (!store.setTaskCompleted(reminder.source, reminder.uid, done))
            failure.show("The reminder couldn't be changed.", store.error);
    }
    Timer {
        id: forgetDone
        interval: 1600
        onTriggered: window.recentlyDone = ({})
    }
    function removeSelected() {
        const r = reminders.find(x => x.uid === selectedUid);
        if (!r)
            return;
        inspector.close();
        if (!store.removeTask(r.source, r.uid))
            failure.show("The reminder couldn't be deleted.", store.error);
        selectedUid = "";
    }
    function indent(by) {
        const r = reminders.find(x => x.uid === selectedUid);
        if (!r)
            return;
        if (by < 0) {
            update(r, { parent: "" });
            return;
        }
        // Under the reminder before it in the list, as Indent Reminder does.
        const tops = rows.filter(row => row.kind === "reminder" && row.level === 0 && row.reminder.source === r.source)
                         .map(row => row.reminder);
        const at = tops.findIndex(x => x.uid === r.uid);
        if (at > 0)
            update(r, { parent: tops[at - 1].uid });
    }
    function inspect(reminder, item) {
        selectedUid = reminder.uid;
        inspector.edit(reminder, item);
    }
    function refreshAll() {
        lists.refresh();
        store.refresh();
    }
    function clearCompleted() {
        for (const r of reminders.filter(x => x.source === current && x.completed))
            store.removeTask(r.source, r.uid);
    }

    Connections {
        target: door
        function onOpenRequested() {
            window.show();
            window.raise();
            window.requestActivate();
        }
        function onNewReminderRequested() {
            window.show();
            window.raise();
            window.requestActivate();
            Qt.callLater(window.newReminderFromOutside);
        }
    }
    Component.onCompleted: if (startNew) Qt.callLater(window.newReminderFromOutside)

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
        prefs: prefs
        lists: lists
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
        sequences: ["Delete"]
        enabled: window.selectedUid !== "" && !inspector.visible && !(window.activeFocusItem instanceof TextInput)
        onActivated: window.removeSelected()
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
                    height: 50
                }

                Text {
                    id: heading
                    x: Look.titleX
                    y: Look.titleCentre - height / 2
                    width: parent.width - x - countText.width - Look.listEnd - 12
                    elide: Text.ElideRight
                    text: window.listTitle
                    color: window.listColor
                    font.family: Tokens.displayFamily
                    font.pixelSize: Look.titleSize
                    font.letterSpacing: Look.titleSpacing
                    font.weight: Font.Bold
                }
                Text {
                    id: countText
                    x: parent.width - width - Look.listEnd
                    y: Look.titleCentre - height / 2
                    visible: !window.searching && window.current !== "completed"
                    text: window.shownCount
                    color: window.listColor
                    font.family: Tokens.displayFamily
                    font.pixelSize: Look.titleSize
                    font.letterSpacing: Look.titleSpacing
                    font.weight: Font.Medium
                }

                // "N Completed • Clear", and Show (or Hide) at the right.
                Item {
                    visible: !window.smart && !window.searching
                    x: Look.titleX
                    y: Look.completedLine - 9
                    width: parent.width - x - Look.listEnd
                    height: 18
                    Row {
                        spacing: 5
                        Text {
                            text: window.completedHere + " Completed"
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: 13
                        }
                        Text {
                            visible: window.completedHere > 0
                            text: "•"
                            color: Tokens.colors.labelsSecondary
                            font.pixelSize: 13
                        }
                        Text {
                            visible: window.completedHere > 0
                            text: "Clear"
                            color: Tokens.colors.accentLabel !== undefined ? Tokens.colors.accentLabel : Tokens.colors.accent
                            font.pixelSize: 13
                            MouseArea {
                                anchors.fill: parent
                                onClicked: clearAlert.open()
                            }
                        }
                    }
                    Text {
                        anchors.right: parent.right
                        text: prefs.showCompleted ? "Hide" : "Show"
                        color: Tokens.colors.accentLabel !== undefined ? Tokens.colors.accentLabel : Tokens.colors.accent
                        font.pixelSize: 13
                        MouseArea {
                            anchors.fill: parent
                            onClicked: prefs.showCompleted = !prefs.showCompleted
                        }
                    }
                    Rectangle {
                        y: Look.ruleY - Look.completedLine + 9
                        width: parent.width
                        height: 1
                        color: Look.hairline()
                    }
                }

                ListView {
                    id: listView
                    y: window.smart || window.searching ? 104 : Look.ruleY + 1
                    width: parent.width
                    height: parent.height - y
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: window.rows
                    delegate: Loader {
                        id: rowLoader
                        required property var modelData
                        width: ListView.view.width
                        sourceComponent: modelData.kind === "heading" ? headingRow : reminderRow
                        Component {
                            id: headingRow
                            Item {
                                height: 40
                                Text {
                                    x: Look.titleX
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 6
                                    text: rowLoader.modelData.title
                                    color: rowLoader.modelData.color || Tokens.colors.labelsPrimary
                                    font.pixelSize: 17
                                    font.weight: Font.Bold
                                }
                            }
                        }
                        Component {
                            id: reminderRow
                            ReminderRow {
                                host: window
                                reminder: rowLoader.modelData.reminder
                                level: rowLoader.modelData.level
                                selected: window.selectedUid === rowLoader.modelData.reminder.uid
                                // Under a list's heading its name is not said again.
                                showList: window.current === "today" || window.current === "scheduled"
                            }
                        }
                    }
                    footer: Item {
                        width: ListView.view.width
                        height: Math.max(80, listView.height / 2)
                        // The new reminder being typed. What it is, and that it is being
                        // typed, are the window's: the list makes its foot again whenever it
                        // reads the reminders again, and the foot takes them up.
                        Item {
                            id: newRow
                            visible: window.newRowActive
                            width: parent.width
                            height: Look.rowHeight
                            Rectangle {
                                x: Look.circleCentre - width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: Look.circle
                                height: Look.circle
                                radius: width / 2
                                color: "transparent"
                                border.width: 1.2
                                border.color: Tokens.colors.labelsTertiary
                            }
                            TextInput {
                                id: newTitle
                                x: Look.textX
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - 20
                                text: window.newRowText
                                color: Tokens.colors.labelsPrimary
                                selectionColor: Tokens.colors.accent
                                font.pixelSize: Look.reminderSize
                                onTextEdited: window.newRowText = text
                                Keys.onReturnPressed: window.commitNewRow(true)
                                Keys.onEnterPressed: window.commitNewRow(true)
                                Keys.onEscapePressed: {
                                    window.newRowText = "";
                                    window.newRowActive = false;
                                }
                                Component.onCompleted: if (window.newRowActive) focusLater.start()
                                Timer {
                                    id: focusLater
                                    interval: 30
                                    onTriggered: newTitle.forceActiveFocus()
                                }
                                Connections {
                                    target: window
                                    function onNewRowFocusRequested() {
                                        focusLater.start();
                                    }
                                }
                            }
                        }
                        // A click below the reminders starts a new one, as in Reminders.
                        MouseArea {
                            y: window.newRowActive ? newRow.height : 0
                            width: parent.width
                            height: parent.height - y
                            enabled: !window.searching && window.current !== "completed"
                            onClicked: {
                                window.selectedUid = "";
                                if (window.newRowActive)
                                    window.commitNewRow(false);
                                else
                                    window.newReminder();
                            }
                        }
                    }
                }

                Text {
                    visible: window.rows.length === 0 && !window.newRowActive
                    anchors.centerIn: listView
                    text: window.searching ? "No Results" : window.current === "completed" ? "No Completed Reminders" : "No Reminders"
                    color: Tokens.colors.labelsTertiary
                    font.pixelSize: 17
                }

                // Show Completed and New Reminder on glass, and Search.
                Row {
                    x: parent.width - width - Look.barEnd
                    y: Look.barCentre - height / 2
                    spacing: Look.barGap
                    Item {
                        width: 76
                        height: Look.glassButton
                        LiquidWave {
                            anchors.fill: parent
                            size: LiquidWave.Small
                            radius: height / 2
                        }
                        GlassButton {
                            x: 2
                            width: 36
                            height: 36
                            style: GlassButton.Flat
                            symbol: Look.sym("options")
                            checked: prefs.showCompleted
                            onClicked: optionsMenu.popup(this, 0, height + 4)
                        }
                        GlassButton {
                            x: 40
                            width: 36
                            height: 36
                            style: GlassButton.Flat
                            symbol: Look.sym("plus")
                            enabled: window.current !== "completed"
                            onClicked: window.newReminder()
                        }
                    }
                    Item {
                        id: searchBox
                        readonly property bool open: search.activeFocus || search.text.length > 0
                        width: open ? 200 : Look.glassButton
                        height: Look.glassButton
                        Behavior on width {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }
                        GlassButton {
                            anchors.fill: parent
                            visible: !searchBox.open
                            glyph: "magnifier"
                            onClicked: search.forceActiveFocus()
                        }
                        SearchField {
                            id: search
                            anchors.fill: parent
                            visible: searchBox.open
                            toolbar: true
                            controlSize: Design.Large
                            placeholderText: "Search"
                            // As macOS: Escape empties the field first, then closes it.
                            Keys.onEscapePressed: {
                                if (text.length > 0)
                                    clear();
                                else
                                    focus = false;
                            }
                        }
                    }
                }
            }

            Sidebar {
                id: sidebar
                visible: prefs.sidebarShown
                width: Look.sidebarRight + Tokens.sidebarLooks.panel.margin
                height: parent.height
                host: window
                lists: lists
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
    // The reminder being typed into the row at the foot of the list.
    property bool newRowActive: false
    property string newRowText: ""
    property string newRowParent: ""
    signal newRowFocusRequested()
    // The list read again takes the keyboard from the row being typed in: it is given back.
    onRowsChanged: if (newRowActive) Qt.callLater(newRowFocusRequested)
    function commitNewRow(again) {
        const typed = newRowText;
        newRowText = "";
        if (typed.trim() !== "")
            addReminder(typed, newRowParent);
        newRowActive = again && typed.trim() !== "";
        if (newRowActive)
            newRowFocusRequested();
    }

    ResizeEdges { anchors.fill: parent; thickness: Look.resizeEdge }

    Menu {
        id: optionsMenu
        popupType: T.Popup.Window
        MenuItem {
            text: "Show Completed"
            checkable: true
            checked: prefs.showCompleted
            onTriggered: prefs.showCompleted = !prefs.showCompleted
        }
    }

    Inspector {
        id: inspector
        host: window
        lists: lists
    }
    ListSheet {
        id: listSheet
        parent: content
        lists: lists
        host: window
    }
    property alias listSheet: listSheet
    property alias searchField: search
    property alias accountSheetItem: accountSheet

    AccountSheet {
        id: accountSheet
        parent: content
        calendars: lists
    }

    Alert {
        id: clearAlert
        parent: content
        title: "Are you sure you want to delete the completed reminders in this list?"
        buttons: ["Cancel", "Delete"]
        destructiveButton: 1
        defaultButton: 0
        onButtonClicked: index => {
            if (index === 1)
                window.clearCompleted();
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
