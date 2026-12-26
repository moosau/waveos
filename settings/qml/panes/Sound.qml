import QtQuick
import WaveOS.Design
import WaveOSSettings

// Sound, as WaveOS lays it out: Sound Effects, then Output & Input, where a switch
// between Output and Input shows a table of those devices, the one in use chosen, and
// under it, in a box of its own, that device's volume (and, for an output, Mute). The
// devices are PipeWire's; choosing one makes it the one the whole desktop uses.
//
// Sound Effects: the alert sound, which is the sound theme KDE's notifications play from;
// the output alerts play through and their volume, which PipeWire keeps for alerts'
// streams (the sound object); the sound Plasma plays as you log in; the switch for event
// sounds altogether; and the shell's click when the volume keys change the volume. The
// input's level meter is left out: nothing here reads a microphone's level.
Pane {
    id: pane
    title: "Sound"

    // Showing the inputs rather than the outputs.
    property bool input: false

    readonly property var devices: input ? sound.inputs : sound.outputs
    readonly property string current: input ? sound.defaultInput : sound.defaultOutput
    function inUse(list, name) {
        return list.find(device => device.name === name) || null;
    }
    readonly property var output: inUse(sound.outputs, sound.defaultOutput)
    readonly property var microphone: inUse(sound.inputs, sound.defaultInput)

    // KDE's notifications play from this theme, and only while event sounds are on; GTK's
    // apps are told the same.
    readonly property string theme: prefs.revision >= 0 ? String(prefs.read("kdeglobals", "Sound", "Theme", "ocean")) : ""
    readonly property bool effects: prefs.revision >= 0 && prefs.read("kdeglobals", "Sound", "Enable", true) !== false
    // Plasma's Login sound, played as the desktop starts, unless its action is taken away.
    readonly property bool startupSound: prefs.revision >= 0 && String(prefs.read("plasma_workspace.notifyrc", "Event/startkde", "Action", "Sound")).indexOf("Sound") >= 0
    readonly property bool volumeFeedback: prefs.revision >= 0 && prefs.read("waveosshellrc", "Sound", "VolumeFeedback", false) === true

    Group {
        title: "Sound Effects"
        visible: sound.themes.length > 0

        Setting {
            title: "Alert sound"

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.formLooks.trailingSpacing

                Picker {
                    anchors.verticalCenter: parent.verticalCenter
                    choices: sound.themes
                    value: pane.theme
                    onChosen: value => {
                        prefs.write("kdeglobals", "Sound", "Theme", value);
                        prefs.start("gsettings", ["set", "org.gnome.desktop.sound", "theme-name", value]);
                        sound.playAlert(value);
                    }
                }
                // As WaveOS's: a ring with the play sign in it, in the secondary label
                // colour.
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.playButton
                    height: Look.playButton
                    radius: width / 2
                    color: "transparent"
                    border.width: 1.25
                    border.color: Tokens.colors.labelsSecondary
                    opacity: play.pressed ? 0.6 : 1

                    SymbolIcon {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: 0.5
                        source: "image://icon/media-playback-start-symbolic"
                        size: 9
                        color: Tokens.colors.labelsSecondary
                    }
                    TapHandler {
                        id: play
                        onTapped: sound.playAlert(pane.theme)
                    }
                }
            }
        }
        Setting {
            title: "Play sound effects through"
            Picker {
                choices: [{ name: "Selected Sound Output Device", value: "" }].concat(sound.outputs.map(device => ({ name: device.description, value: device.name })))
                value: sound.alertOutput
                onChosen: value => sound.setAlertOutput(value)
            }
        }
        Setting {
            title: "Alert volume"
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.formLooks.trailingSpacing

                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "qrc:/symbols/volume-low.svg"
                    size: 14
                    color: Tokens.colors.labelsSecondary
                }
                Slider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.volumeWidth
                    tickMarks: 7
                    value: sound.alertVolume
                    onMoved: sound.setAlertVolume(value)
                    // The alert, at the volume let go at.
                    onPressedChanged: if (!pressed) sound.playAlert(pane.theme)
                }
                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "qrc:/symbols/volume-high.svg"
                    size: 16
                    color: Tokens.colors.labelsSecondary
                }
            }
        }
        Setting {
            title: "Play sound on startup"
            Switch {
                controlSize: Look.switchSize
                checked: pane.startupSound
                onToggled: prefs.write("plasma_workspace.notifyrc", "Event/startkde", "Action", checked ? "Sound" : "None")
            }
        }
        Setting {
            title: "Play user interface sound effects"
            Switch {
                controlSize: Look.switchSize
                checked: pane.effects
                onToggled: {
                    if (checked)
                        prefs.reset("kdeglobals", "Sound", "Enable");
                    else
                        prefs.write("kdeglobals", "Sound", "Enable", false);
                    prefs.start("gsettings", ["set", "org.gnome.desktop.sound", "event-sounds", checked ? "true" : "false"]);
                }
            }
        }
        Setting {
            title: "Play feedback when volume is changed"
            Switch {
                controlSize: Look.switchSize
                checked: pane.volumeFeedback
                onToggled: prefs.write("waveosshellrc", "Sound", "VolumeFeedback", checked)
            }
        }
    }

    Group {
        title: "Output & Input"

        Item {
            width: parent.width
            height: switcher.height + 2 * Look.soundSwitchInset

            SegmentedControl {
                id: switcher
                y: Look.soundSwitchInset
                width: parent.width
                model: ["Output", "Input"]
                currentIndex: pane.input ? 1 : 0
                onActivated: index => pane.input = index === 1
            }
        }

        DeviceTable {
            devices: pane.devices
            current: pane.current
            empty: pane.input ? "No input devices found" : "No output devices found"
            onChosen: id => sound.setDefault(id)
        }
    }

    // The volume of the device in use, as WaveOS draws it: a quiet sign, the slider with its
    // 7 tick marks, a loud one;
    // for an output, Mute, a checkbox, under the slider at its right.
    Group {
        Setting {
            title: pane.input ? "Input volume" : "Output volume"
            enabled: (pane.input ? pane.microphone : pane.output) !== null

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Look.muteGap

                Row {
                    spacing: Tokens.formLooks.trailingSpacing

                    SymbolIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        source: pane.input ? "image://icon/microphone-sensitivity-low-symbolic" : "qrc:/symbols/volume-low.svg"
                        size: 14
                        color: Tokens.colors.labelsSecondary
                    }
                    Slider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Look.volumeWidth
                        tickMarks: 7
                        readonly property var device: pane.input ? pane.microphone : pane.output
                        value: device ? device.volume : 0
                        onMoved: if (device) sound.setVolume(device.id, value)
                    }
                    SymbolIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        source: pane.input ? "image://icon/microphone-sensitivity-high-symbolic" : "qrc:/symbols/volume-high.svg"
                        size: 16
                        color: Tokens.colors.labelsSecondary
                    }
                }
                CheckBox {
                    visible: !pane.input
                    anchors.right: parent.right
                    text: "Mute"
                    checked: pane.output ? pane.output.muted : false
                    onToggled: if (pane.output) sound.setMuted(pane.output.id, checked)
                }
            }
        }
        // Balance, as WaveOS has it under the output's volume: Left and Right under the
        // slider's ends; for a stereo output only.
        Setting {
            visible: !pane.input && pane.output !== null && pane.output.stereo === true
            title: "Balance"
            Range {
                low: "Left"
                high: "Right"
                from: -1
                to: 1
                ticks: 3
                value: pane.output ? pane.output.balance : 0
                onMoved: value => sound.setBalance(pane.output.id, Math.abs(value) < 0.04 ? 0 : value)
            }
        }
    }

    Footer {
        help: "Choose the device sound plays through and the one it is recorded from, and their volumes. Alert sound is the sound played to get your attention; sound effects are the sounds the system makes as you work."
    }
}
