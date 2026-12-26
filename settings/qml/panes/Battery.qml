import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Battery, as WaveOS lays it out: Low Power Mode in a box of
// its own; Battery Health and Charging, each with an (i) saying more; then the battery's
// level over the last 24 hours or 10 days, from the history UPower keeps, and how long the
// screen was on, from the shell's record of it; and Options... and help under it. Low Power
// is power-profiles-daemon's power-saver.
Pane {
    id: pane
    title: "Battery"
    // As WaveOS's toolbar shows it under the pane's name.
    subtitle: battery.present ? "Battery Level: " + battery.percent + "%" : ""

    readonly property string power: "powerdevilrc"
    readonly property bool lowPowerOffered: battery.profiles.indexOf("power-saver") >= 0
    // Last 24 Hours (0) or Last 10 Days (1).
    property int range: 0
    readonly property int hours: range === 0 ? 24 : 240
    // Read again as the level changes (each change is a new point).
    readonly property var history: battery.present && battery.percent >= 0 ? battery.history(hours) : []
    // When it last stopped charging, and to what: the last point it was charging at.
    readonly property var lastCharge: {
        for (let i = history.length - 1; i >= 0; --i) {
            if (history[i].charging)
                return { percent: Math.round(history[i].percent), time: i + 1 < history.length ? history[i + 1].time : history[i].time };
        }
        return null;
    }

    // The shell's record of the screen's use (Machine::usage), read with the history.
    readonly property var usage: (history, machine.usage())
    // Minutes the screen was on in each of the 24 hours before `end`, oldest first.
    function screenHours(end) {
        const list = [];
        for (let i = 24; i > 0; --i) {
            const key = Qt.formatDateTime(new Date((end - i * 3600) * 1000), "yyyy-MM-ddTHH");
            list.push(usage[key] ? usage[key].screen : 0);
        }
        return list;
    }
    // Minutes it was on in each of the last days days, today last.
    function screenDays(days) {
        const list = [];
        for (let i = days - 1; i >= 0; --i) {
            const day = Qt.formatDate(new Date(Date.now() - i * 86400000), "yyyy-MM-dd");
            let minutes = 0;
            for (const key in usage) {
                if (key.startsWith(day))
                    minutes += usage[key].screen || 0;
            }
            list.push(minutes);
        }
        return list;
    }

    // "Today, 6:30 PM", "Yesterday, 6:30 PM", or the date before then, as WaveOS writes it.
    function when(seconds) {
        const date = new Date(seconds * 1000);
        const today = new Date();
        today.setHours(0, 0, 0, 0);
        const day = (today.getTime() - new Date(date).setHours(0, 0, 0, 0)) / 86400000;
        const time = Qt.formatTime(date, "h:mm AP");
        return day <= 0 ? "Today, " + time : day === 1 ? "Yesterday, " + time : Qt.formatDate(date, "MMM d") + ", " + time;
    }

    Group {
        visible: pane.lowPowerOffered

        Setting {
            title: "Low Power Mode"
            Picker {
                choices: battery.present
                    ? [{ name: "Never", value: "never" }, { name: "Always", value: "always" }, { name: "Only on Battery", value: "battery" }, { name: "Only on Power Adapter", value: "adapter" }]
                    : [{ name: "Never", value: "never" }, { name: "Always", value: "always" }]
                value: battery.lowPowerMode
                onChosen: value => battery.lowPowerMode = value
            }
        }
    }

    Group {
        visible: battery.present

        Setting {
            title: "Battery Health"
            Row {
                spacing: Tokens.formLooks.trailingSpacing
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: battery.capacity <= 0 ? "Unknown" : battery.capacity >= 80 ? "Normal" : "Service Recommended"
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.bodyRegular
                }
                InfoButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: battery.capacity <= 0
                        ? "This battery does not report how much it holds compared with when it was new."
                        : "Maximum Capacity: " + battery.capacity + "%\n\nHow much the battery holds now, compared with when it was new. Batteries hold less as they age; below 80% it may need replacing."
                }
            }
        }
        Setting {
            title: "Charging"
            InfoButton {
                text: battery.stateText + (battery.timeText ? ", " + battery.timeText : "") + "."
            }
        }
    }

    Group {
        visible: battery.present

        Item {
            width: parent.width
            height: levels.height + 2 * Look.rowControlPadding

            Column {
                id: levels
                y: Look.rowControlPadding
                width: parent.width
                spacing: Look.batteryChartSpacing

                SegmentedControl {
                    width: parent.width
                    model: ["Last 24 Hours", "Last 10 Days"]
                    currentIndex: pane.range
                    onActivated: index => pane.range = index
                }
                Column {
                    visible: pane.lastCharge !== null
                    width: parent.width
                    spacing: 2
                    Text {
                        text: pane.lastCharge ? "Last charged to " + pane.lastCharge.percent + "%" : ""
                        color: Tokens.colors.labelsPrimary
                        font: Tokens.bodyRegular
                    }
                    Text {
                        text: pane.lastCharge ? pane.when(pane.lastCharge.time) : ""
                        color: Tokens.colors.labelsSecondary
                        font: Tokens.subheadlineRegular
                    }
                }
                Rectangle {
                    visible: pane.lastCharge !== null
                    width: parent.width
                    height: 1
                    color: Tokens.colors.separatorVibrant
                }
                Text {
                    text: "Battery Level"
                    color: Tokens.colors.labelsPrimary
                    font: Tokens.bodyEmphasized
                }
                BatteryChart {
                    id: levelChart
                    width: parent.width
                    hours: pane.hours
                    points: pane.history
                    // As WaveOS's ends: at the next whole hour (the next midnight over 10
                    // days), so its marks fall on the hours.
                    end: {
                        pane.history;
                        const end = new Date();
                        if (pane.range === 0)
                            end.setHours(end.getHours() + 1, 0, 0, 0);
                        else
                            end.setHours(24, 0, 0, 0);
                        return end.getTime() / 1000;
                    }
                }
                Text {
                    text: "Screen On Usage"
                    color: Tokens.colors.labelsPrimary
                    font: Tokens.bodyEmphasized
                }
                // How long the screen was on, each hour (each day over 10 days), as the shell
                // keeps it.
                UsageChart {
                    width: parent.width
                    slots: pane.range === 0 ? "hours" : "days"
                    end: levelChart.end
                    values: pane.range === 0 ? pane.screenHours(end) : pane.screenDays(10)
                }
            }
        }
    }

    Footer {
        help: "Low Power Mode makes the battery last longer by slowing the computer: always, never, or only on battery or on the power adapter. Battery Health is how much the battery holds compared with when it was new. The chart shows the battery's level as the computer noted it, and in green the times it charged."

        PushButton {
            text: "Options…"
            onClicked: options.open()
        }
    }

    // Options..., as WaveOS's: whether the computer sleeps on the power adapter when the
    // display has turned off (PowerDevil's sleep when left alone, on the adapter).
    Sheet {
        id: options

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Group {
                Setting {
                    title: "Prevent automatic sleeping on power adapter when the display is off"
                    Switch {
                        controlSize: Look.switchSize
                        checked: prefs.revision >= 0 && Number(prefs.read(pane.power, "AC/SuspendAndShutdown", "AutoSuspendAction", 1)) === 0
                        onToggled: {
                            prefs.write(pane.power, "AC/SuspendAndShutdown", "AutoSuspendAction", checked ? 0 : 1);
                            prefs.call("org.kde.Solid.PowerManagement", "/org/kde/Solid/PowerManagement", "org.kde.Solid.PowerManagement", "refreshStatus");
                        }
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "Done"
                onClicked: options.close()
            }
        }
    }
}
