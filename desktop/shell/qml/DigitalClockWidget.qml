import QtQuick
import WaveOS.Design as D
import WaveOSShell

// The time in figures on the darkened glass, with the weekday under it: the Clock widget
// for those who would rather read than look at hands. The medium one sets the time larger
// and has the whole date under it.
Item {
    id: digital

    property date now: new Date()
    property string size: "small"
    property bool dimmed: false
    // Whether the hours go to 12: the same answer the menu bar's clock gets.
    readonly property bool halves: Look.clockHalves
    readonly property bool medium: size === "medium"

    width: WidgetMetrics.widgetWidth(size)
    height: WidgetMetrics.widgetHeight(size)

    Column {
        anchors.centerIn: parent
        spacing: digital.medium ? 2 : 0

        // The medium one has AM or PM beside the time, smaller.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Text {
                id: time
                text: Look.clockTime(digital.now)
                textFormat: Text.PlainText
                color: digital.dimmed ? WidgetMetrics.widgetDimInk : "#ffffff"
                font.pixelSize: digital.medium ? 72 : 46
                font.weight: Font.DemiBold
            }
            Text {
                visible: digital.medium && digital.halves
                anchors.baseline: time.baseline
                text: Qt.formatTime(digital.now, "AP")
                textFormat: Text.PlainText
                color: digital.dimmed ? WidgetMetrics.widgetDimInk : "#ffffff"
                font.pixelSize: 24
                font.weight: Font.DemiBold
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: digital.medium
                ? Qt.formatDate(digital.now, "dddd, d MMMM")
                : (digital.halves ? Qt.formatTime(digital.now, "AP") + "  " : "")
                  + Qt.locale().standaloneDayName(digital.now.getDay(), Locale.LongFormat)
            textFormat: Text.PlainText
            color: digital.dimmed ? WidgetMetrics.widgetDimSecondary : Qt.rgba(1, 1, 1, 0.75)
            font: D.Tokens.bodyEmphasized
        }
    }
}
