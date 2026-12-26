pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// The month at the foot of Calendar's sidebar: its name between the arrows that go a month
// back and on, the weekdays' letters, and six weeks of days, those of the months either
// side grey, today on a red disc, the weekends grey. A day
// clicked is shown in the view.
Item {
    id: mini

    required property var host
    // The month shown; it follows the view until the arrows move it.
    property date month: new Date(host.focusDate.getFullYear(), host.focusDate.getMonth(), 1)
    readonly property date first: Dates.startOfWeek(month, host.weekStart)

    Connections {
        target: mini.host
        function onFocusDateChanged() {
            mini.month = new Date(mini.host.focusDate.getFullYear(), mini.host.focusDate.getMonth(), 1);
        }
    }

    readonly property real leftEdge: Look.miniFirstColumn - Look.miniColumn / 2

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.miniTitle - height / 2
        text: Qt.locale().standaloneMonthName(mini.month.getMonth(), Locale.LongFormat) + " " + mini.month.getFullYear()
        color: Tokens.colors.labelsSecondary
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }
    Repeater {
        model: [-1, 1]
        Item {
            id: arrow
            required property int modelData
            x: (modelData < 0 ? Look.miniArrowLeft : Look.miniArrowRight) - width / 2
            y: Look.miniArrowY - height / 2
            width: 24
            height: 24
            Glyph {
                anchors.centerIn: parent
                name: arrow.modelData < 0 ? "chevronLeft" : "chevronRight"
                size: 13
                weight: Font.Normal
                color: Tokens.colors.labelsSecondary
            }
            MouseArea {
                anchors.fill: parent
                onClicked: mini.month = Dates.addMonths(mini.month, arrow.modelData)
            }
        }
    }

    Repeater {
        model: 7
        Text {
            required property int index
            x: mini.leftEdge + (index + 0.5) * Look.miniColumn - width / 2
            y: Look.miniWeekdays - height / 2
            text: Qt.locale().dayName((index + mini.host.weekStart) % 7, Locale.NarrowFormat)
            color: Tokens.colors.labelsSecondary
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }

    Repeater {
        model: 42
        Item {
            id: day
            required property int index
            readonly property date date: Dates.addDays(mini.first, index)
            readonly property bool inMonth: date.getMonth() === mini.month.getMonth()
            readonly property bool weekend: Dates.weekend(date)
            readonly property bool isToday: Dates.sameDay(date, mini.host.today)
            x: mini.leftEdge + (index % 7) * Look.miniColumn
            y: Look.miniFirstWeek + Math.floor(index / 7) * Look.miniWeek - Look.miniWeek / 2
            width: Look.miniColumn
            height: Look.miniWeek

            Rectangle {
                anchors.centerIn: parent
                width: Look.miniToday
                height: Look.miniToday
                radius: width / 2
                visible: day.isToday
                color: Look.red
            }
            Text {
                anchors.centerIn: parent
                text: day.date.getDate()
                color: day.isToday ? "white" : !day.inMonth ? Tokens.colors.labelsTertiary
                       : day.weekend ? Tokens.colors.labelsSecondary : Tokens.colors.labelsPrimary
                font.pixelSize: Look.miniSize
                font.weight: day.isToday ? Font.DemiBold : Font.Medium
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    mini.host.focusDate = Dates.startOfDay(day.date);
                    if (mini.host.mode === 3)
                        mini.host.setMode(0);
                }
            }
        }
    }
}
