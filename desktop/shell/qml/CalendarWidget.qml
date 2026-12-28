import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The Calendar widget, as the design's: this month on a white card, its name in red
// capitals, the weekdays' first letters, and today on a red disc. Sundays are grey. The
// medium one has today's weekday, date and month at its left (the Date widget's face) and
// the month at its right, as the design's medium Calendar keeps its month to the right.
Item {
    id: calendar

    // Today; the desktop moves it on.
    property date now: new Date()
    property string size: "small"
    // In front of a window: all in white on the pale glass (Look.widgetDim*).
    property bool dimmed: false

    readonly property int year: now.getFullYear()
    readonly property int month: now.getMonth()
    // The day a week starts on where the machine is: 0 is Sunday.
    readonly property int weekStart: Qt.locale().firstDayOfWeek % 7
    // How many columns in from the start of its week the month's first day is.
    readonly property int lead: (new Date(year, month, 1).getDay() - weekStart + 7) % 7
    readonly property int days: new Date(year, month + 1, 0).getDate()
    readonly property int weeks: Math.ceil((lead + days) / 7)
    // A month of six weeks sets them a little closer, so the last still fits.
    readonly property real week: weeks > 5 ? WidgetMetrics.widgetCalendarWeek * 0.88 : WidgetMetrics.widgetCalendarWeek

    readonly property color red: dimmed ? WidgetMetrics.widgetDimInk : WidgetMetrics.widgetRed
    readonly property color dayInk: dimmed ? WidgetMetrics.widgetDimInk : WidgetMetrics.widgetDayInk
    readonly property color weekendInk: dimmed ? WidgetMetrics.widgetDimSecondary : WidgetMetrics.widgetWeekendInk

    width: WidgetMetrics.widgetWidth(size)
    height: WidgetMetrics.widgetHeight(size)

    DateWidget {
        visible: calendar.size === "medium"
        now: calendar.now
        dimmed: calendar.dimmed
    }

    Item {
        x: calendar.size === "medium" ? WidgetMetrics.widgetPitch : 0
        width: WidgetMetrics.widgetSize
        height: WidgetMetrics.widgetSize

        Text {
            id: title
            x: WidgetMetrics.widgetCalendarTitleLeft
            // Placed by the top of its capitals.
            y: WidgetMetrics.widgetCalendarTitleTop - (metrics.ascent - metrics.tightBoundingRect("H").height)
            text: Qt.locale().standaloneMonthName(calendar.month, Locale.LongFormat).toUpperCase()
            textFormat: Text.PlainText
            color: calendar.red
            font.pixelSize: D.Tokens.subheadlineEmphasized.pixelSize
            font.weight: Font.Bold
            font.letterSpacing: 0.2
            FontMetrics {
                id: metrics
                font: title.font
            }
        }

        Repeater {
            model: 7
            CalendarCell {
                required property int index
                readonly property int weekday: (index + calendar.weekStart) % 7
                column: index
                line: WidgetMetrics.widgetCalendarWeekdays
                text: Qt.locale().dayName(weekday, Locale.NarrowFormat)
                color: weekday === 0 ? calendar.weekendInk : calendar.dayInk
            }
        }

        Repeater {
            model: calendar.days
            Item {
                id: day
                required property int index
                readonly property int place: index + calendar.lead
                readonly property int column: place % 7
                readonly property int weekday: (column + calendar.weekStart) % 7
                readonly property bool today: index + 1 === calendar.now.getDate()
                readonly property real line: WidgetMetrics.widgetCalendarFirstWeek + Math.floor(place / 7) * calendar.week

                Rectangle {
                    visible: day.today
                    x: WidgetMetrics.widgetCalendarFirstColumn + day.column * WidgetMetrics.widgetCalendarColumn - width / 2
                    y: day.line - height / 2
                    width: WidgetMetrics.widgetCalendarToday
                    height: width
                    radius: width / 2
                    color: calendar.red
                }
                CalendarCell {
                    column: day.column
                    line: day.line
                    text: day.index + 1
                    // On the disc the day is cut out of it: white on red, dark on white.
                    color: day.today ? (calendar.dimmed ? Qt.rgba(0, 0, 0, 0.7) : "#ffffff")
                                     : day.weekday === 0 ? calendar.weekendInk : calendar.dayInk
                }
            }
        }
    }
}
