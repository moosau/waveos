pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSClock

// The time of an alarm: the hour, the minutes and AM or PM
// (where the system's clock has them) as parts of one field, large; a part clicked is
// marked, and the arrow keys, the stepper beside it, the scroll wheel or typing its
// digits change it. Tab goes to the next part.
Row {
    id: picker

    property int hour: 7
    property int minute: 0
    // Twelve hours with AM and PM, as the system writes the time, or twenty-four.
    readonly property bool twelve: /[aA]/.test(Qt.locale().timeFormat(Locale.ShortFormat))
    property int part: 0
    property string typed: ""

    spacing: 10

    // One part of the field: the hour, the minutes, or AM/PM.
    component Part: Rectangle {
        id: partBox
        property int index
        property string text
        property bool marked: false
        signal picked(int index)
        signal stepped(int by)
        width: label.implicitWidth + 8
        height: 44
        radius: 5
        color: marked ? Tokens.colors.accent : "transparent"
        Text {
            id: label
            anchors.centerIn: parent
            text: partBox.text
            color: partBox.marked ? "white" : Tokens.colors.labelsPrimary
            font.pixelSize: 34
            font.weight: Font.Light
            font.features: { "tnum": 1 }
        }
        MouseArea {
            anchors.fill: parent
            onPressed: partBox.picked(partBox.index)
            onWheel: wheel => partBox.stepped(wheel.angleDelta.y > 0 ? 1 : -1)
        }
    }
    function pick(index) {
        part = index;
        typed = "";
        field.forceActiveFocus();
    }

    function change(by) {
        if (part === 0)
            hour = (hour + by + 24) % 24;
        else if (part === 1)
            minute = (minute + by + 60) % 60;
        else
            hour = (hour + 12) % 24;
    }
    function type(digit) {
        typed = (typed + digit).slice(-2);
        const n = parseInt(typed);
        if (part === 0) {
            if (twelve) {
                const h = n % 12 === 0 && n !== 12 ? (typed.length === 1 ? n : 12) : n;
                if (h >= 1 && h <= 12)
                    hour = (h % 12) + (hour >= 12 ? 12 : 0);
            } else if (n < 24) {
                hour = n;
            }
        } else if (part === 1 && n < 60) {
            minute = n;
        }
        if (typed.length === 2 && part < (twelve ? 2 : 1)) {
            part++;
            typed = "";
        }
    }

    Rectangle {
        id: field
        width: fieldRow.implicitWidth + 24
        height: 52
        radius: 8
        color: Tokens.colors.fieldFill !== undefined ? Tokens.colors.fieldFill : "transparent"
        border.width: 1
        border.color: Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.12)
        activeFocusOnTab: true
        focus: true

        Keys.onUpPressed: picker.change(1)
        Keys.onDownPressed: picker.change(-1)
        Keys.onLeftPressed: { picker.part = Math.max(0, picker.part - 1); picker.typed = ""; }
        Keys.onRightPressed: { picker.part = Math.min(picker.twelve ? 2 : 1, picker.part + 1); picker.typed = ""; }
        Keys.onPressed: event => {
            if (/^[0-9]$/.test(event.text)) {
                picker.type(event.text);
                event.accepted = true;
            } else if (picker.twelve && /^[aApP]$/.test(event.text)) {
                const pm = /[pP]/.test(event.text);
                if (pm !== picker.hour >= 12)
                    picker.hour = (picker.hour + 12) % 24;
                event.accepted = true;
            }
        }

        FocusRing {
            anchors.fill: parent
            radius: parent.radius
            visible: field.activeFocus
            color: Tokens.colors.accent
        }

        Row {
            id: fieldRow
            anchors.centerIn: parent
            spacing: 2

            Part {
                index: 0
                marked: field.activeFocus && picker.part === 0
                onPicked: index => picker.pick(index)
                onStepped: by => picker.change(by)
                text: picker.twelve ? String(picker.hour % 12 === 0 ? 12 : picker.hour % 12) : String(picker.hour).padStart(2, "0")
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ":"
                color: Tokens.colors.labelsPrimary
                font.pixelSize: 34
                font.weight: Font.Light
            }
            Part {
                index: 1
                marked: field.activeFocus && picker.part === 1
                onPicked: index => picker.pick(index)
                onStepped: by => picker.change(by)
                text: String(picker.minute).padStart(2, "0")
            }
            Item { width: 6; height: 1; visible: picker.twelve }
            Part {
                index: 2
                marked: field.activeFocus && picker.part === 2
                onPicked: index => picker.pick(index)
                onStepped: by => picker.change(by)
                visible: picker.twelve
                text: picker.hour >= 12 ? "PM" : "AM"
            }
        }
    }

    Stepper {
        anchors.verticalCenter: parent.verticalCenter
        style: Stepper.NoField
        from: -1000
        to: 1000
        value: 0
        onValueModified: {
            picker.change(value > 0 ? 1 : -1);
            value = 0;
        }
    }
}
