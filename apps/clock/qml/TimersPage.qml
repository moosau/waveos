pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import WaveOS.Design
import WaveOSClock

// Timers: at the top a new timer's hours, minutes and seconds (each part clicked, then
// the arrow keys, the scroll wheel or digits change it), the presets under them, its label
// and sound, and Start; then the timers running, several at once, each a ring that
// empties (TimerCard); and the recent ones, each started again with a click. A timer goes
// off with the Clock closed (Timers, in C++): a notification with Stop and Repeat, and its
// sound until it is answered.
Item {
    id: page

    property int hours: 0
    property int minutes: 5
    property int seconds: 0
    property int part: 1
    property string typed: ""
    property real now: Date.now()

    readonly property int duration: hours * 3600 + minutes * 60 + seconds

    function startNew() {
        if (duration <= 0)
            return;
        const sounds = alarms.sounds;
        timers.start(duration, label.text, sounds.length > 0 ? sounds[sound.currentIndex].name : "");
        label.text = "";
    }
    function change(by) {
        if (part === 0)
            hours = (hours + by + 24) % 24;
        else if (part === 1)
            minutes = (minutes + by + 60) % 60;
        else
            seconds = (seconds + by + 60) % 60;
    }
    function type(digit) {
        typed = (typed + digit).slice(-2);
        const n = parseInt(typed);
        if (part === 0 && n < 24)
            hours = n;
        else if (part === 1 && n < 60)
            minutes = n;
        else if (part === 2 && n < 60)
            seconds = n;
        if (typed.length === 2 && part < 2) {
            part++;
            typed = "";
        }
    }
    function preset(totalSeconds) {
        hours = Math.floor(totalSeconds / 3600);
        minutes = Math.floor(totalSeconds / 60) % 60;
        seconds = totalSeconds % 60;
    }
    function describe(totalSeconds) {
        const h = Math.floor(totalSeconds / 3600);
        const m = Math.floor(totalSeconds / 60) % 60;
        const s = totalSeconds % 60;
        const parts = [];
        if (h > 0) parts.push(h + " hr");
        if (m > 0) parts.push(m + " min");
        if (s > 0) parts.push(s + " sec");
        return parts.join(" ");
    }

    Timer {
        interval: 200
        repeat: true
        running: page.visible && timers.timers.length > 0
        onTriggered: page.now = Date.now()
    }

    Flickable {
        id: scroller
        anchors.fill: parent
        contentHeight: column.height + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        QQC.ScrollBar.vertical: ScrollBar {}

        Column {
            id: column
            x: Look.pageMargin
            y: 20
            width: parent.width - 2 * Look.pageMargin
            spacing: 18

            // The new timer's duration, large.
            Rectangle {
                id: field
                anchors.horizontalCenter: parent.horizontalCenter
                width: digits.implicitWidth + 40
                height: 84
                radius: 14
                color: Tokens.dark ? Look.cardDark : Look.cardLight
                activeFocusOnTab: true
                focus: true
                Keys.onUpPressed: page.change(1)
                Keys.onDownPressed: page.change(-1)
                Keys.onLeftPressed: { page.part = Math.max(0, page.part - 1); page.typed = ""; }
                Keys.onRightPressed: { page.part = Math.min(2, page.part + 1); page.typed = ""; }
                Keys.onReturnPressed: page.startNew()
                Keys.onEnterPressed: page.startNew()
                Keys.onPressed: event => {
                    if (/^[0-9]$/.test(event.text)) {
                        page.type(event.text);
                        event.accepted = true;
                    }
                }
                Row {
                    id: digits
                    anchors.centerIn: parent
                    spacing: 0
                    Repeater {
                        model: [["hours", "hr"], ["minutes", "min"], ["seconds", "sec"]]
                        Row {
                            id: partRow
                            required property var modelData
                            required property int index
                            spacing: 2
                            Rectangle {
                                width: num.implicitWidth + 10
                                height: 60
                                radius: 8
                                anchors.verticalCenter: parent.verticalCenter
                                color: field.activeFocus && page.part === partRow.index ? Tokens.colors.accent : "transparent"
                                Text {
                                    id: num
                                    anchors.centerIn: parent
                                    text: String(page[partRow.modelData[0]]).padStart(2, "0")
                                    color: field.activeFocus && page.part === partRow.index ? "white" : Tokens.colors.labelsPrimary
                                    font.pixelSize: 48
                                    font.weight: Font.Light
                                    font.features: { "tnum": 1 }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onPressed: {
                                        page.part = partRow.index;
                                        page.typed = "";
                                        field.forceActiveFocus();
                                    }
                                    onWheel: wheel => {
                                        page.part = partRow.index;
                                        page.change(wheel.angleDelta.y > 0 ? 1 : -1);
                                    }
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: partRow.modelData[1]
                                color: Tokens.colors.labelsSecondary
                                font.pixelSize: Tokens.title3Regular.pixelSize
                                rightPadding: 14
                            }
                        }
                    }
                }
            }

            // The presets.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                Repeater {
                    model: [60, 180, 300, 600, 900, 1800, 3600]
                    PushButton {
                        required property int modelData
                        text: modelData >= 3600 ? "1 hr" : (modelData / 60) + " min"
                        onClicked: page.preset(modelData)
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                TextField {
                    id: label
                    width: 200
                    anchors.verticalCenter: parent.verticalCenter
                    placeholderText: "Label"
                    onAccepted: page.startNew()
                }
                PopUpButton {
                    id: sound
                    width: 140
                    anchors.verticalCenter: parent.verticalCenter
                    model: alarms.sounds.map(s => s.name)
                }
                RoundButton {
                    width: 60
                    height: 60
                    text: "Start"
                    tint: Look.startGreen
                    enabled: page.duration > 0
                    onClicked: page.startNew()
                }
            }

            // The timers under way.
            Flow {
                width: parent.width
                spacing: 16
                Repeater {
                    model: timers.timers
                    TimerCard {
                        required property var modelData
                        timer: modelData
                        now: page.now
                    }
                }
            }

            Text {
                visible: timers.recents.length > 0
                text: "Recents"
                color: Tokens.colors.labelsPrimary
                font.pixelSize: Tokens.title3Regular.pixelSize
                font.weight: Font.Bold
            }
            Column {
                width: parent.width
                Repeater {
                    model: timers.recents
                    Item {
                        id: recent
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: 52
                        Rectangle {
                            anchors.top: parent.top
                            width: parent.width
                            height: 1
                            color: Qt.rgba(0.5, 0.5, 0.5, 0.25)
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: {
                                    const s = recent.modelData.duration;
                                    const two = n => String(n).padStart(2, "0");
                                    return (s >= 3600 ? Math.floor(s / 3600) + ":" + two(Math.floor(s / 60) % 60) : Math.floor(s / 60)) + ":" + two(s % 60);
                                }
                                color: Tokens.colors.labelsPrimary
                                font.pixelSize: Tokens.title1Regular.pixelSize
                                font.weight: Font.Light
                                font.features: { "tnum": 1 }
                            }
                            Text {
                                text: recent.modelData.label || page.describe(recent.modelData.duration)
                                color: Tokens.colors.labelsSecondary
                                font.pixelSize: Tokens.calloutRegular.pixelSize
                            }
                        }
                        RoundButton {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            text: "▶"
                            tint: Look.startGreen
                            onClicked: timers.start(recent.modelData.duration, recent.modelData.label || "", recent.modelData.sound || "")
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.rightMargin: 48
                            acceptedButtons: Qt.LeftButton
                            onClicked: page.preset(recent.modelData.duration)
                        }
                    }
                }
            }
        }
    }
}
