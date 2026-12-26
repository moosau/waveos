import QtQuick
import WaveOS.Design as D
import WaveOSShell

// A letter or a day of the Calendar widget in its column, centred on a line.
Text {
    property int column
    property real line
    x: Look.widgetCalendarFirstColumn + column * Look.widgetCalendarColumn - width / 2
    y: line - height / 2
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    font.pixelSize: D.Tokens.subheadlineEmphasized.pixelSize
    font.weight: Look.widgetCalendarWeight
}
