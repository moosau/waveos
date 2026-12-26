pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSReminders

// A reminder's inspector, opened beside the reminder: its title,
// notes and web address; Date & Time (a day, and a time on it, each turned on with its
// switch, and how it repeats); Organization (its list, its flag and its priority). What is
// changed is kept when it closes. A reminder with a time is told of then by the calendar
// agent; one with only a day, at 9 that morning.
Popover {
    id: inspector

    required property var host
    required property PimSources lists

    property var reminder: null
    property string title
    property string notes
    property string url
    property bool hasDate
    property bool hasTime
    property date due
    property string repeat
    property bool flagged
    property int priority
    property string list

    readonly property var priorities: [["None", 0], ["Low", 9], ["Medium", 5], ["High", 1]]
    readonly property var repeats: [["Never", ""], ["Daily", "FREQ=DAILY"], ["Weekly", "FREQ=WEEKLY"], ["Monthly", "FREQ=MONTHLY"], ["Yearly", "FREQ=YEARLY"]]

    function edit(reminder, item) {
        if (opened)
            close();
        inspector.reminder = reminder;
        title = reminder.title;
        notes = reminder.notes;
        url = reminder.url;
        hasDate = host.hasDate(reminder);
        hasTime = hasDate && !reminder.dueAllDay;
        const today = new Date();
        due = hasDate ? reminder.due : new Date(today.getFullYear(), today.getMonth(), today.getDate(), 9, 0);
        repeat = reminder.repeat || "";
        flagged = reminder.flagged;
        priority = reminder.priority;
        list = reminder.source;
        // Beside the reminder, on the side with room in the window (a popover of its own
        // window, as Reminders' stands out of it, would not be given the keyboard here).
        const p = item.mapToItem(parent, 0, 0);
        arrowDirection = p.x + item.width + width + 10 < parent.width ? Popover.WestTop : Popover.EastTop;
        target = item;
        open();
    }
    function priorityIndex(p) {
        return p === 0 ? 0 : p >= 6 ? 1 : p === 5 ? 2 : 3;
    }

    onClosed: {
        const r = reminder;
        reminder = null;
        if (!r)
            return;
        const fields = {};
        if (title.trim() !== "" && title !== r.title)
            fields.title = title;
        if (notes !== r.notes)
            fields.notes = notes;
        if (url !== r.url)
            fields.url = url;
        const wasDate = host.hasDate(r);
        if (hasDate !== wasDate || (hasDate && (hasTime === r.dueAllDay || due.getTime() !== r.due.getTime()))) {
            fields.due = hasDate ? (hasTime ? due : new Date(due.getFullYear(), due.getMonth(), due.getDate())) : null;
            fields.dueAllDay = hasDate && !hasTime;
        }
        if (repeat !== (r.repeat || ""))
            fields.repeat = hasDate ? repeat : "";
        if (flagged !== r.flagged)
            fields.flagged = flagged;
        if (priority !== r.priority)
            fields.priority = priority;
        if (list !== r.source)
            fields.newSource = list;
        if (Object.keys(fields).length > 0)
            host.update(r, fields);
    }
    onAboutToShow: clampLater.start()
    onHeightChanged: if (opened) clampLater.start()
    Timer {
        id: clampLater
        interval: 0
        onTriggered: {
            if (inspector.y + inspector.height > inspector.parent.height - 8)
                inspector.y = Math.max(8, inspector.parent.height - 8 - inspector.height);
        }
    }

    // 320 wide, its panels 300 wide and 10 in. A panel's rows are 37.5
    // high with a hairline between them, each a grey symbol with its middle 21.5 in, its name
    // 43 in, and its control ending 10 from the panel's right; a heading (11-point semibold)
    // has its middle 17 under the panel before it and 13 over its own.
    width: 320

    component Group: Rectangle {
        default property alias content: inner.data
        width: parent ? parent.width : 0
        height: inner.implicitHeight
        radius: 10
        color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.035)
        Column {
            id: inner
            width: parent.width
        }
    }
    component Heading: Item {
        property alias text: words.text
        width: parent ? parent.width : 0
        height: 30
        Text {
            id: words
            x: 10
            y: 17 - height / 2
            color: Tokens.colors.labelsSecondary
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }
    component Line: Item {
        property alias label: name.text
        property alias symbol: mark.source
        // Whether a hairline divides it from the row before.
        property bool divided: true
        default property alias control: holder.data
        width: parent ? parent.width : 0
        height: 37.5
        Rectangle {
            visible: parent.divided
            x: 10
            width: parent.width - 20
            height: 1
            color: Look.hairline()
        }
        SymbolIcon {
            id: mark
            x: 21.5 - width / 2
            anchors.verticalCenter: parent.verticalCenter
            size: 18
            color: Tokens.colors.labelsSecondary
        }
        Text {
            id: name
            x: 43
            anchors.verticalCenter: parent.verticalCenter
            color: Tokens.colors.labelsPrimary
            font.pixelSize: 13
        }
        Item {
            id: holder
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: childrenRect.height
        }
    }
    // One of the title panel's fields: its words on the panel itself, 10 in.
    component PanelField: TextField {
        x: 10
        width: parent ? parent.width - 20 : 0
        leftPadding: 0
        rightPadding: 0
        background: null
    }

    Column {
        x: 10
        width: 300
        topPadding: 10
        bottomPadding: 10

        Group {
            Item {
                width: 1
                height: 8
            }
            PanelField {
                height: 31
                text: inspector.title
                font.pixelSize: 22
                font.weight: Font.DemiBold
                onTextEdited: inspector.title = text
            }
            PanelField {
                height: 19
                text: inspector.notes
                placeholderText: "Notes"
                onTextEdited: inspector.notes = text
            }
            Item {
                width: parent.width
                height: 9
                Rectangle {
                    x: 10
                    y: 8
                    width: parent.width - 20
                    height: 1
                    color: Look.hairline()
                }
            }
            PanelField {
                height: 36
                text: inspector.url
                placeholderText: "URL"
                onTextEdited: inspector.url = text
            }
        }

        Heading { text: "Date & Time" }
        Group {
            Line {
                divided: false
                symbol: Look.sym("calendar")
                label: "Date"
                Switch {
                    controlSize: Design.Mini
                    checked: inspector.hasDate
                    onToggled: {
                        inspector.hasDate = checked;
                        if (!checked)
                            inspector.hasTime = false;
                    }
                }
            }
            Item {
                visible: inspector.hasDate
                width: parent.width
                height: 30
                DateField {
                    x: 43
                    width: 140
                    value: inspector.due
                    onEdited: value => inspector.due = value
                }
            }
            Line {
                symbol: Look.sym("clock")
                label: "Time"
                Switch {
                    controlSize: Design.Mini
                    checked: inspector.hasTime
                    onToggled: {
                        inspector.hasTime = checked;
                        if (checked)
                            inspector.hasDate = true;
                    }
                }
            }
            Item {
                visible: inspector.hasTime
                width: parent.width
                height: 30
                DateField {
                    x: 43
                    width: 100
                    time: true
                    value: inspector.due
                    onEdited: value => inspector.due = value
                }
            }
            Line {
                visible: inspector.hasDate
                symbol: Look.sym("repeat")
                label: "Repeat"
                ChoiceButton {
                    form: true
                    model: inspector.repeats.map(r => r[0])
                    currentIndex: Math.max(0, inspector.repeats.findIndex(r => r[1] === inspector.repeat))
                    onActivated: index => inspector.repeat = inspector.repeats[index][1]
                }
            }
        }

        Heading { text: "Organization" }
        Group {
            Line {
                divided: false
                symbol: Look.sym("list")
                label: "List"
                ChoiceButton {
                    form: true
                    width: Math.min(implicitWidth, 200)
                    readonly property var writable: inspector.lists.sources.filter(s => !s.readOnly)
                    model: writable.map(s => s.name)
                    currentIndex: Math.max(0, writable.findIndex(s => s.uid === inspector.list))
                    onActivated: index => inspector.list = writable[index].uid
                }
            }
        }
        Item {
            width: 1
            height: 10
        }
        Group {
            Line {
                divided: false
                symbol: Look.sym("flag-outline")
                label: "Flag"
                Switch {
                    controlSize: Design.Mini
                    checked: inspector.flagged
                    onToggled: inspector.flagged = checked
                }
            }
            Line {
                symbol: Look.sym("priority")
                label: "Priority"
                ChoiceButton {
                    form: true
                    model: inspector.priorities.map(p => p[0])
                    currentIndex: inspector.priorityIndex(inspector.priority)
                    onActivated: index => inspector.priority = inspector.priorities[index][1]
                }
            }
        }
    }
}
