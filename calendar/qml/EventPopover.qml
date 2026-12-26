pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// An event's inspector, opened beside the event: a popover of
// glass with its title (and the colour of its calendar, a menu of the calendars to move it
// to), its place, its times (opened, whether it is all day, when it starts and ends, how
// it repeats and until when, and its alert), its invitees, and its notes and web address,
// each on a pale panel. What is changed is kept when the inspector closes, as Calendar
// keeps it; a repeating event asks first whether the change is for this occurrence only.
Popover {
    id: inspector

    required property var host
    required property PimSources calendars

    property var event: null
    property bool expanded: false
    property bool readOnly: event ? !!event.readOnly : true

    // What is being edited.
    property string title
    property string location
    property string notes
    property string url
    property bool allDay
    property date start
    property date end
    property string repeat
    property var repeatEnd: null
    property int alert: -1
    property string calendar

    readonly property var writable: calendars.sources.filter(s => !s.readOnly)
    readonly property var source: calendars.sources.find(s => s.uid === calendar) || null

    function edit(event, item) {
        if (opened)
            close();
        inspector.event = event;
        title = event.title || "";
        location = event.location || "";
        notes = event.notes || "";
        url = event.url || "";
        allDay = !!event.allDay;
        start = event.start;
        end = event.allDay ? Dates.addDays(event.end, -1) : event.end;
        repeat = event.repeat || "";
        repeatEnd = Dates.repeatEnd(event.repeat);
        const alarms = (event.alarms || []).filter(a => a.before !== undefined);
        alert = alarms.length > 0 ? alarms[0].before : -1;
        calendar = event.source;
        expanded = event.title === "New Event";
        // Beside the event, on the side with room.
        const p = item.mapToItem(parent, 0, 0);
        arrowDirection = p.x + item.width + inspector.width < parent.width ? Popover.WestTop : Popover.EastTop;
        target = item;
        open();
        if (event.title === "New Event" && !readOnly) {
            titleField.forceActiveFocus();
            titleField.selectAll();
        }
    }

    // What was changed, as saveEvent wants it.
    function changes() {
        if (!event || readOnly)
            return null;
        const fields = {};
        if (title !== (event.title || ""))
            fields.title = title;
        if (location !== (event.location || ""))
            fields.location = location;
        if (notes !== (event.notes || ""))
            fields.notes = notes;
        if (url !== (event.url || ""))
            fields.url = url;
        const endShown = allDay ? Dates.addDays(Dates.startOfDay(end), 1) : end;
        if (allDay !== !!event.allDay || start.getTime() !== event.start.getTime() || endShown.getTime() !== event.end.getTime()) {
            fields.allDay = allDay;
            fields.start = allDay ? Dates.startOfDay(start) : start;
            fields.end = allDay ? endShown : (end > start ? end : new Date(start.getTime() + 3600000));
        }
        const rule = Dates.withRepeatEnd(repeat, repeatEnd);
        if (rule !== (event.repeat || ""))
            fields.repeat = rule;
        const alarms = (event.alarms || []).filter(a => a.before !== undefined);
        if (alert !== (alarms.length > 0 ? alarms[0].before : -1))
            fields.alarms = alert >= 0 || alert < -1 ? [alert] : [];
        if (calendar !== event.source)
            fields.newSource = calendar;
        return Object.keys(fields).length > 0 ? fields : null;
    }

    onClosed: {
        const fields = changes();
        const changed = event;
        event = null;
        if (fields && changed) {
            // A change of times or repeat to a repeating event asks; one of only the words
            // does too, as Calendar does.
            if (fields.newSource)
                inspector.host.change(Object.assign({}, changed, { recurring: false }), fields);
            else
                inspector.host.change(changed, fields);
        }
    }
    onAboutToShow: clampLater.start()
    // Kept inside the window as it grows (the times opened, the end of a repeat).
    onHeightChanged: if (opened) clampLater.start()
    Timer {
        id: clampLater
        interval: 0
        onTriggered: {
            if (inspector.y + inspector.height > inspector.parent.height - 8)
                inspector.y = Math.max(8, inspector.parent.height - 8 - inspector.height);
        }
    }

    // 300 wide, its panels 280 wide, 10 in and 10 apart.
    width: 300

    Column {
        id: body
        x: 10
        width: 280
        topPadding: 10
        bottomPadding: 10
        spacing: 10

        // The title, and the calendar's colour.
        InspectorRow {
            Item {
                width: parent.width
                height: 24
                TextField {
                    id: titleField
                    width: parent.width - colorButton.width - 6
                    anchors.verticalCenter: parent.verticalCenter
                    readOnly: inspector.readOnly
                    text: inspector.title
                    placeholderText: "New Event"
                    font.pixelSize: 17
                    font.weight: Font.Medium
                    background: null
                    leftPadding: 0
                    onTextEdited: inspector.title = text
                    Keys.onReturnPressed: inspector.close()
                }
                Item {
                    id: colorButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 42
                    height: 22
                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.05)
                    }
                    Rectangle {
                        x: 7
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 6
                        color: inspector.event ? inspector.host.colorOf(inspector.calendar) : "transparent"
                    }
                    Glyph {
                        x: 25
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevronUpDown"
                        size: 10
                        color: Tokens.colors.labelsSecondary
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !inspector.readOnly
                        onClicked: calendarMenu.popup(colorButton, 0, colorButton.height + 4)
                    }
                    Menu {
                        id: calendarMenu
                        popupType: T.Popup.Window
                        Repeater {
                            model: inspector.writable
                            MenuItem {
                                required property var modelData
                                text: modelData.name + "  —  " + modelData.account
                                checkable: true
                                checked: modelData.uid === inspector.calendar
                                onTriggered: inspector.calendar = modelData.uid
                            }
                        }
                    }
                }
            }
            Rectangle {
                y: 32
                width: parent.width
                height: 1
                color: Look.hourLine
            }
            TextField {
                y: 37
                width: parent.width
                readOnly: inspector.readOnly
                text: inspector.location
                placeholderText: "Add Location"
                background: null
                leftPadding: 0
                onTextEdited: inspector.location = text
            }
        }

        // The times: one line, opened to be changed.
        InspectorRow {
            Text {
                visible: !inspector.expanded
                width: parent.width
                wrapMode: Text.Wrap
                color: Tokens.colors.labelsPrimary
                font.pixelSize: 13
                text: {
                    if (!inspector.event)
                        return "";
                    const locale = Qt.locale();
                    const day = Dates.day(inspector.start, locale);
                    let line = inspector.allDay
                        ? (Dates.sameDay(inspector.start, inspector.end) ? day + "  All Day"
                                                                         : day + " – " + Dates.day(inspector.end, locale))
                        : day + "  " + Dates.fullTime(inspector.start, locale) + " – " + Dates.fullTime(inspector.end, locale);
                    if (inspector.repeat)
                        line += "\nRepeats " + Dates.repeatText(inspector.repeat).toLowerCase();
                    if (inspector.alert !== -1)
                        line += "\nAlert " + (Dates.alerts.concat(Dates.allDayAlerts).find(a => a.minutes === inspector.alert) || { text: "" }).text.toLowerCase();
                    return line;
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !inspector.readOnly
                    onClicked: inspector.expanded = true
                }
            }
            Grid {
                visible: inspector.expanded
                columns: 2
                columnSpacing: 10
                rowSpacing: 8
                verticalItemAlignment: Grid.AlignVCenter

                Text { text: "all-day:"; color: Tokens.colors.labelsSecondary; font.pixelSize: 13; width: 70; horizontalAlignment: Text.AlignRight }
                CheckBox {
                    controlSize: Design.Small
                    checked: inspector.allDay
                    onToggled: inspector.allDay = checked
                }
                Text { text: "starts:"; color: Tokens.colors.labelsSecondary; font.pixelSize: 13; width: 70; horizontalAlignment: Text.AlignRight }
                Row {
                    spacing: 6
                    DateField {
                        width: 100
                        value: inspector.start
                        onEdited: value => {
                            const length = inspector.end - inspector.start;
                            inspector.start = value;
                            inspector.end = new Date(value.getTime() + length);
                        }
                    }
                    DateField {
                        visible: !inspector.allDay
                        width: 74
                        time: true
                        value: inspector.start
                        onEdited: value => {
                            const length = inspector.end - inspector.start;
                            inspector.start = value;
                            inspector.end = new Date(value.getTime() + length);
                        }
                    }
                }
                Text { text: "ends:"; color: Tokens.colors.labelsSecondary; font.pixelSize: 13; width: 70; horizontalAlignment: Text.AlignRight }
                Row {
                    spacing: 6
                    DateField {
                        width: 100
                        value: inspector.end
                        onEdited: value => inspector.end = value < inspector.start ? inspector.start : value
                    }
                    DateField {
                        visible: !inspector.allDay
                        width: 74
                        time: true
                        value: inspector.end
                        onEdited: value => inspector.end = value < inspector.start ? inspector.start : value
                    }
                }
                Text { text: "repeat:"; color: Tokens.colors.labelsSecondary; font.pixelSize: 13; width: 70; horizontalAlignment: Text.AlignRight }
                ChoiceButton {
                    controlSize: Design.Small
                    width: 160
                    readonly property var choices: {
                        const list = Dates.repeats.slice();
                        if (Dates.repeatText(inspector.repeat) === "Custom")
                            list.push({ rule: inspector.repeat, text: "Custom" });
                        return list;
                    }
                    model: choices.map(c => c.text)
                    currentIndex: Math.max(0, choices.findIndex(c => c.text === Dates.repeatText(inspector.repeat)))
                    onActivated: index => inspector.repeat = choices[index].rule
                }
                Text {
                    visible: inspector.repeat !== ""
                    text: "end repeat:"
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: 13
                    width: 70
                    horizontalAlignment: Text.AlignRight
                }
                Row {
                    visible: inspector.repeat !== ""
                    spacing: 6
                    ChoiceButton {
                        controlSize: Design.Small
                        width: 80
                        model: ["Never", "On Date"]
                        currentIndex: inspector.repeatEnd ? 1 : 0
                        onActivated: index => inspector.repeatEnd = index === 0 ? null : Dates.addMonths(inspector.start, 1)
                    }
                    DateField {
                        visible: inspector.repeatEnd !== null
                        width: 94
                        value: inspector.repeatEnd || inspector.start
                        onEdited: value => inspector.repeatEnd = value
                    }
                }
                Text { text: "alert:"; color: Tokens.colors.labelsSecondary; font.pixelSize: 13; width: 70; horizontalAlignment: Text.AlignRight }
                ChoiceButton {
                    controlSize: Design.Small
                    width: 180
                    readonly property var choices: inspector.allDay ? Dates.allDayAlerts : Dates.alerts
                    model: choices.map(c => c.text)
                    currentIndex: Math.max(0, choices.findIndex(c => c.minutes === inspector.alert))
                    onActivated: index => inspector.alert = choices[index].minutes
                }
            }
        }

        // Invitees: those an event from a server has, as it has them. WaveOS sends no
        // invitations (EDS's local calendars cannot), so there is no Add Invitees.
        InspectorRow {
            visible: inspector.event !== null && (inspector.event.attendees || []).length > 0
            Column {
                width: parent.width
                spacing: 4
                Text {
                    text: "Invitees"
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Repeater {
                    model: inspector.event ? (inspector.event.attendees || []) : []
                    Text {
                        required property var modelData
                        width: parent.width
                        elide: Text.ElideRight
                        text: (modelData.name || modelData.email)
                              + (modelData.status === "accepted" ? "  ✓" : modelData.status === "declined" ? "  ✕" : "")
                        color: Tokens.colors.labelsPrimary
                        font.pixelSize: 13
                    }
                }
            }
        }

        // Notes and the web address.
        InspectorRow {
            Column {
                width: parent.width
                spacing: 4
                TextEdit {
                    id: notesField
                    width: parent.width
                    readOnly: inspector.readOnly
                    wrapMode: TextEdit.Wrap
                    text: inspector.notes
                    color: Tokens.colors.labelsPrimary
                    selectionColor: Tokens.colors.accent
                    font.pixelSize: 13
                    onTextChanged: if (activeFocus) inspector.notes = text
                    Text {
                        visible: notesField.text === "" && !notesField.activeFocus
                        text: "Add Notes"
                        color: Tokens.colors.labelsTertiary
                        font.pixelSize: 13
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Look.hourLine
                }
                TextField {
                    width: parent.width
                    readOnly: inspector.readOnly
                    text: inspector.url
                    placeholderText: "Add URL"
                    background: null
                    leftPadding: 0
                    onTextEdited: inspector.url = text
                }
            }
        }
    }
}
