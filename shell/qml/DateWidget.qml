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

    width: Look.widgetSize
    height: Look.widgetSize

    Text {
        id: weekday
        x: Look.widgetCalendarTitleLeft
        y: Look.widgetCalendarTitleTop - (metrics.ascent - metrics.tightBoundingRect("H").height)
        text: Qt.locale().standaloneDayName(date.now.getDay(), Locale.LongFormat).toUpperCase()
        textFormat: Text.PlainText
        color: date.dimmed ? Look.widgetDimInk : Look.widgetRed
        font.pixelSize: D.Tokens.subheadlineEmphasized.pixelSize
        font.weight: Font.Bold
        font.letterSpacing: 0.2
        FontMetrics {
            id: metrics
            font: weekday.font
        }
    }
    Text {
        x: Look.widgetCalendarTitleLeft - 3
        anchors.top: weekday.bottom
        anchors.topMargin: -6
        text: date.now.getDate()
        textFormat: Text.PlainText
        color: date.dimmed ? Look.widgetDimInk : Look.widgetInk
        font.pixelSize: 64
        font.weight: Font.Normal
    }
    Text {
        x: Look.widgetCalendarTitleLeft
        y: parent.height - Look.widgetCalendarTitleTop - height + 4
        text: Qt.locale().standaloneMonthName(date.now.getMonth(), Locale.LongFormat) + " " + date.now.getFullYear()
        textFormat: Text.PlainText
        color: date.dimmed ? Look.widgetDimSecondary : Look.widgetWeekendInk
        font: D.Tokens.subheadlineEmphasized
    }
}
