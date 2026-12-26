pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// What Search found, as Calendar lists it at the right of the window: the events whose
// title, place or notes have the words, by date, each with its calendar's colour, its
// date and time. A click shows the event on its day.
Rectangle {
    id: results

    required property var host
    property string query

    readonly property var found: query.trim().length > 0 ? host.searchEvents(query) : []

    color: Tokens.colors.windowBackground

    Rectangle {
        width: 1
        height: parent.height
        color: Look.hourLine
    }

    Text {
        visible: results.found.length === 0
        anchors.centerIn: parent
        text: "No Results"
        color: Tokens.colors.labelsSecondary
        font.pixelSize: 15
    }

    ListView {
        anchors.fill: parent
        anchors.leftMargin: 1
        clip: true
        model: results.found
        topMargin: 6
        delegate: Item {
            id: result
            required property var modelData
            required property int index
            readonly property bool newDay: index === 0 || results.found[index - 1].dayText !== modelData.dayText
            width: ListView.view.width
            height: 46 + (newDay ? 26 : 0)
            Text {
                visible: result.newDay
                x: 14
                y: 8
                text: result.modelData.dayText
                color: Tokens.colors.labelsSecondary
                font.pixelSize: 11
                font.weight: Font.Bold
            }
            Item {
                y: result.newDay ? 26 : 0
                width: parent.width
                height: 46
            Rectangle {
                x: 8
                width: parent.width - 16
                height: parent.height - 4
                radius: 8
                color: press.pressed ? (Tokens.dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06)) : "transparent"
            }
            Rectangle {
                x: 16
                y: 9
                width: 4
                height: 28
                radius: 2
                color: result.modelData.color
            }
            Column {
                x: 28
                y: 6
                width: parent.width - x - 14
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: result.modelData.title || "New Event"
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: (result.modelData.allDay ? "All Day" : Dates.span(result.modelData.start, result.modelData.end, Qt.locale()))
                          + (result.modelData.location ? "  ·  " + result.modelData.location : "")
                    color: Tokens.colors.labelsSecondary
                    font.pixelSize: 11
                }
            }
            MouseArea {
                id: press
                anchors.fill: parent
                onClicked: results.host.reveal(result.modelData.uid, result.modelData.start)
            }
            }
        }
    }
}
