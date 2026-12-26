pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// Day and Week: the days' names over their columns
// (today's number on a red disc), the all-day lane, and the hours under it, scrolling,
// with a red line at the time now. An event is chosen with a click and opened with a
// double click; dragged, it moves (a quarter of an hour at a time, and to another day),
// and its foot changes its end. A double click where there is nothing makes an event
// there.
Item {
    id: view

    required property var host
    property int days: 7

    readonly property date start: days === 1 ? host.focusDate : Dates.startOfWeek(host.focusDate, host.weekStart)
    readonly property date end: Dates.addDays(start, days)
    readonly property real columnWidth: (width - Look.gutter) / days
    readonly property var events: host.eventsBetween(start, end)
    readonly property var allDay: events.filter(e => e.allDay || (e.end - e.start) >= 86400000 && e.start.getHours() === 0 && e.end.getHours() === 0)
    readonly property var timed: events.filter(e => allDay.indexOf(e) < 0)

    // The all-day events laid in rows, each over the days it covers: [{event, first, span, row}].
    readonly property var allDayLayout: {
        const rows = [];
        const placed = [];
        for (const e of allDay) {
            const first = Math.max(0, Dates.daysBetween(start, e.start));
            const last = Math.min(days - 1, Dates.daysBetween(start, new Date(e.end.getTime() - 1)));
            if (last < first)
                continue;
            let row = 0;
            while (rows[row] && rows[row].some(r => !(last < r[0] || first > r[1])))
                row++;
            if (!rows[row])
                rows[row] = [];
            rows[row].push([first, last]);
            placed.push({ event: e, first: first, span: last - first + 1, row: row });
        }
        return placed;
    }
    readonly property int allDayRows: allDayLayout.reduce((m, p) => Math.max(m, p.row + 1), 0)
    readonly property real laneHeight: Math.max(1, Math.min(4, allDayRows)) * Look.allDayRow

    // Each day's timed events, their overlapping ones side by side:
    // [{event, day, top, height, column, columns}].
    readonly property var timedLayout: {
        const result = [];
        for (let d = 0; d < days; d++) {
            const dayStart = Dates.addDays(start, d);
            const dayEnd = Dates.addDays(start, d + 1);
            const today = timed.filter(e => e.start < dayEnd && e.end > dayStart || (e.start >= dayStart && e.start < dayEnd))
                .map(e => ({ event: e, from: Math.max(e.start, dayStart), to: Math.max(Math.min(e.end, dayEnd), Math.max(e.start, dayStart) + 15 * 60000) }))
                .sort((a, b) => a.from - b.from || b.to - a.to);
            // Groups of events that overlap, each laid out in as many columns as it needs.
            let group = [];
            let groupEnd = 0;
            const flush = () => {
                const columns = [];
                for (const item of group) {
                    let c = 0;
                    while (columns[c] !== undefined && columns[c] > item.from)
                        c++;
                    columns[c] = item.to;
                    item.column = c;
                }
                for (const item of group)
                    item.columns = columns.length;
                group = [];
            };
            for (const item of today) {
                if (group.length > 0 && item.from >= groupEnd)
                    flush();
                group.push(item);
                groupEnd = Math.max(groupEnd, item.to);
            }
            flush();
            for (const item of today) {
                const top = (item.from - dayStart) / 3600000 * Look.hourHeight;
                const height = Math.max(Look.hourHeight / 4, (item.to - item.from) / 3600000 * Look.hourHeight);
                result.push({ event: item.event, day: d, top: top, height: height, column: item.column, columns: item.columns });
            }
        }
        return result;
    }

    // An event's block, found by its uid and start, opened in the inspector (a new one with
    // its title chosen to be typed over).
    function openEvent(uid, when, isNew) {
        for (const block of blocks.children) {
            if (block.event && block.event.uid === uid && Math.abs(block.event.start - when) < 60000) {
                host.inspect(block.event, block);
                return true;
            }
        }
        for (let i = 0; i < allDayRepeater.count; i++) {
            const block = allDayRepeater.itemAt(i);
            if (block && block.event.uid === uid) {
                host.inspect(block.event, block);
                return true;
            }
        }
        return false;
    }

    function snap(minutes) {
        return Math.round(minutes / Look.snapMinutes) * Look.snapMinutes;
    }

    // The weekend's days, a little grey from the hairline under the names down.
    Repeater {
        model: view.days
        Rectangle {
            required property int index
            visible: Dates.weekend(Dates.addDays(view.start, index))
            x: Look.gutter + index * view.columnWidth
            y: lane.y
            width: view.columnWidth
            height: view.height - y
            color: Look.weekend
        }
    }

    // ---- the days' names -------------------------------------------------------------

    Repeater {
        model: view.days
        Item {
            id: dayName
            required property int index
            readonly property date date: Dates.addDays(view.start, index)
            readonly property bool isToday: Dates.sameDay(date, view.host.today)
            readonly property color ink: Dates.weekend(date) && !isToday ? Tokens.colors.labelsSecondary : Tokens.colors.labelsPrimary
            x: Look.gutter + index * view.columnWidth
            y: Look.dayNamesCentre - 104 - height / 2
            width: view.columnWidth
            height: Look.todayDisc

            Row {
                anchors.centerIn: parent
                spacing: dayName.isToday ? 7 : 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.locale().dayName(dayName.date.getDay(), Locale.ShortFormat)
                    color: dayName.ink
                    font.pixelSize: Look.dayNameSize
                }
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: dayName.isToday ? Math.max(Look.todayDisc, number.implicitWidth + 8) : number.implicitWidth
                    height: Look.todayDisc
                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        visible: dayName.isToday
                        color: Look.red
                    }
                    Text {
                        id: number
                        anchors.centerIn: parent
                        text: dayName.date.getDate()
                        color: dayName.isToday ? "white" : dayName.ink
                        font.pixelSize: Look.dayNameSize
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                onDoubleClicked: view.host.showDay(dayName.date)
            }
        }
    }

    // ---- the all-day lane ------------------------------------------------------------

    Item {
        id: lane
        y: Look.allDayTop - 104
        width: parent.width
        height: view.laneHeight

        // Under the days' names, a hairline.
        Rectangle {
            y: -1
            width: parent.width
            height: 1
            color: Look.hourLine
        }
        Text {
            x: Look.gutter - width - 2
            y: (Look.allDayRow - height) / 2
            text: "all-day"
            color: Tokens.colors.labelsSecondary
            font.pixelSize: 11
        }
        // Between the days; none before the first.
        Repeater {
            model: view.days
            Rectangle {
                required property int index
                visible: index > 0
                x: Look.gutter + index * view.columnWidth
                width: 1
                height: lane.height
                color: Look.dayLine
            }
        }
        MouseArea {
            x: Look.gutter
            width: parent.width - x
            height: parent.height
            onClicked: view.host.select(null)
            onDoubleClicked: mouse => view.host.newEvent(Dates.addDays(view.start, Math.floor(mouse.x / view.columnWidth)), true)
        }
        Repeater {
            id: allDayRepeater
            model: view.allDayLayout.filter(p => p.row < 4)
            EventBlock {
                id: allDayBlock
                required property var modelData
                event: modelData.event
                compact: true
                selected: view.host.selectedKey === modelData.event.key
                x: Look.gutter + modelData.first * view.columnWidth + 2
                y: modelData.row * Look.allDayRow + (Look.allDayRow - Look.allDayEvent) / 2
                width: modelData.span * view.columnWidth - 4
                height: Look.allDayEvent
                MouseArea {
                    anchors.fill: parent
                    onClicked: view.host.select(allDayBlock.event)
                    onDoubleClicked: view.host.inspect(allDayBlock.event, allDayBlock)
                }
            }
        }
        // Under the lane, a thicker line.
        Rectangle {
            y: parent.height
            width: parent.width
            height: Look.laneLine
            color: Look.laneLineColor
        }
    }

    // ---- the hours ---------------------------------------------------------------------

    Flickable {
        id: hours
        y: lane.y + lane.height + Look.laneLine
        width: parent.width
        height: parent.height - y
        clip: true
        contentHeight: 24 * Look.hourHeight + 16
        boundsBehavior: Flickable.StopAtBounds
        Component.onCompleted: {
            // From the hour before the first event today, or 7 in the morning.
            const now = new Date();
            const hour = Dates.sameDay(view.host.focusDate, now) ? Math.max(0, now.getHours() - 2) : 7;
            contentY = Math.min(hour * Look.hourHeight, contentHeight - height);
        }

        Item {
            id: grid
            width: hours.width
            height: hours.contentHeight
            readonly property real topMargin: 8

            Repeater {
                model: 24
                Item {
                    id: hourRow
                    required property int index
                    y: grid.topMargin + index * Look.hourHeight
                    width: grid.width
                    Rectangle {
                        x: Look.gutter + 1
                        width: parent.width - x
                        height: 1
                        color: Look.hourLine
                        visible: hourRow.index > 0
                    }
                    Row {
                        visible: hourRow.index > 0
                        x: Look.gutter - Look.hourEnd - width
                        y: -height / 2
                        spacing: 3
                        readonly property bool twelve: Dates.twelve(Qt.locale())
                        Text {
                            id: hourNumber
                            text: parent.twelve ? ((hourRow.index + 11) % 12 + 1) : (hourRow.index < 10 ? "0" : "") + hourRow.index + ":00"
                            color: Look.hourInk
                            font.pixelSize: Look.hourSize
                        }
                        Text {
                            anchors.baseline: hourNumber.baseline
                            visible: parent.twelve
                            text: hourRow.index < 12 ? "AM" : "PM"
                            color: Look.meridiemInk
                            font.pixelSize: Look.meridiemSize
                        }
                    }
                }
            }
            Repeater {
                model: view.days
                Rectangle {
                    required property int index
                    visible: index > 0
                    x: Look.gutter + index * view.columnWidth
                    y: grid.topMargin
                    width: 1
                    height: 24 * Look.hourHeight
                    color: Look.dayLine
                }
            }

            // A double click where there is nothing: a new event of an hour there.
            MouseArea {
                x: Look.gutter
                y: grid.topMargin
                width: grid.width - x
                height: 24 * Look.hourHeight
                onClicked: view.host.select(null)
                onDoubleClicked: mouse => {
                    const day = Math.floor(mouse.x / view.columnWidth);
                    const minutes = Math.floor(mouse.y / Look.hourHeight * 2) * 30;
                    const date = Dates.addDays(view.start, day);
                    view.host.newEvent(new Date(date.getFullYear(), date.getMonth(), date.getDate(), Math.floor(minutes / 60), minutes % 60), false);
                }
            }

            Item {
                id: blocks
                y: grid.topMargin
                width: grid.width
                height: 24 * Look.hourHeight

                Repeater {
                    model: view.timedLayout
                    EventBlock {
                        id: block
                        required property var modelData
                        event: modelData.event
                        selected: view.host.selectedKey === modelData.event.key
                        readonly property real slot: (view.columnWidth - 1) / modelData.columns
                        x: Look.gutter + modelData.day * view.columnWidth + 1 + modelData.column * slot + dragger.dx
                        y: modelData.top + dragger.dy
                        width: slot - 1
                        height: modelData.height - 1 + resizer.dh
                        z: dragger.active || resizer.active ? 10 : 0
                        opacity: dragger.active || resizer.active ? 0.85 : 1

                        // Moving it: by whole days across and quarters of an hour down.
                        MouseArea {
                            id: dragger
                            property real pressX
                            property real pressY
                            property real dx: 0
                            property real dy: 0
                            property bool active: false
                            anchors.fill: parent
                            anchors.bottomMargin: 6
                            preventStealing: true
                            cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
                            onPressed: mouse => {
                                // In the grid's own terms: the block moves under the pointer.
                                const at = mapToItem(blocks, mouse.x, mouse.y);
                                pressX = at.x;
                                pressY = at.y;
                                view.host.select(block.event);
                            }
                            onPositionChanged: mouse => {
                                if (block.event.readOnly)
                                    return;
                                const at = mapToItem(blocks, mouse.x, mouse.y);
                                const moveX = at.x - pressX;
                                const moveY = at.y - pressY;
                                if (!active && Math.abs(moveX) + Math.abs(moveY) < 4)
                                    return;
                                active = true;
                                const days = Math.round(moveX / view.columnWidth);
                                const minutes = view.snap(moveY / Look.hourHeight * 60);
                                dx = days * view.columnWidth;
                                dy = minutes / 60 * Look.hourHeight;
                            }
                            onReleased: {
                                if (active) {
                                    const days = Math.round(dx / view.columnWidth);
                                    const minutes = Math.round(dy / Look.hourHeight * 60);
                                    const moved = days * 86400000 + minutes * 60000;
                                    if (moved !== 0) {
                                        const e = block.event;
                                        const startAt = new Date(Dates.addDays(e.start, days).getTime() + minutes * 60000);
                                        const endAt = new Date(Dates.addDays(e.end, days).getTime() + minutes * 60000);
                                        view.host.change(e, { start: startAt, end: endAt });
                                    }
                                }
                                active = false;
                                dx = 0;
                                dy = 0;
                            }
                            onDoubleClicked: view.host.inspect(block.event, block)
                        }
                        // Its foot: its end, dragged.
                        MouseArea {
                            id: resizer
                            property real pressY
                            property real dh: 0
                            property bool active: false
                            enabled: !block.event.readOnly
                            width: parent.width
                            height: 6
                            anchors.bottom: parent.bottom
                            preventStealing: true
                            cursorShape: Qt.SizeVerCursor
                            onPressed: mouse => {
                                pressY = mapToItem(blocks, mouse.x, mouse.y).y;
                                view.host.select(block.event);
                            }
                            onPositionChanged: mouse => {
                                active = true;
                                const minutes = view.snap((mapToItem(blocks, mouse.x, mouse.y).y - pressY) / Look.hourHeight * 60);
                                dh = Math.max(Look.hourHeight / 4 - block.modelData.height, minutes / 60 * Look.hourHeight);
                            }
                            onReleased: {
                                if (active && dh !== 0) {
                                    const e = block.event;
                                    const endAt = new Date(e.end.getTime() + Math.round(dh / Look.hourHeight * 60) * 60000);
                                    view.host.change(e, { end: endAt });
                                }
                                active = false;
                                dh = 0;
                            }
                        }
                    }
                }
            }

            // Now: a red line over today, its time in red in the gutter.
            Item {
                id: nowLine
                property date now: new Date()
                readonly property int day: Dates.daysBetween(view.start, now)
                visible: day >= 0 && day < view.days
                y: grid.topMargin + (now.getHours() + now.getMinutes() / 60) * Look.hourHeight
                width: grid.width
                z: 20
                Timer {
                    interval: 30000
                    running: true
                    repeat: true
                    onTriggered: nowLine.now = new Date()
                }
                Rectangle {
                    x: Look.gutter + nowLine.day * view.columnWidth
                    width: view.columnWidth
                    height: 2
                    y: -1
                    color: Look.red
                }
                Rectangle {
                    x: Look.gutter + nowLine.day * view.columnWidth - 4
                    y: -4
                    width: 8
                    height: 8
                    radius: 4
                    color: Look.red
                }
                Rectangle {
                    x: Look.gutter - Look.hourEnd - nowText.implicitWidth - 3
                    y: -height / 2
                    width: nowText.implicitWidth + 6
                    height: 16
                    radius: 4
                    color: Tokens.colors.windowBackground
                    Text {
                        id: nowText
                        anchors.centerIn: parent
                        text: Dates.time(nowLine.now, Qt.locale())
                        color: Look.red
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
