import QtQuick
import WaveOSShell

// The Clock widget, as the design's small one: a white face on the darkened glass, sixty
// marks, the hours' figures, black hands with thin stems and an orange second hand.
Item {
    id: clock

    // The time shown; the desktop moves it on every second.
    property date now: new Date()
    // In front of a window: no face of its own, and all in white (Look.widgetDim*).
    property bool dimmed: false
    readonly property color ink: dimmed ? Look.widgetDimInk : Look.widgetInk

    // The time zone it shows, chosen in its options ("Asia/Tokyo"); "" for this computer's.
    property string zone: ""
    // The time there: a date whose own hours and minutes are the zone's.
    readonly property date shown: zone !== ""
        ? new Date(now.getTime() + (WidgetData.offset(zone) + now.getTimezoneOffset() * 60) * 1000) : now

    readonly property real middle: Look.widgetSize / 2
    readonly property int seconds: shown.getSeconds()
    readonly property real minutes: shown.getMinutes() + seconds / 60
    readonly property real hours: shown.getHours() % 12 + minutes / 60

    width: Look.widgetSize
    height: Look.widgetSize

    Rectangle {
        anchors.centerIn: parent
        width: Look.clockFace
        height: Look.clockFace
        radius: width / 2
        color: clock.dimmed ? "transparent" : Look.clockFaceFill
    }

    Repeater {
        model: 60
        Rectangle {
            required property int index
            readonly property bool hour: index % 5 === 0
            width: hour ? Look.clockHourTickWidth : Look.clockMinuteTickWidth
            height: Look.clockTickLength
            x: clock.middle - width / 2
            y: clock.middle - Look.clockTickOuter
            color: hour ? clock.ink : clock.dimmed ? Look.widgetDimSecondary : Look.clockMinuteTick
            antialiasing: true
            transform: Rotation {
                origin.x: width / 2
                origin.y: Look.clockTickOuter
                angle: index * 6
            }
        }
    }

    Repeater {
        model: 12
        Text {
            required property int index
            readonly property real angle: (index + 1) * Math.PI / 6
            x: clock.middle + Look.clockNumberRadius * Math.sin(angle) - width / 2
            y: clock.middle - Look.clockNumberRadius * Math.cos(angle) - height / 2
            text: index + 1
            color: clock.ink
            font.pixelSize: Look.clockNumberSize
            font.weight: Look.clockNumberWeight
        }
    }

    // Another city's clock has its name's first letters on its face, between the middle
    // and the 6, where the figures leave room.
    Text {
        visible: clock.zone !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: clock.middle + 17
        text: WidgetData.cityOf(clock.zone).slice(0, 3).toUpperCase()
        color: clock.dimmed ? Look.widgetDimSecondary : Look.widgetWeekendInk
        font: Look.widgetLabelFont
    }

    // A hand pointing up from the middle, turned to its angle: the thin stem, then the bar.
    component Hand: Item {
        id: hand
        property real length
        property color ink

        Rectangle {
            x: -Look.clockStemWidth / 2
            y: -Look.clockStem - 1
            width: Look.clockStemWidth
            height: Look.clockStem + 1
            color: hand.ink
            antialiasing: true
        }
        Rectangle {
            x: -Look.clockHandWidth / 2
            y: -hand.length
            width: Look.clockHandWidth
            height: hand.length - Look.clockStem
            radius: width / 2
            color: hand.ink
            antialiasing: true
        }
    }

    Hand {
        x: clock.middle
        y: clock.middle
        length: Look.clockHourHand
        ink: clock.ink
        rotation: clock.hours * 30
    }
    Hand {
        x: clock.middle
        y: clock.middle
        length: Look.clockMinuteHand
        ink: clock.ink
        rotation: clock.minutes * 6
    }
    Rectangle {
        x: clock.middle - width / 2
        y: clock.middle - height / 2
        width: Look.clockHub * 2
        height: width
        radius: width / 2
        color: clock.ink
    }

    Item {
        x: clock.middle
        y: clock.middle
        rotation: clock.seconds * 6

        Rectangle {
            x: -Look.clockSecondWidth / 2
            y: -Look.clockSecondHand
            width: Look.clockSecondWidth
            height: Look.clockSecondHand + Look.clockSecondTail
            color: clock.dimmed ? clock.ink : Look.clockSecond
            antialiasing: true
        }
    }
    Rectangle {
        x: clock.middle - width / 2
        y: clock.middle - height / 2
        width: Look.clockSecondRing * 2
        height: width
        radius: width / 2
        color: clock.dimmed ? clock.ink : Look.clockSecond
        Rectangle {
            anchors.centerIn: parent
            width: Look.clockSecondPoint * 2
            height: width
            radius: width / 2
            color: clock.dimmed ? "transparent" : "#ffffff"
        }
    }
}
