import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Mouse: one set of settings for every mouse connected, as WaveOS has, given to each
// through KWin, which keeps them for that mouse.
Pane {
    id: pane
    title: "Mouse"

    readonly property var mice: inputs.devices.filter(device => device.pointer && !device.touchpad && !device.tabletTool && !device.keyboard)
    readonly property var first: mice.length > 0 ? mice[0] : ({})
    readonly property int doubleClickStep: prefs.revision >= 0
        ? Math.max(0, Math.min(10, Math.round((900 - Number(prefs.read("kdeglobals", "KDE", "DoubleClickInterval", 400))) / 75))) : 7

    function setAll(property, value) {
        for (const device of mice) {
            if (device[property] !== undefined)
                inputs.set(device.sysName, property, value);
        }
    }

    Group {
        visible: pane.mice.length === 0
        Setting {
            title: "No mouse is connected."
        }
    }

    Group {
        visible: pane.mice.length > 0

        Setting {
            visible: pane.first.supportsPointerAcceleration === true
            title: "Tracking speed"
            Range {
                low: "Slow"
                high: "Fast"
                from: -1
                to: 1
                // As WaveOS marks Tracking speed: ten steps.
                ticks: 10
                value: pane.first.pointerAcceleration ?? 0
                onMoved: value => pane.setAll("pointerAcceleration", value)
            }
        }
        Setting {
            visible: pane.first.supportsNaturalScroll === true
            title: "Natural scrolling"
            subtitle: "Content tracks finger movement"
            Switch {
                controlSize: Look.switchSize
                checked: pane.first.naturalScroll === true
                onToggled: pane.setAll("naturalScroll", checked)
            }
        }
        // Which side of the mouse is its second button, as WaveOS asks it: the other way
        // round is the left-handed mouse.
        Setting {
            visible: pane.first.supportsLeftHanded === true
            title: "Secondary click"
            Picker {
                choices: [
                    { name: "Click Right Side", value: false },
                    { name: "Click Left Side", value: true },
                ]
                value: pane.first.leftHanded === true
                onChosen: value => pane.setAll("leftHanded", value)
            }
        }
        // How quickly two clicks must follow each other to be a double click: the desktop's
        // interval, from 900 ms (Slow) to 150 (Fast) in eleven steps.
        Setting {
            title: "Double-Click Speed"
            Range {
                low: "Slow"
                high: "Fast"
                from: 0
                to: 10
                whole: true
                ticks: 11
                value: pane.doubleClickStep
                onMoved: value => prefs.write("kdeglobals", "KDE", "DoubleClickInterval", 900 - 75 * value)
            }
        }
        Setting {
            title: "Scrolling Speed"
            Range {
                low: "Slow"
                high: "Fast"
                from: 0.2
                to: 3
                // As WaveOS marks Scrolling speed: eight steps.
                ticks: 8
                value: pane.first.scrollFactor ?? 1
                onMoved: value => pane.setAll("scrollFactor", value)
            }
        }
    }
    Note {
        visible: pane.mice.length > 1
        text: "These settings are given to all " + pane.mice.length + " mice connected."
    }

    Footer {
        help: "Tracking speed sets how far the pointer moves as you move the mouse; scrolling speed, how far a turn of the wheel scrolls. With natural scrolling on, the page moves the way your finger does."

        PushButton {
            visible: pane.mice.length > 0 && pane.first.supportsPointerAccelerationProfileFlat === true
            text: "Advanced…"
            onClicked: advanced.open()
        }
        PushButton {
            text: "Set Up Bluetooth Mouse…"
            onClicked: pane.openPane("Bluetooth")
        }
    }

    // Advanced…: whether the pointer goes further the faster the mouse moves, as WaveOS
    // keeps it in a sheet of its own.
    Sheet {
        id: advanced

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Group {
                Setting {
                    title: "Pointer acceleration"
                    subtitle: "The pointer goes further the faster you move the mouse"
                    Switch {
                        controlSize: Look.switchSize
                        checked: pane.first.pointerAccelerationProfileFlat !== true
                        onToggled: {
                            pane.setAll("pointerAccelerationProfileFlat", !checked);
                            pane.setAll("pointerAccelerationProfileAdaptive", checked);
                        }
                    }
                }
            }
            PushButton {
                anchors.right: parent.right
                style: PushButton.Preferred
                text: "OK"
                onClicked: advanced.close()
            }
        }
    }
}
