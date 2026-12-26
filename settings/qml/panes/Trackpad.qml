import QtQuick
import WaveOS.Design
import WaveOSSettings

// Trackpad: pointing, clicking and scrolling with a touchpad, for every one connected,
// through KWin.
Pane {
    id: pane
    title: "Trackpad"

    readonly property var pads: inputs.devices.filter(device => device.touchpad)
    readonly property var first: pads.length > 0 ? pads[0] : ({})

    function setAll(property, value) {
        for (const device of pads) {
            if (device[property] !== undefined)
                inputs.set(device.sysName, property, value);
        }
    }

    Group {
        visible: pane.pads.length === 0
        Setting {
            title: "No trackpad is connected."
        }
    }

    Group {
        visible: pane.pads.length > 0
        title: "Point & Click"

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
            visible: (pane.first.tapFingerCount ?? 0) > 0
            title: "Tap to click"
            subtitle: "Tap with one finger"
            Switch {
                controlSize: Look.switchSize
                checked: pane.first.tapToClick === true
                onToggled: pane.setAll("tapToClick", checked)
            }
        }
        Setting {
            visible: pane.first.supportsClickMethodClickfinger === true || pane.first.supportsClickMethodAreas === true
            title: "Secondary click"
            Picker {
                choices: [
                    { name: "Click with Two Fingers", value: "fingers" },
                    { name: "Click in Bottom Right Corner", value: "corner" },
                ].filter(choice => choice.value === "fingers" ? pane.first.supportsClickMethodClickfinger : pane.first.supportsClickMethodAreas)
                value: pane.first.clickMethodClickfinger ? "fingers" : "corner"
                onChosen: value => {
                    pane.setAll("clickMethodClickfinger", value === "fingers");
                    pane.setAll("clickMethodAreas", value === "corner");
                }
            }
        }
        Setting {
            visible: (pane.first.tapFingerCount ?? 0) > 0
            title: "Tap and drag"
            subtitle: "Tap, then keep the finger down to drag"
            Switch {
                controlSize: Look.switchSize
                checked: pane.first.tapAndDrag === true
                onToggled: pane.setAll("tapAndDrag", checked)
            }
        }
    }

    Group {
        visible: pane.pads.length > 0
        title: "Scroll"

        Setting {
            visible: pane.first.supportsNaturalScroll === true
            title: "Natural scrolling"
            subtitle: "Content follows your fingers"
            Switch {
                controlSize: Look.switchSize
                checked: pane.first.naturalScroll === true
                onToggled: pane.setAll("naturalScroll", checked)
            }
        }
        Setting {
            visible: pane.first.supportsScrollTwoFinger === true && pane.first.supportsScrollEdge === true
            title: "Scroll with"
            Picker {
                choices: [
                    { name: "Two Fingers", value: "fingers" },
                    { name: "The Right Edge", value: "edge" },
                ]
                value: pane.first.scrollEdge ? "edge" : "fingers"
                onChosen: value => {
                    pane.setAll("scrollTwoFinger", value === "fingers");
                    pane.setAll("scrollEdge", value === "edge");
                }
            }
        }
        Setting {
            title: "Scrolling speed"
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

    Group {
        visible: pane.pads.length > 0
        title: "While Typing"

        Setting {
            visible: pane.first.supportsDisableWhileTyping === true
            title: "Ignore the trackpad while typing"
            Switch {
                controlSize: Look.switchSize
                checked: pane.first.disableWhileTyping === true
                onToggled: pane.setAll("disableWhileTyping", checked)
            }
        }
        Setting {
            visible: pane.first.supportsDisableEventsOnExternalMouse === true
            title: "Ignore the trackpad when a mouse is connected"
            Switch {
                controlSize: Look.switchSize
                checked: pane.first.disableEventsOnExternalMouse === true
                onToggled: pane.setAll("disableEventsOnExternalMouse", checked)
            }
        }
    }

    Footer {
        help: "Tracking speed sets how far the pointer moves as your finger moves on the trackpad. Tap to click, secondary click and the gestures for scrolling and zooming are set here too."

        PushButton {
            text: "Set Up Bluetooth Trackpad…"
            onClicked: pane.openPane("Bluetooth")
        }
    }
}
