pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// Month: the weekdays' names over seven columns, six
// weeks of squares, each day's number at its top right (today's on a red disc, the days
// of the months either side grey), and its events under it, an all-day one as a bar of
// its colour, a timed one as a dot of the colour, its title and its time; "N more" when
// they do not fit, which opens the day. A double click on a day makes an event on it;
// an event dragged to another day moves there.
Item {
    id: view

    required property var host

    readonly property date first: Dates.startOfWeek(new Date(host.focusDate.getFullYear(), host.focusDate.getMonth(), 1), host.weekStart)
    readonly property int weeks: 6
    readonly property real cellWidth: width / 7
    readonly property real cellHeight: (height - Look.monthHeader) / weeks
    readonly property var events: host.eventsBetween(first, Dates.addDays(first, 42))
    // How many rows of events a square has room for.
    readonly property int rows: Math.max(1, Math.floor((cellHeight - 26) / Look.monthRow))

    function eventsOn(date) {
        const dayStart = Dates.startOfDay(date);
        const dayEnd = Dates.addDays(dayStart, 1);
        return events.filter(e => e.start < dayEnd && (e.end > dayStart || (e.start >= dayStart && e.start < dayEnd)));
    }
    function openEvent(uid, when) {
        for (let i = 0; i < cells.count; i++) {
            const cell = cells.itemAt(i);
            const item = cell ? cell.find(uid) : null;
            if (item) {
                host.inspect(item.event, item);
                return true;
            }
        }
        return false;
    }

    Repeater {
        model: 7
        Text {
            required property int index
            x: (index + 1) * view.cellWidth - width - 8
            y: (Look.monthHeader - height) / 2
            text: Qt.locale().dayName((index + view.host.weekStart) % 7, Locale.ShortFormat)
            color: Tokens.colors.labelsSecondary
            font.pixelSize: 13
        }
    }

    Repeater {
        id: cells
        model: 42
        Item {
            id: cell
            required property int index
            readonly property date date: Dates.addDays(view.first, index)
            readonly property bool inMonth: date.getMonth() === view.host.focusDate.getMonth()
            readonly property bool isToday: Dates.sameDay(date, view.host.today)
            readonly property bool weekend: date.getDay() === 0 || date.getDay() === 6
            readonly property var dayEvents: view.eventsOn(date)
            x: (index % 7) * view.cellWidth
            y: Look.monthHeader + Math.floor(index / 7) * view.cellHeight
            width: view.cellWidth
            height: view.cellHeight

            function find(uid) {
                for (const child of list.children) {
                    if (child.event && child.event.uid === uid)
                        return child;
                }
                return null;
            }

            Rectangle {
                anchors.fill: parent
                color: cell.weekend ? Look.weekend : "transparent"
            }
            Rectangle {
                width: parent.width
                height: 1
                color: Look.hourLine
            }
            Rectangle {
                x: parent.width - 1
                width: 1
                height: parent.height
                color: Look.dayLine
            }

            Item {
                x: parent.width - width - 6
                y: 4
                width: Math.max(Look.monthDisc, dayNumber.implicitWidth + 10)
                height: Look.monthDisc
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    visible: cell.isToday
                    color: Look.red
                }
                Text {
                    id: dayNumber
                    anchors.centerIn: parent
                    text: (cell.date.getDate() === 1 ? Qt.locale().standaloneMonthName(cell.date.getMonth(), Locale.ShortFormat) + " " : "")
                          + cell.date.getDate()
                    color: cell.isToday ? "white" : cell.inMonth ? Tokens.colors.labelsPrimary : Tokens.colors.labelsTertiary
                    font.pixelSize: Look.monthNumber
                    font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                }
            }

            DropArea {
                anchors.fill: parent
                keys: ["calendar-event"]
                onDropped: drop => {
                    const e = drop.source.event;
                    const days = Dates.daysBetween(e.start, cell.date);
                    if (days !== 0)
                        view.host.change(e, { start: Dates.addDays(e.start, days), end: Dates.addDays(e.end, days) });
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: view.host.select(null)
                onDoubleClicked: view.host.newEvent(cell.date, true)
            }

            Column {
                id: list
                x: 3
                y: 30
                width: parent.width - 6
                spacing: 0
                Repeater {
                    model: cell.dayEvents.slice(0, cell.dayEvents.length > view.rows ? view.rows - 1 : view.rows)
                    Item {
                        id: entry
                        required property var modelData
                        readonly property var event: modelData
                        readonly property bool selected: view.host.selectedKey === modelData.key
                        readonly property color color: modelData.color
                        width: list.width
                        height: Look.monthRow

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 1
                            anchors.bottomMargin: 1
                            radius: 4
                            visible: entry.event.allDay || entry.selected
                            color: entry.selected ? entry.color : Qt.tint(Tokens.colors.windowBackground, Look.tint(entry.color, Tokens.dark))
                        }
                        Rectangle {
                            visible: !entry.event.allDay && !entry.selected
                            x: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7
                            height: 7
                            radius: 3.5
                            color: entry.color
                        }
                        Text {
                            x: entry.event.allDay || entry.selected ? 5 : 15
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - (time.visible ? time.implicitWidth + 6 : 4)
                            elide: Text.ElideRight
                            text: entry.event.title || "New Event"
                            color: entry.selected ? "white" : entry.event.allDay ? Look.ink(entry.color, Tokens.dark) : Tokens.colors.labelsPrimary
                            font.pixelSize: Look.eventLineSize
                            font.weight: entry.event.allDay ? Font.DemiBold : Font.Normal
                        }
                        Text {
                            id: time
                            visible: !entry.event.allDay
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: Dates.time(entry.event.start, Qt.locale())
                            color: entry.selected ? "white" : Tokens.colors.labelsSecondary
                            font.pixelSize: Look.eventLineSize
                        }
                        MouseArea {
                            id: mover
                            anchors.fill: parent
                            drag.target: entry.event.readOnly ? null : ghost
                            preventStealing: true
                            onPressed: view.host.select(entry.event)
                            onDoubleClicked: view.host.inspect(entry.event, entry)
                            onReleased: {
                                if (drag.active)
                                    ghost.Drag.drop();
                                ghost.x = 0;
                                ghost.y = 0;
                            }
                        }
                        // What is dragged: a copy of the line, following the pointer.
                        Item {
                            id: ghost
                            readonly property var event: entry.event
                            width: entry.width
                            height: entry.height
                            Drag.active: mover.drag.active
                            Drag.keys: ["calendar-event"]
                            Drag.source: ghost
                            Rectangle {
                                anchors.fill: parent
                                radius: 4
                                visible: mover.drag.active
                                color: entry.color
                                opacity: 0.7
                            }
                        }
                    }
                }
                Text {
                    visible: cell.dayEvents.length > view.rows
                    x: 5
                    height: Look.monthRow
                    verticalAlignment: Text.AlignVCenter
                    text: (cell.dayEvents.length - view.rows + 1) + " more"
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: Look.eventLineSize
                    font.weight: Font.DemiBold
                    MouseArea {
                        anchors.fill: parent
                        onClicked: view.host.showDay(cell.date)
                    }
                }
            }
        }
    }
}
