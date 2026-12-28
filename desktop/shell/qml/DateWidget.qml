import QtQuick
import WaveOS.Design as D
import WaveOSShell

// Today's date on a white card, as WaveOS's small Calendar widget that shows the day: the
// weekday in red capitals where the Calendar widget has the month's name, the day of the
// month large under it, and the month and year at the foot. The medium Calendar has it at
// its left.
Item {
    id: date

    property date now: new Date()
    // In front of a window: all in white on the pale glass (Look.widgetDim*).
    property bool dimmed: false

    width: WidgetMetrics.widgetSize
    height: WidgetMetrics.widgetSize

    Text {
        id: weekday
        x: WidgetMetrics.widgetCalendarTitleLeft
        y: WidgetMetrics.widgetCalendarTitleTop - (metrics.ascent - metrics.tightBoundingRect("H").height)
        text: Qt.locale().standaloneDayName(date.now.getDay(), Locale.LongFormat).toUpperCase()
        textFormat: Text.PlainText
        color: date.dimmed ? WidgetMetrics.widgetDimInk : WidgetMetrics.widgetRed
        font.pixelSize: D.Tokens.subheadlineEmphasized.pixelSize
        font.weight: Font.Bold
        font.letterSpacing: 0.2
        FontMetrics {
            id: metrics
            font: weekday.font
        }
    }
    Text {
        x: WidgetMetrics.widgetCalendarTitleLeft - 3
        anchors.top: weekday.bottom
        anchors.topMargin: -6
        text: date.now.getDate()
        textFormat: Text.PlainText
        color: date.dimmed ? WidgetMetrics.widgetDimInk : WidgetMetrics.widgetInk
        font.pixelSize: 64
        font.weight: Font.Normal
    }
    Text {
        x: WidgetMetrics.widgetCalendarTitleLeft
        y: parent.height - WidgetMetrics.widgetCalendarTitleTop - height + 4
        text: Qt.locale().standaloneMonthName(date.now.getMonth(), Locale.LongFormat) + " " + date.now.getFullYear()
        textFormat: Text.PlainText
        color: date.dimmed ? WidgetMetrics.widgetDimSecondary : WidgetMetrics.widgetWeekendInk
        font: D.Tokens.subheadlineEmphasized
    }
}
