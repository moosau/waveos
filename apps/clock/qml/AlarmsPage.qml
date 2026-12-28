pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSClock

// Alarms: every alarm in a list, earliest first: the time
// large and light (its AM or PM smaller), the label and when it repeats under it, and a
// switch at the right that turns it on or off; an alarm that is off is grey. A click opens
// it (AlarmEditor), a right click offers Delete; + makes a new one. They go off with the
// Clock closed (Alarms, in C++).
Item {
    id: page

    function addAlarm() {
        editor.edit(null);
    }

    readonly property bool twelve: /[aA]/.test(Qt.locale().timeFormat(Locale.ShortFormat))

    function timeOf(alarm) {
        if (!twelve)
            return { digits: String(alarm.hour).padStart(2, "0") + ":" + String(alarm.minute).padStart(2, "0"), half: "" };
        const h = alarm.hour % 12 === 0 ? 12 : alarm.hour % 12;
        return { digits: h + ":" + String(alarm.minute).padStart(2, "0"), half: alarm.hour >= 12 ? "PM" : "AM" };
    }

    ListView {
        id: list
        anchors.fill: parent
        anchors.leftMargin: Look.pageMargin
        anchors.rightMargin: Look.pageMargin
        topMargin: 8
        bottomMargin: 8
        clip: true
        model: alarms.alarms
        boundsBehavior: Flickable.StopAtBounds
        QQC.ScrollBar.vertical: ScrollBar {}

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool on: modelData.enabled === true
            readonly property var time: page.timeOf(modelData)
            width: ListView.view.width
            height: Look.alarmRowHeight

            Row {
                y: 10
                spacing: 4
                Text {
                    id: digits
                    text: row.time.digits
                    color: row.on ? Tokens.colors.labelsPrimary : Tokens.colors.labelsTertiary
                    font.pixelSize: Look.alarmTimeSize
                    font.weight: Font.Light
                    font.features: { "tnum": 1 }
                }
                Text {
                    anchors.baseline: digits.baseline
                    text: row.time.half
                    color: digits.color
                    font.pixelSize: Math.round(Look.alarmTimeSize * 0.6)
                    font.weight: Font.Light
                }
            }
            Text {
                y: 62
                width: parent.width - 80
                elide: Text.ElideRight
                text: (row.modelData.label || "Alarm") + (row.modelData.days && row.modelData.days.length > 0 ? ", " + alarms.repeatText(row.modelData.days) : "")
                color: row.on ? Tokens.colors.labelsSecondary : Tokens.colors.labelsTertiary
                font.pixelSize: WindowMetrics.body
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        menu.popup();
                    else
                        editor.edit(row.modelData);
                }
            }
            Switch {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: row.on
                onToggled: alarms.setEnabled(row.modelData.id, checked)
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Tokens.colors.separatorVibrant !== undefined ? Tokens.colors.separatorVibrant : Qt.rgba(0.5, 0.5, 0.5, 0.3)
                visible: row.index < list.count - 1
            }
            Menu {
                id: menu
                popupType: T.Popup.Window
                MenuItem {
                    text: "Edit Alarm…"
                    onTriggered: editor.edit(row.modelData)
                }
                MenuItem {
                    text: row.on ? "Turn Off" : "Turn On"
                    onTriggered: alarms.setEnabled(row.modelData.id, !row.on)
                }
                MenuSeparator {}
                MenuItem {
                    text: "Delete"
                    onTriggered: alarms.remove(row.modelData.id)
                }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        visible: list.count === 0
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "No Alarms"
            color: Tokens.colors.labelsSecondary
            font.pixelSize: Tokens.title1Regular.pixelSize
            font.weight: Font.DemiBold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Click + to add an alarm."
            color: Tokens.colors.labelsTertiary
            font.pixelSize: WindowMetrics.body
        }
    }

    AlarmEditor {
        id: editor
        parent: T.Overlay.overlay
    }
}
