pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSSettings

Pane {
    id: pane
    title: "Focus"

    readonly property string file: "plasmanotifyrc"
    property int tick: 0
    property int duration: -1
    readonly property bool quiet: prefs.revision >= 0 && tick >= 0 && prefs.focusActive()
    function setting(key, fallback) {
        return prefs.revision >= 0 ? prefs.read(file, "DoNotDisturb", key, fallback) : fallback;
    }
    readonly property bool daily: setting("WaveSchedule", false)
    readonly property int start: setting("WaveStart", 1320)
    readonly property int end: setting("WaveEnd", 420)
    readonly property var times: Array.from({length: 48}, (_, i) => ({
        name: Qt.formatTime(new Date(2000, 0, 1, 0, i * 30), Qt.locale().timeFormat(Locale.ShortFormat)),
        value: i * 30
    }))
    Timer {
        running: pane.visible
        repeat: true
        interval: 5000
        onTriggered: ++pane.tick
    }

    Group {
        Setting {
            title: "Do Not Disturb"
            height: Look.rowHeightDetail
            iconSource: "qrc:/symbols/focus.svg"
            iconColorName: "accentsIndigo"
            iconSize: AccessoryIcon.Large
            Switch {
                controlSize: Look.switchSize
                checked: pane.quiet
                onToggled: prefs.setFocus(checked ? pane.duration : 0)
            }
        }
        Setting {
            title: "When turned on here"
            Picker {
                choices: [{name: "Until turned off", value: -1}, {name: "15 minutes", value: 15},
                          {name: "1 hour", value: 60}, {name: "2 hours", value: 120},
                          {name: "4 hours", value: 240}]
                value: pane.duration
                onChosen: value => {
                    pane.duration = value;
                    if (pane.quiet)
                        prefs.setFocus(value);
                }
            }
        }
    }

    Group {
        Setting {
            title: "Daily schedule"
            Switch {
                controlSize: Look.switchSize
                checked: pane.daily
                onToggled: prefs.write(pane.file, "DoNotDisturb", "WaveSchedule", checked)
            }
        }
        Setting {
            title: "From"
            Picker {
                choices: pane.times.filter(t => t.value !== pane.end)
                value: pane.start
                onChosen: value => prefs.write(pane.file, "DoNotDisturb", "WaveStart", value)
            }
        }
        Setting {
            title: "To"
            Picker {
                choices: pane.times.filter(t => t.value !== pane.start)
                value: pane.end
                onChosen: value => prefs.write(pane.file, "DoNotDisturb", "WaveEnd", value)
            }
        }
    }

    Footer {
        help: "While Do Not Disturb is on, notifications still arrive and wait in Notification Center, but no banners show and no sounds play. Turn it on and off here, in Control Center, or from the moon in the menu bar."
    }
}
