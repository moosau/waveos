pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import WaveOS.Design
import WaveOSClock

// Stopwatch: the time, to the hundredth of a second, in large digits or on a stopwatch's
// face (View ▸ Show Analog or Digital, or a click on it); Lap and Start at its sides, Reset
// and Stop while it runs; and the laps under them, the latest first, the fastest in green
// and the slowest in red once there are three. It keeps going with the window closed, and
// the Clock quit: its start and its laps are in the settings.
Item {
    id: page

    required property var prefs

    readonly property bool running: prefs.swRunning
    property real now: Date.now()
    readonly property real elapsed: prefs.swAccumulated + (running ? Math.max(0, now - prefs.swStartedAt) : 0)
    readonly property var laps: {
        try {
            return JSON.parse(prefs.swLaps);
        } catch (e) {
            return [];
        }
    }
    readonly property real lapsTotal: laps.reduce((a, b) => a + b, 0)
    readonly property real currentLap: elapsed - lapsTotal

    Timer {
        interval: 16
        repeat: true
        running: page.running && page.visible
        onTriggered: page.now = Date.now()
    }

    function startStop() {
        now = Date.now();
        if (running) {
            prefs.swAccumulated = elapsed;
            prefs.swRunning = false;
        } else {
            prefs.swStartedAt = now;
            prefs.swRunning = true;
        }
    }
    function lapReset() {
        if (running) {
            now = Date.now();
            const list = laps.slice();
            list.push(currentLap);
            prefs.swLaps = JSON.stringify(list);
        } else {
            prefs.swAccumulated = 0;
            prefs.swLaps = "[]";
        }
    }

    // 01:23.45; an hour or more, 1:01:23.45.
    function format(ms) {
        const hundredths = Math.floor(ms / 10) % 100;
        const seconds = Math.floor(ms / 1000) % 60;
        const minutes = Math.floor(ms / 60000) % 60;
        const hours = Math.floor(ms / 3600000);
        const two = n => String(n).padStart(2, "0");
        return (hours > 0 ? hours + ":" : "") + two(minutes) + ":" + two(seconds) + "." + two(hundredths);
    }

    readonly property int fastest: laps.length >= 2 ? laps.indexOf(Math.min(...laps)) : -1
    readonly property int slowest: laps.length >= 2 ? laps.indexOf(Math.max(...laps)) : -1

    Item {
        id: display
        x: 0
        y: 24
        width: parent.width
        height: Math.min(parent.height * 0.48, 320)

        Text {
            anchors.centerIn: parent
            visible: !page.prefs.swAnalog
            text: page.format(page.elapsed)
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Look.stopwatchDigitsSize
            font.weight: Font.Light
            font.features: { "tnum": 1 }
        }

        // The analog stopwatch: a dial of sixty seconds with the lap's hand in blue and the
        // time's in orange, and a small dial of thirty minutes in its upper half.
        Item {
            id: dial
            anchors.centerIn: parent
            visible: page.prefs.swAnalog
            width: parent.height
            height: parent.height
            readonly property real r: width / 2

            Repeater {
                model: 240
                Rectangle {
                    required property int index
                    readonly property bool major: index % 20 === 0
                    readonly property bool mid: index % 4 === 0
                    x: dial.r - width / 2
                    y: 0
                    width: major || mid ? 1.5 : 1
                    height: major ? 12 : mid ? 8 : 5
                    color: major || mid ? Tokens.colors.labelsPrimary : Tokens.colors.labelsTertiary
                    transform: Rotation { origin.x: width / 2; origin.y: dial.r; angle: index * 1.5 }
                }
            }
            Repeater {
                model: 12
                Text {
                    required property int index
                    readonly property real a: (index + 1) * Math.PI / 6
                    x: dial.r + Math.sin(a) * (dial.r - 30) - width / 2
                    y: dial.r - Math.cos(a) * (dial.r - 30) - height / 2
                    text: (index + 1) * 5
                    color: Tokens.colors.labelsPrimary
                    font.pixelSize: 16
                }
            }
            // The minutes' small dial.
            Item {
                id: small
                x: dial.r - width / 2
                y: dial.r * 0.42
                width: dial.width * 0.26
                height: width
                readonly property real r: width / 2
                Repeater {
                    model: 30
                    Rectangle {
                        required property int index
                        x: small.r - width / 2
                        width: 1
                        height: index % 5 === 0 ? 6 : 3
                        color: Tokens.colors.labelsSecondary
                        transform: Rotation { origin.x: width / 2; origin.y: small.r; angle: index * 12 }
                    }
                }
                Rectangle {
                    x: small.r - width / 2
                    y: small.r * 0.15
                    width: 2
                    height: small.r * 0.85
                    radius: 1
                    color: Look.pauseOrange
                    antialiasing: true
                    transform: Rotation { origin.x: 1; origin.y: small.r * 0.85; angle: (page.elapsed / 60000 % 30) * 12 }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: dial.r * 1.25
                text: page.format(page.elapsed)
                color: Tokens.colors.labelsPrimary
                font.pixelSize: 20
                font.features: { "tnum": 1 }
            }
            Repeater {
                // The lap's hand (blue, once there are laps) and the time's (orange).
                model: [
                    { shown: page.laps.length > 0, ink: Tokens.colors.accent, angle: (page.currentLap / 1000 % 60) * 6 },
                    { shown: true, ink: Look.pauseOrange, angle: (page.elapsed / 1000 % 60) * 6 }
                ]
                Rectangle {
                    id: hand
                    required property var modelData
                    visible: modelData.shown
                    x: dial.r - width / 2
                    y: 10
                    width: 2
                    height: dial.r - 10 + 18
                    radius: 1
                    antialiasing: true
                    color: modelData.ink
                    transform: Rotation { origin.x: hand.width / 2; origin.y: dial.r - 10; angle: hand.modelData.angle }
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: 8
                radius: 4
                color: Look.pauseOrange
            }
        }

        ActionArea {
            label: qsTr("Switch stopwatch display")
            anchors.fill: undefined
            anchors.centerIn: parent
            width: page.prefs.swAnalog ? dial.width : 420
            height: parent.height
            onClicked: page.prefs.swAnalog = !page.prefs.swAnalog
        }
    }

    RoundButton {
        x: Look.pageMargin * 2
        y: display.y + display.height + 10
        text: page.running ? "Lap" : "Reset"
        enabled: page.running || page.elapsed > 0
        onClicked: page.lapReset()
    }
    RoundButton {
        x: parent.width - width - Look.pageMargin * 2
        y: display.y + display.height + 10
        text: page.running ? "Stop" : "Start"
        tint: page.running ? Look.stopRed : Look.startGreen
        onClicked: page.startStop()
    }

    ListView {
        id: lapList
        x: Look.pageMargin * 2
        y: display.y + display.height + 10 + Look.roundButton + 16
        width: parent.width - 2 * x
        height: parent.height - y - 12
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        QQC.ScrollBar.vertical: ScrollBar {}
        // The lap under way first, then the others from the latest.
        model: page.elapsed > 0 || page.laps.length > 0 ? page.laps.length + 1 : 0

        delegate: Item {
            id: lapRow
            required property int index
            readonly property int lap: page.laps.length - index
            readonly property real time: index === 0 ? page.currentLap : page.laps[lap]
            readonly property color ink: index > 0 && page.laps.length >= 3 && lap === page.fastest ? Look.startGreen
                                       : index > 0 && page.laps.length >= 3 && lap === page.slowest ? Look.stopRed
                                       : Tokens.colors.labelsPrimary
            width: ListView.view.width
            height: 36
            Rectangle {
                anchors.top: parent.top
                width: parent.width
                height: 1
                color: Qt.rgba(0.5, 0.5, 0.5, 0.25)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Lap " + (lapRow.lap + 1)
                color: lapRow.ink
                font.pixelSize: Tokens.title3Regular.pixelSize
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: page.format(lapRow.time)
                color: lapRow.ink
                font.pixelSize: Tokens.title3Regular.pixelSize
                font.features: { "tnum": 1 }
            }
        }
    }
}
