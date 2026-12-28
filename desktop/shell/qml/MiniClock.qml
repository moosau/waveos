import QtQuick
import WaveOSShell

// One of the World Clock widget's small clock faces, as the design draws them: white by day
// and black at night (from six to six), twelve marks, black or white hands and the orange
// second hand, all in proportion to its size.
Item {
    id: face

    property real diameter: 60
    property int hours: 0
    property int minutes: 0
    property int seconds: 0
    // In front of a window: no face of its own, and all in white.
    property bool dimmed: false

    readonly property bool night: hours < 6 || hours >= 18
    // The face is white by day and black at night in Light and Dark alike, so its ink is
    // its own, not the look's.
    readonly property color ink: dimmed ? WidgetMetrics.widgetDimInk : night ? "#ffffff" : "#1c1c1e"
    readonly property real middle: diameter / 2

    width: diameter
    height: diameter

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: face.dimmed ? "transparent" : face.night ? "#1c1c1e" : "#ffffff"
        border.width: face.dimmed ? 1 : 0
        border.color: WidgetMetrics.widgetDimSecondary
    }
    Repeater {
        model: 12
        Rectangle {
            required property int index
            width: Math.max(1, face.diameter * 0.022)
            height: face.diameter * 0.075
            x: face.middle - width / 2
            y: face.diameter * 0.06
            color: face.ink
            opacity: index % 3 === 0 ? 1 : 0.5
            antialiasing: true
            transform: Rotation {
                origin.x: width / 2
                origin.y: face.middle - face.diameter * 0.06
                angle: index * 30
            }
        }
    }
    // The hour hand, the minute hand and the second hand, each pointing up from the middle
    // and turned to its angle.
    Item {
        x: face.middle
        y: face.middle
        rotation: (face.hours % 12 + face.minutes / 60) * 30
        Rectangle {
            x: -width / 2
            y: -height
            width: Math.max(2, face.diameter * 0.05)
            height: face.diameter * 0.26
            radius: width / 2
            color: face.ink
            antialiasing: true
        }
    }
    Item {
        x: face.middle
        y: face.middle
        rotation: (face.minutes + face.seconds / 60) * 6
        Rectangle {
            x: -width / 2
            y: -height
            width: Math.max(1.5, face.diameter * 0.04)
            height: face.diameter * 0.40
            radius: width / 2
            color: face.ink
            antialiasing: true
        }
    }
    Item {
        x: face.middle
        y: face.middle
        rotation: face.seconds * 6
        Rectangle {
            x: -width / 2
            y: -face.diameter * 0.43
            width: 1
            height: face.diameter * 0.52
            color: face.dimmed ? face.ink : WidgetMetrics.clockSecond
            antialiasing: true
        }
    }
    Rectangle {
        x: face.middle - width / 2
        y: face.middle - height / 2
        width: Math.max(4, face.diameter * 0.07)
        height: width
        radius: width / 2
        color: face.dimmed ? face.ink : WidgetMetrics.clockSecond
    }
}
