pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Templates as T
import QtCore
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// Calendar's window: the calendars in the sidebar's glass at the left (by
// account, each with its checkbox in its colour, and the month at the foot), New Event,
// Day/Week/Month/Year and Search on glass along the top, the month's name with the arrows
// and Today under them, and the days. An event is opened in an inspector beside it.
Window {
    id: window

    enum Mode { Day, Week, Month, Year }

    width: Look.windowWidth
    height: Look.windowHeight
    minimumWidth: Look.windowMinimumWidth
    minimumHeight: Look.windowMinimumHeight
    visible: true
    title: "Calendar"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // ---- what is shown -------------------------------------------------------------

    property date focusDate: Dates.startOfDay(new Date())
    property date today: Dates.startOfDay(new Date())
    readonly property int mode: prefs.mode
    // The event chosen (its key), the one its inspector is for.
    property string selectedKey: ""
    property var selectedEvent: null
    // The calendar chosen in the sidebar: where new events go.
    property string currentCalendar: ""
    readonly property int weekStart: Qt.locale().firstDayOfWeek % 7
    readonly property bool searching: search.text.length > 0

    Settings {
        id: prefs
        property int mode: Main.Week
        property bool sidebarShown: true
        property bool holidaysShown: true
        property string holidaysColor: "#34c759"
        property string lastCalendar: ""
    }

    PimSources {
        id: calendars
        kind: "calendar"
    }
    PimCalendar {
        id: store
        kind: "events"
    }
    Holidays {
        id: holidays
    }

    // The calendars whose events show: those ticked.
    readonly property var shown: calendars.sources.filter(s => s.selected).map(s => s.uid)
    readonly property var writable: calendars.sources.filter(s => !s.readOnly)
    readonly property string newEventCalendar: {
        const chosen = writable.find(s => s.uid === currentCalendar);
        if (chosen)
            return chosen.uid;
        const last = writable.find(s => s.uid === prefs.lastCalendar);
        return last ? last.uid : calendars.defaultUid;
    }

    function colorOf(uid) {
        if (uid === "holidays")
            return prefs.holidaysColor;
        const source = calendars.sources.find(s => s.uid === uid);
        return source && source.color ? source.color : "#007aff";
    }
    function sourceOf(uid) {
        return calendars.sources.find(s => s.uid === uid) || null;
    }

    // Every event touching the days from `from` to `to`, with its calendar's colour, the
    // holidays among them while their calendar is ticked.
    function eventsBetween(from, to) {
        void store.revision;
        void calendars.sources;
        let found = store.occurrences(from, to, window.shown);
        if (prefs.holidaysShown && holidays.available)
            found = found.concat(holidays.between(from, Dates.addDays(to, -1)));
        for (const each of found) {
            each.color = window.colorOf(each.source);
            const source = window.sourceOf(each.source);
            each.readOnly = each.source === "holidays" || !source || source.readOnly;
        }
        found.sort((a, b) => a.start - b.start || (b.end - b.start) - (a.end - a.start));
        return found;
    }

    // Search's events, each with its colour and the day it is listed under.
    function searchEvents(query) {
        void store.revision;
        const found = store.search(query, calendars.sources.map(s => s.uid));
        for (const each of found) {
            each.color = colorOf(each.source);
            each.dayText = Dates.longDay(each.start, Qt.locale()).toUpperCase();
        }
        return found;
    }

    // Every account's calendars, and what is in them, asked of their servers again.
    function refreshAll() {
        calendars.refresh();
        store.refresh();
    }

    // ---- moving about ----------------------------------------------------------------

    function setMode(m) {
        prefs.mode = m;
    }
    function goToday() {
        today = Dates.startOfDay(new Date());
        focusDate = today;
    }
    function step(direction) {
        switch (mode) {
        case Main.Day: focusDate = Dates.addDays(focusDate, direction); break;
        case Main.Week: focusDate = Dates.addDays(focusDate, 7 * direction); break;
        case Main.Month: focusDate = Dates.addMonths(focusDate, direction); break;
        case Main.Year: focusDate = Dates.addMonths(focusDate, 12 * direction); break;
        }
    }
    function showDay(date) {
        focusDate = Dates.startOfDay(date);
        setMode(Main.Day);
    }

    // ---- events --------------------------------------------------------------------

    function select(event) {
        selectedKey = event ? event.key : "";
        selectedEvent = event;
    }

    // Opens the inspector for an event, beside the item it is drawn as.
    function inspect(event, item) {
        select(event);
        inspector.edit(event, item);
    }

    // A new event, called New Event, made at once as Calendar makes it and opened to be
    // named: from `start` for an hour, or all day.
    function newEvent(start, allDay) {
        if (!newEventCalendar) {
            noCalendar.open();
            return;
        }
        let from = start;
        if (!from) {
            // The next whole hour of the day shown.
            const now = new Date();
            from = new Date(focusDate.getFullYear(), focusDate.getMonth(), focusDate.getDate(),
                            Math.min(23, now.getHours() + 1), 0);
        }
        const end = allDay ? Dates.addDays(Dates.startOfDay(from), 1) : new Date(from.getTime() + 3600000);
        const uid = store.saveEvent({ source: newEventCalendar, uid: "", title: "New Event", allDay: !!allDay,
                                      start: allDay ? Dates.startOfDay(from) : from, end: end, repeat: "", alarms: [] });
        if (uid === "")
            return;
        prefs.lastCalendar = newEventCalendar;
        if (mode === Main.Year)
            showDay(from);
        else if (from < viewStart() || from >= viewEnd())
            focusDate = Dates.startOfDay(from);
        // Opened once the view has drawn it.
        pendingOpen.uid = uid;
        pendingOpen.start = allDay ? Dates.startOfDay(from) : from;
        pendingOpen.restart();
    }
    // An event asked for from outside, by --new or over D-Bus: made once there is a calendar
    // to put it in, as File > New Event makes it.
    property bool pendingNew: false
    function newEventFromOutside() {
        if (!newEventCalendar) {
            pendingNew = true;
            return;
        }
        pendingNew = false;
        newEvent(null, mode === Main.Month);
    }
    onNewEventCalendarChanged: if (pendingNew) Qt.callLater(window.newEventFromOutside)
    // An event found by Search: its day shown, and it opened there.
    function reveal(uid, start) {
        if (mode === Main.Year)
            setMode(Main.Day);
        focusDate = Dates.startOfDay(start);
        pendingOpen.uid = uid;
        pendingOpen.start = start;
        pendingOpen.restart();
    }
    // Tried until the view has read the new event again and drawn it.
    Timer {
        id: pendingOpen
        property string uid
        property date start
        property int tries: 0
        interval: 100
        onTriggered: {
            const view = viewLoader.item;
            if (view && view.openEvent && view.openEvent(uid, start, true)) {
                tries = 0;
            } else if (++tries < 20) {
                restart();
            } else {
                tries = 0;
            }
        }
    }

    function viewStart() {
        switch (mode) {
        case Main.Day: return focusDate;
        case Main.Week: return Dates.startOfWeek(focusDate, weekStart);
        case Main.Month: return Dates.startOfWeek(new Date(focusDate.getFullYear(), focusDate.getMonth(), 1), weekStart);
        default: return new Date(focusDate.getFullYear(), 0, 1);
        }
    }
    function viewEnd() {
        switch (mode) {
        case Main.Day: return Dates.addDays(focusDate, 1);
        case Main.Week: return Dates.addDays(viewStart(), 7);
        case Main.Month: return Dates.addDays(viewStart(), 42);
        default: return new Date(focusDate.getFullYear() + 1, 0, 1);
        }
    }

    // A change to an event: asked first, for a repeating one, whether it is for this
    // occurrence or this and those after, as Calendar asks. `done` is told the uid.
    function change(event, fields, done) {
        const save = scope => {
            const changed = Object.assign({}, event, fields, { scope: scope, originalStart: event.start });
            const uid = store.saveEvent(changed);
            if (uid === "")
                failure.show("The event couldn't be changed.", store.error);
            if (done)
                done(uid);
        };
        if (event.recurring)
            scopeAlert.ask(false, save);
        else
            save("all");
    }
    function remove(event) {
        if (!event || event.readOnly)
            return;
        const removeIt = scope => {
            if (!store.removeEvent(event.source, event.uid, event.rid, scope))
                failure.show("The event couldn't be deleted.", store.error);
            select(null);
        };
        inspector.close();
        if (event.recurring)
            scopeAlert.ask(true, removeIt);
        else
            removeIt("all");
    }

    // Started from the agent's notification or from a second start: the day shown, or
    // a calendar file added.
    function openRequested(date, file) {
        if (date) {
            const day = new Date(date);
            if (!isNaN(day.getTime()))
                showDay(day);
        }
        if (file)
            importFile(file);
        window.show();
        window.raise();
        window.requestActivate();
    }
    function importFile(path) {
        const target = newEventCalendar;
        const count = store.importFile(path.toString().replace(/^file:\/\//, ""), target);
        const source = sourceOf(target);
        failure.show(count === 1 ? "1 event was added." : count + " events were added.",
                     count > 0 ? "They are in " + (source ? source.name : "your calendar") + "."
                               : "The file has no events Calendar can read.");
    }
    Component.onCompleted: {
        if (startDate)
            openRequested(startDate, "");
        if (startFile)
            importFile(startFile);
        if (startNew)
            Qt.callLater(window.newEventFromOutside);
    }
    Connections {
        target: door
        function onOpenRequested(date, file) {
            window.openRequested(date, file);
        }
        function onNewEventRequested() {
            window.show();
            window.raise();
            window.requestActivate();
            Qt.callLater(window.newEventFromOutside);
        }
    }
    // Today moves on at midnight.
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            const now = Dates.startOfDay(new Date());
            if (now.getTime() !== window.today.getTime())
                window.today = now;
        }
    }

    Binding {
        target: Tokens
        property: "dark"
        value: forcedAppearance === "dark"
        when: forcedAppearance === "dark" || forcedAppearance === "light"
    }

    AppMenuBar {
        host: window
        prefs: prefs
        calendars: calendars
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
        enabled: !search.activeFocus && !inspector.visible && window.selectedEvent !== null
        onActivated: window.remove(window.selectedEvent)
    }
    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (inspector.visible)
                inspector.close();
            else if (window.searching)
                search.text = "";
            else
                window.select(null);
        }
    }

    // An arrow, or Today, over the days: a flat grey capsule, not glass.
    component NavButton: GlassButton {
        id: navButton
        width: Look.navHeight
        height: Look.navHeight
        style: GlassButton.Plain
        glyphSize: 13
        Rectangle {
            z: -2
            anchors.fill: navButton
            radius: height / 2
            color: Look.navFill
        }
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

            // The days.
            Item {
                id: page
                x: window.sidebarWidth
                width: parent.width - x
                height: parent.height

                // The top of the window moves it, where nothing else is.
                WindowMover {
                    width: parent.width
                    height: 104
                }

                Text {
                    id: heading
                    x: Look.titleX
                    y: Look.titleCentre - height / 2
                    width: navigation.x - x - 12
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    color: Tokens.colors.labelsPrimary
                    font.family: Tokens.displayFamily
                    font.pixelSize: Look.titleSize
                    font.weight: Font.Light
                    // As close as the design: 245 wide in the design.
                    font.letterSpacing: -0.6
                    text: {
                        const d = window.focusDate;
                        const locale = Qt.locale();
                        const month = locale.standaloneMonthName(d.getMonth(), Locale.LongFormat);
                        switch (window.mode) {
                        case Main.Day:
                            return "<b>" + month + " " + d.getDate() + ",</b> " + d.getFullYear();
                        case Main.Year:
                            return "<b>" + d.getFullYear() + "</b>";
                        default:
                            return "<b>" + month + "</b> " + d.getFullYear();
                        }
                    }
                }
                Text {
                    visible: window.mode === Main.Day
                    anchors.left: heading.left
                    anchors.top: heading.bottom
                    text: Qt.locale().standaloneDayName(window.focusDate.getDay(), Locale.LongFormat)
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: 13
                }

                // The arrows and Today, flat grey on the window.
                Row {
                    id: navigation
                    x: parent.width - width - Look.navEnd
                    y: Look.navCentre - height / 2
                    spacing: 4
                    NavButton {
                        glyph: "chevronLeft"
                        onClicked: window.step(-1)
                    }
                    NavButton {
                        width: Look.todayWidth
                        text: "Today"
                        onClicked: window.goToday()
                    }
                    NavButton {
                        glyph: "chevronRight"
                        onClicked: window.step(1)
                    }
                }

                Loader {
                    id: viewLoader
                    y: 104
                    width: parent.width - (window.searching ? results.width : 0)
                    height: parent.height - y
                    sourceComponent: window.mode === Main.Month ? monthView : window.mode === Main.Year ? yearView : daysView
                }
                Component {
                    id: daysView
                    DaysView {
                        host: window
                        days: window.mode === Main.Day ? 1 : 7
                    }
                }
                Component {
                    id: monthView
                    MonthView {
                        host: window
                    }
                }
                Component {
                    id: yearView
                    YearView {
                        host: window
                    }
                }

                SearchResults {
                    id: results
                    visible: window.searching
                    x: parent.width - width
                    y: 52
                    width: 300
                    height: parent.height - y
                    host: window
                    query: search.text
                }

                // New Event, the views, Search: glass along the top.
                GlassButton {
                    // After the calendar list button: on the sidebar's edge, or after the
                    // traffic lights when the sidebar is hidden.
                    x: (prefs.sidebarShown ? Look.addCentre - window.sidebarWidth : 138) - width / 2
                    y: Look.barCentre - height / 2
                    width: Look.glassButton
                    height: Look.glassButton
                    symbol: Look.sym("plus")
                    onClicked: window.newEvent(null, window.mode === Main.Month)
                }
                SegmentedControl {
                    toolbar: true
                    controlSize: Design.Large
                    x: (parent.width - width) / 2
                    y: Look.barCentre - height / 2
                    width: Look.segmentWidth
                    model: ["Day", "Week", "Month", "Year"]
                    currentIndex: window.mode
                    onActivated: index => window.setMode(index)
                }
                Item {
                    id: searchBox
                    readonly property bool open: search.activeFocus || search.text.length > 0
                    x: parent.width - width - Look.searchEnd + Look.glassButton / 2
                    y: Look.barCentre - height / 2
                    width: open ? Look.searchFieldWidth : Look.glassButton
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

            Sidebar {
                id: sidebar
                visible: prefs.sidebarShown
                width: Look.sidebarRight + Tokens.sidebarLooks.panel.margin
                height: parent.height
                host: window
                calendars: calendars
                prefs: prefs
                holidays: holidays
            }

            WindowControls {
                x: Look.controlsX
                y: Look.controlsCentre - height / 2
            }
            // The calendar list, shown and hidden (View > Show Calendar List).
            GlassButton {
                x: prefs.sidebarShown ? Look.listButtonCentre - width / 2 : 90
                y: Look.controlsCentre - height / 2
                width: Look.listButtonWidth
                height: Look.listButtonHeight
                style: GlassButton.Flat
                symbolSize: Look.listSymbol
                checked: prefs.sidebarShown
                symbol: Look.sym("calendar")
                onClicked: prefs.sidebarShown = !prefs.sidebarShown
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

    EventPopover {
        id: inspector
        host: window
        calendars: calendars
    }

    // Asked of a change or deletion of a repeating event, as Calendar asks.
    Alert {
        id: scopeAlert
        property var act: null
        parent: content
        function ask(deleting, act) {
            scopeAlert.act = act;
            title = deleting ? "You're deleting an event." : "You're changing a repeating event.";
            message = deleting ? "Do you want to delete all future occurrences of this event, or only the selected occurrence?"
                               : "Do you want to change only this occurrence of the event, or this and all future occurrences?";
            buttons = deleting ? ["Cancel", "Delete All Future Events", "Delete Only This Event"]
                               : ["Cancel", "All Future Events", "Only This Event"];
            open();
        }
        layout: Alert.Stacked
        defaultButton: 2
        onButtonClicked: index => {
            if (index === 1 && act)
                act("future");
            else if (index === 2 && act)
                act("this");
            act = null;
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
    Alert {
        id: noCalendar
        parent: content
        title: "There's no calendar to add the event to."
        message: "Make a calendar with File > New Calendar, or add an account."
        buttons: ["OK"]
    }

    AccountSheet {
        id: accountSheet
        parent: content
        calendars: calendars
    }
    CalendarSheet {
        id: calendarSheet
        parent: content
        calendars: calendars
        host: window
    }
    readonly property PimCalendar events: store
    readonly property PimSources sources: calendars
    property alias accountSheet: accountSheet
    property alias calendarSheet: calendarSheet
    property alias searchField: search
}
