pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// Year: the twelve months in four columns, this month's name in red, today on a red disc,
// and the days with events on a pale wash that deepens with how many there are (a heat
// map, in the accent here). A click chooses a day;
// a double click opens it in Day.
Item {
    id: view

    required property var host

    readonly property int year: host.focusDate.getFullYear()
    readonly property var events: host.eventsBetween(new Date(year, 0, 1), new Date(year + 1, 0, 1))
    // How many events each day of the year has, by "month-day".
    readonly property var counts: {
        const counts = {};
        for (const e of events) {
            let day = Dates.startOfDay(e.start);
            const last = new Date(Math.max(e.start.getTime(), e.end.getTime() - 1));
            for (let i = 0; i < 366 && day <= last; i++) {
                if (day.getFullYear() === year) {
                    const key = day.getMonth() + "-" + day.getDate();
                    counts[key] = (counts[key] || 0) + 1;
                }
                day = Dates.addDays(day, 1);
            }
        }
        return counts;
    }

    readonly property real monthWidth: (width - 24) / Look.yearColumns
    readonly property real monthHeight: (height - 12) / (12 / Look.yearColumns)

    Repeater {
        model: 12
        Item {
            id: month
            required property int index
            readonly property date first: new Date(view.year, index, 1)
            readonly property date gridStart: Dates.startOfWeek(first, view.host.weekStart)
            readonly property bool current: view.year === view.host.today.getFullYear() && index === view.host.today.getMonth()
            readonly property real cell: Math.min((width - 16) / 7, (height - 44) / 7)
            x: 12 + (index % Look.yearColumns) * view.monthWidth
            y: Math.floor(index / Look.yearColumns) * view.monthHeight
            width: view.monthWidth
            height: view.monthHeight

            Text {
                x: 8 + (month.width - 16 - 7 * month.cell) / 2
                y: 4
                text: Qt.locale().standaloneMonthName(month.index, Locale.LongFormat)
                color: month.current ? Look.red : Tokens.colors.labelsPrimary
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }
            Repeater {
                model: 7
                Text {
                    required property int index
                    x: 8 + (month.width - 16 - 7 * month.cell) / 2 + (index + 0.5) * month.cell - width / 2
                    y: 30
                    text: Qt.locale().dayName((index + view.host.weekStart) % 7, Locale.NarrowFormat)
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: 10
                }
            }
            Repeater {
                model: 42
                Item {
                    id: day
                    required property int index
                    readonly property date date: Dates.addDays(month.gridStart, index)
                    readonly property bool inMonth: date.getMonth() === month.index
                    readonly property bool isToday: Dates.sameDay(date, view.host.today)
                    readonly property int count: inMonth ? (view.counts[date.getMonth() + "-" + date.getDate()] || 0) : 0
                    readonly property bool chosen: Dates.sameDay(date, view.host.focusDate)
                    visible: inMonth
                    x: 8 + (month.width - 16 - 7 * month.cell) / 2 + (index % 7) * month.cell
                    y: 46 + Math.floor(index / 7) * month.cell
                    width: month.cell
                    height: month.cell

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) - 2
                        height: width
                        radius: width / 2
                        visible: day.isToday || day.count > 0 || day.chosen
                        color: day.isToday ? Look.red
                             : day.chosen ? (Tokens.dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.1))
                             : Qt.rgba(Tokens.colors.accent.r, Tokens.colors.accent.g, Tokens.colors.accent.b, Math.min(0.45, 0.12 + 0.08 * day.count))
                    }
                    Text {
                        anchors.centerIn: parent
                        text: day.date.getDate()
                        color: day.isToday ? "white" : Tokens.colors.labelsPrimary
                        font.pixelSize: 11
                        font.weight: day.isToday ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: view.host.focusDate = Dates.startOfDay(day.date)
                        onDoubleClicked: view.host.showDay(day.date)
                    }
                }
            }
        }
    }
}
