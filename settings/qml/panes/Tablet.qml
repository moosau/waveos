import QtQuick
import WaveOS.Design
import WaveOSSettings

// Drawing Tablet: which screen a pen draws on, which way up the tablet is held, and how
// hard the pen must press, for each pen tablet connected, through KWin.
Pane {
    id: pane
    title: "Drawing Tablet"

    // A tablet shows up as its pen (tool) and, on most, its buttons (pad).
    readonly property var pens: inputs.devices.filter(device => device.tabletTool)
    readonly property var screenChoices: [{ name: "All Screens", value: "" }].concat(inputs.screens.map(screen => ({ name: screen.label || screen.name, value: screen.name })))

    // How the pen's pressure grows with how hard it is pressed: a curve's two control
    // points, written as KWin writes them, "x,y;x,y;".
    readonly property var feels: [
        { name: "Soft", value: "0,0.6;0.4,1;" },
        { name: "Normal", value: "0,0;1,1;" },
        { name: "Firm", value: "0.6,0;1,0.4;" },
    ]

    Group {
        visible: pane.pens.length === 0
        Setting {
            title: "No drawing tablet is connected."
        }
    }

    Repeater {
        model: pane.pens

        Group {
            id: pen
            required property var modelData
            title: modelData.name

            Setting {
                title: "Draw on"
                Picker {
                    choices: pane.screenChoices
                    value: pen.modelData.mapToWorkspace ? "" : (pen.modelData.outputName || "")
                    onChosen: value => {
                        inputs.set(pen.modelData.sysName, "mapToWorkspace", value === "");
                        if (value !== "")
                            inputs.set(pen.modelData.sysName, "outputName", value);
                    }
                }
            }
            Setting {
                visible: pen.modelData.supportsRotation === true || pen.modelData.supportsLeftHanded === true
                title: "Orientation"
                Picker {
                    choices: [
                        { name: "Standard", value: 0 },
                        { name: "Left-handed (turned around)", value: 180 },
                        { name: "Turned left", value: 270 },
                        { name: "Turned right", value: 90 },
                    ]
                    value: pen.modelData.rotation ?? 0
                    onChosen: value => inputs.set(pen.modelData.sysName, "rotation", value)
                }
            }
            Setting {
                visible: pen.modelData.pressureCurve !== undefined
                title: "Pen feel"
                subtitle: "How hard to press for a full stroke"
                Picker {
                    choices: pane.feels
                    value: pane.feels.find(feel => feel.value === pen.modelData.pressureCurve) ? pen.modelData.pressureCurve : "0,0;1,1;"
                    onChosen: value => inputs.set(pen.modelData.sysName, "pressureCurve", value)
                }
            }
        }
    }
}
