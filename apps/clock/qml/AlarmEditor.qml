pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSClock

// An alarm's sheet, for a new one (+) or one clicked in the list: its time, the days it
// repeats on (none: once), its label, its sound and whether it can be snoozed; Save,
// Cancel, and for one already there, Delete.
Sheet {
    id: editor

    // The alarm being changed, or an empty object for a new one.
    property var alarm: ({})
    readonly property bool isNew: !alarm.id
    property var days: []

    function edit(existing) {
        alarm = existing || {};
        const now = new Date();
        picker.hour = existing ? existing.hour : (now.getHours() + 1) % 24;
        picker.minute = existing ? existing.minute : 0;
        picker.part = 0;
        days = existing && existing.days ? existing.days.slice() : [];
        label.text = existing ? existing.label || "" : "";
        const sounds = alarms.sounds.map(s => s.name);
        sound.currentIndex = Math.max(0, sounds.indexOf(existing ? existing.sound : ""));
        snooze.checked = existing ? existing.snooze !== false : true;
        open();
    }
    function save() {
        alarms.save({
            id: alarm.id || "",
            hour: picker.hour,
            minute: picker.minute,
            days: days,
            label: label.text,
            sound: alarms.sounds.length > 0 ? alarms.sounds[sound.currentIndex].name : "",
            snooze: snooze.checked,
            enabled: true
        });
        close();
    }
    function toggleDay(day) {
        const list = days.slice();
        const at = list.indexOf(day);
        if (at >= 0)
            list.splice(at, 1);
        else
            list.push(day);
        days = list;
    }

    width: 380

    // A row: its name at the left, its control at the right.
    component Row2: Item {
        id: row2
        property string title
        default property alias control: holder.data
        width: parent.width
        height: 28
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: row2.title
            color: Tokens.colors.labelsPrimary
            font.pixelSize: WindowMetrics.body
        }
        Item {
            id: holder
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: childrenRect.height
        }
    }

    Column {
        width: parent.width
        spacing: 16

        Text {
            text: editor.isNew ? "New Alarm" : "Edit Alarm"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: Tokens.title3Regular.pixelSize
            font.weight: Font.Bold
        }

        TimePicker {
            id: picker
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Row2 {
            title: "Repeat"
            Row {
                spacing: 4
                Repeater {
                    // Sunday first, as the week is written in the United States.
                    model: [[7, "S"], [1, "M"], [2, "T"], [3, "W"], [4, "T"], [5, "F"], [6, "S"]]
                    Rectangle {
                        id: dayButton
                        required property var modelData
                        readonly property bool on: editor.days.indexOf(modelData[0]) >= 0
                        width: 28
                        height: 28
                        radius: 14
                        color: on ? Tokens.colors.accent : Qt.rgba(Tokens.colors.controlFill.r, Tokens.colors.controlFill.g, Tokens.colors.controlFill.b, 0.08)
                        Text {
                            anchors.centerIn: parent
                            text: dayButton.modelData[1]
                            color: dayButton.on ? "white" : Tokens.colors.labelsPrimary
                            font.pixelSize: Tokens.calloutRegular.pixelSize
                            font.weight: Font.DemiBold
                        }
                        ActionArea {
                            label: dayButton.modelData[1]
                            onClicked: editor.toggleDay(dayButton.modelData[0])
                        }
                    }
                }
            }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignRight
            text: editor.days.length === 0 ? "Never" : alarms.repeatText(editor.days)
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.caption
        }

        Row2 {
            title: "Label"
            TextField {
                id: label
                width: 220
                placeholderText: "Alarm"
                onAccepted: editor.save()
            }
        }
        Row2 {
            title: "Sound"
            PopUpButton {
                id: sound
                width: 220
                model: alarms.sounds.map(s => s.name)
            }
        }
        Row2 {
            title: "Snooze"
            Switch {
                id: snooze
                checked: true
            }
        }

        Item {
            width: parent.width
            height: 28

            PushButton {
                visible: !editor.isNew
                text: "Delete Alarm"
                style: PushButton.Destructive
                onClicked: {
                    alarms.remove(editor.alarm.id);
                    editor.close();
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 10
                PushButton {
                    text: "Cancel"
                    onClicked: editor.close()
                }
                PushButton {
                    text: "Save"
                    style: PushButton.Preferred
                    onClicked: editor.save()
                }
            }
        }
    }
}
