import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Date & Time, as WaveOS has it: whether the clock is set from the internet, the date
// and time (set by hand when it is not), 24-hour time, and the time zone. They are
// systemd's (timedatectl), which asks for an administrator's password through polkit
// before changing them, as WaveOS does; 24-hour time is the menu bar clock's (Settings >
// Menu Bar's clock options). Setting the time zone from where the computer is has
// nothing behind it here and is left out.
Pane {
    id: pane
    title: "Date & Time"

    property date now: new Date()
    property string zoneQuery: ""

    Component.onCompleted: machine.readTime()
    Timer {
        interval: 1000
        running: pane.visible
        repeat: true
        onTriggered: pane.now = new Date()
    }

    readonly property bool twentyFour: prefs.revision >= 0
        && prefs.read(ShellSettings.file, ShellSettings.clockGroup, "Use24Hour", ShellSettings.use24Hour) === true

    Group {
        Setting {
            visible: machine.canAutomaticTime
            title: "Set time and date automatically"
            Switch {
                controlSize: Look.switchSize
                checked: machine.automaticTime
                onToggled: machine.setAutomaticTime(checked)
            }
        }
        Setting {
            title: "Date and time"
            Row {
                spacing: Tokens.formLooks.trailingSpacing
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDate(pane.now, Locale.ShortFormat) + ", " + Qt.formatTime(pane.now, pane.twentyFour ? "HH:mm:ss" : "h:mm:ss AP")
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.bodyRegular
                }
                PushButton {
                    visible: !machine.automaticTime
                    text: "Set…"
                    onClicked: {
                        dateField.text = Qt.formatDate(new Date(), "yyyy-MM-dd");
                        timeField.text = Qt.formatTime(new Date(), "HH:mm");
                        setSheet.open();
                    }
                }
            }
        }
    }

    Group {
        Setting {
            title: "24-hour time"
            Switch {
                controlSize: Look.switchSize
                checked: pane.twentyFour
                onToggled: prefs.write(ShellSettings.file, ShellSettings.clockGroup, "Use24Hour", checked)
            }
        }
    }

    Group {
        Setting {
            title: "Time zone"
            Row {
                spacing: Tokens.formLooks.trailingSpacing
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    // "Asia/Kolkata" as "Kolkata (Asia)", the city first as WaveOS names it.
                    text: {
                        const parts = machine.timeZone.split("/");
                        const city = parts[parts.length - 1].replace(/_/g, " ");
                        return parts.length > 1 ? city + " (" + parts[0].replace(/_/g, " ") + ")" : city;
                    }
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.bodyRegular
                }
                PushButton {
                    text: "Change…"
                    onClicked: {
                        pane.zoneQuery = "";
                        zoneSearch.text = "";
                        zones.model = machine.timeZones();
                        zoneSheet.open();
                    }
                }
            }
        }
    }
    Note {
        visible: machine.trouble !== ""
        text: machine.trouble
    }

    Footer {
        help: "The computer keeps its clock right from the internet unless you set the date and time yourself. Changing them, or the time zone, asks for an administrator's password."
    }

    // Set...: the date and time typed, as the clock should be.
    Sheet {
        id: setSheet

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Group {
                Setting {
                    title: "Date (year-month-day)"
                    TextField {
                        id: dateField
                        width: Look.fieldWidth
                    }
                }
                Setting {
                    title: "Time (24-hour)"
                    TextField {
                        id: timeField
                        width: Look.fieldWidth
                    }
                }
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing
                PushButton {
                    text: "Cancel"
                    onClicked: setSheet.close()
                }
                PushButton {
                    style: PushButton.Preferred
                    text: "Set"
                    enabled: /^\d{4}-\d{2}-\d{2}$/.test(dateField.text) && /^\d{1,2}:\d{2}$/.test(timeField.text)
                    onClicked: {
                        machine.setDateTime(dateField.text + " " + timeField.text + ":00");
                        setSheet.close();
                    }
                }
            }
        }
    }

    // Change...: every time zone, narrowed by what is typed.
    Sheet {
        id: zoneSheet

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                text: "Time Zone"
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            SearchField {
                id: zoneSearch
                width: parent.width
                onTextChanged: pane.zoneQuery = text.toLowerCase()
                // As macOS: Escape empties the field first, then leaves it.
                Keys.onEscapePressed: if (!zoneSearch.clearFirst()) zoneSearch.focus = false
            }
            Rectangle {
                width: parent.width
                height: Look.zoneListHeight
                radius: Tokens.formLooks.groupRadius
                color: Tokens.colors.fillsOpaqueQuaternary
                clip: true

                ListView {
                    id: zones
                    anchors.fill: parent
                    anchors.margins: 4
                    boundsBehavior: Flickable.StopAtBounds
                    T.ScrollBar.vertical: ScrollBar {}

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool shown: pane.zoneQuery === "" || modelData.toLowerCase().replace(/_/g, " ").indexOf(pane.zoneQuery) >= 0
                        readonly property bool chosen: modelData === machine.timeZone
                        width: ListView.view.width
                        height: shown ? Look.deviceRowHeight : 0
                        visible: shown
                        radius: 4
                        color: chosen ? Tokens.colors.accent : "transparent"
                        Text {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.replace(/_/g, " ")
                            color: parent.chosen ? Tokens.colors.labelsWhite : Tokens.colors.labelsPrimary
                            font: Tokens.bodyRegular
                        }
                        TapHandler {
                            onTapped: {
                                machine.setTimeZone(modelData);
                                zoneSheet.close();
                            }
                        }
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                text: "Cancel"
                onClicked: zoneSheet.close()
            }
        }
    }
}
