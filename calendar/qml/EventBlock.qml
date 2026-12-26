import QtQuick
import WaveOS.Design
import WaveOSCalendar
import "Dates.js" as Dates

// An event as Day and Week draw it: a rounded block of its calendar's colour, pale with a
// bar of the colour down its left and its words in a deep shade of it, or, chosen, filled
// with the colour and its words white. Its title, and
// under it (when there is room) its time and place; an all-day event is one line.
Item {
    id: block

    required property var event
    property bool selected: false
    property bool compact: false

    readonly property color color: event.color || "#007aff"
    readonly property color words: selected ? "white" : Look.ink(color, Tokens.dark)

    Rectangle {
        anchors.fill: parent
        radius: Look.eventRadius
        color: block.selected ? block.color : Qt.tint(Tokens.colors.windowBackground, Look.tint(block.color, Tokens.dark))
    }
    Rectangle {
        visible: !block.selected && !block.compact
        x: 0
        width: Look.eventBar
        height: parent.height
        radius: 1.5
        color: block.color
    }

    Column {
        x: block.compact ? 6 : Look.eventTextX
        y: block.compact ? (parent.height - height) / 2 : 3
        width: parent.width - x - 4
        height: block.compact ? implicitHeight : parent.height - 4
        clip: true
        spacing: 0

        Text {
            width: parent.width
            text: block.event.title || "New Event"
            Accessible.role: Accessible.StaticText
            Accessible.name: text
            elide: Text.ElideRight
            wrapMode: block.compact || block.height < 34 ? Text.NoWrap : Text.Wrap
            maximumLineCount: block.compact ? 1 : 3
            color: block.words
            font.pixelSize: block.compact ? Look.eventLineSize : Look.eventSize
            font.weight: Font.DemiBold
        }
        // The time, after a small clock.
        Row {
            visible: !block.compact && !block.event.allDay && block.height >= 34
            width: parent.width
            opacity: 0.85
            spacing: 4
            SymbolIcon {
                id: clock
                anchors.verticalCenter: parent.verticalCenter
                size: 10
                source: Look.sym("clock")
                color: block.words
            }
            Text {
                width: parent.width - clock.width - parent.spacing
                elide: Text.ElideRight
                text: Dates.span(block.event.start, block.event.end, Qt.locale())
                color: block.words
                font.pixelSize: Look.eventSize
            }
        }
        Text {
            visible: !block.compact && block.event.location !== undefined && block.event.location !== "" && block.height >= 46
            width: parent.width
            elide: Text.ElideRight
            text: block.event.location || ""
            color: block.words
            opacity: 0.85
            font.pixelSize: Look.eventSize
        }
    }
}
