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
    readonly property color ink: dimmed ? WidgetMetrics.widgetDimInk : WidgetMetrics.widgetInk

    // The time zone it shows, chosen in its options ("Asia/Tokyo"); "" for this computer's.
    property string zone: ""
    // The time there: a date whose own hours and minutes are the zone's.
    readonly property date shown: zone !== ""
        ? new Date(now.getTime() + (WidgetData.offset(zone) + now.getTimezoneOffset() * 60) * 1000) : now

    readonly property real middle: WidgetMetrics.widgetSize / 2
    readonly property int seconds: shown.getSeconds()
    readonly property real minutes: shown.getMinutes() + seconds / 60
    readonly property real hours: shown.getHours() % 12 + minutes / 60

    width: WidgetMetrics.widgetSize
    height: WidgetMetrics.widgetSize

    Rectangle {
        anchors.centerIn: parent
        width: WidgetMetrics.clockFace
        height: WidgetMetrics.clockFace
        radius: width / 2
        color: clock.dimmed ? "transparent" : WidgetMetrics.clockFaceFill
    }

    Repeater {
        model: 60
        Rectangle {
            required property int index
            readonly property bool hour: index % 5 === 0
            width: hour ? WidgetMetrics.clockHourTickWidth : WidgetMetrics.clockMinuteTickWidth
            height: WidgetMetrics.clockTickLength
            x: clock.middle - width / 2
            y: clock.middle - WidgetMetrics.clockTickOuter
            color: hour ? clock.ink : clock.dimmed ? WidgetMetrics.widgetDimSecondary : WidgetMetrics.clockMinuteTick
            antialiasing: true
            transform: Rotation {
                origin.x: width / 2
                origin.y: WidgetMetrics.clockTickOuter
                angle: index * 6
            }
        }
    }

    Repeater {
        model: 12
        Text {
            required property int index
            readonly property real angle: (index + 1) * Math.PI / 6
            x: clock.middle + WidgetMetrics.clockNumberRadius * Math.sin(angle) - width / 2
            y: clock.middle - WidgetMetrics.clockNumberRadius * Math.cos(angle) - height / 2
            text: index + 1
            color: clock.ink
            font.pixelSize: WidgetMetrics.clockNumberSize
            font.weight: WidgetMetrics.clockNumberWeight
        }
    }

    // Another city's clock has its name's first letters on its face, between the middle
    // and the 6, where the figures leave room.
    Text {
        visible: clock.zone !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: clock.middle + 17
        text: WidgetData.cityOf(clock.zone).slice(0, 3).toUpperCase()
        color: clock.dimmed ? WidgetMetrics.widgetDimSecondary : WidgetMetrics.widgetWeekendInk
        font: WidgetMetrics.widgetLabelFont
    }

    // A hand pointing up from the middle, turned to its angle: the thin stem, then the bar.
    component Hand: Item {
        id: hand
        property real length
        property color ink

        Rectangle {
            x: -WidgetMetrics.clockStemWidth / 2
            y: -WidgetMetrics.clockStem - 1
            width: WidgetMetrics.clockStemWidth
            height: WidgetMetrics.clockStem + 1
            color: hand.ink
            antialiasing: true
        }
        Rectangle {
            x: -WidgetMetrics.clockHandWidth / 2
            y: -hand.length
            width: WidgetMetrics.clockHandWidth
            height: hand.length - WidgetMetrics.clockStem
            radius: width / 2
            color: hand.ink
            antialiasing: true
        }
    }

    Hand {
        x: clock.middle
        y: clock.middle
        length: WidgetMetrics.clockHourHand
        ink: clock.ink
        rotation: clock.hours * 30
    }
    Hand {
        x: clock.middle
        y: clock.middle
        length: WidgetMetrics.clockMinuteHand
        ink: clock.ink
        rotation: clock.minutes * 6
    }
    Rectangle {
        x: clock.middle - width / 2
        y: clock.middle - height / 2
        width: WidgetMetrics.clockHub * 2
        height: width
        radius: width / 2
        color: clock.ink
    }

    Item {
        x: clock.middle
        y: clock.middle
        rotation: clock.seconds * 6

        Rectangle {
            x: -WidgetMetrics.clockSecondWidth / 2
            y: -WidgetMetrics.clockSecondHand
            width: WidgetMetrics.clockSecondWidth
            height: WidgetMetrics.clockSecondHand + WidgetMetrics.clockSecondTail
            color: clock.dimmed ? clock.ink : WidgetMetrics.clockSecond
            antialiasing: true
        }
    }
    Rectangle {
        x: clock.middle - width / 2
        y: clock.middle - height / 2
        width: WidgetMetrics.clockSecondRing * 2
        height: width
        radius: width / 2
        color: clock.dimmed ? clock.ink : WidgetMetrics.clockSecond
        Rectangle {
            anchors.centerIn: parent
            width: WidgetMetrics.clockSecondPoint * 2
            height: width
            radius: width / 2
            color: clock.dimmed ? "transparent" : "#ffffff"
        }
    }
}
