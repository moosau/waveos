import QtQuick
import WaveOS.Design

// A setting with a few named values: the design system's PopUpButton, borderless as in a
// form's row (WaveOS Settings draws every in-row pop-up so), with its Menu of the
// values, the one in use checked. A value set somewhere else that is none of them shows as
// Custom, not blank.
PopUpButton {
    id: picker

    // [{name, value}]
    required property var choices
    required property var value
    signal chosen(var value)

    readonly property int chosenIndex: choices.findIndex(choice => choice.value === value)

    form: true
    model: choices
    textRole: "name"
    currentIndex: chosenIndex
    displayText: chosenIndex >= 0 ? choices[chosenIndex].name : (value === undefined || value === "" ? "" : "Custom")
    // Chosen with the keys, on the button itself.
    onActivated: index => picker.chosen(picker.choices[index].value)

    menu: Menu {
        Repeater {
            model: picker.choices

            MenuItem {
                required property var modelData
                required property int index

                text: modelData.name
                checkable: true
                checked: index === picker.chosenIndex
                onTriggered: {
                    picker.chosen(modelData.value);
                    // A click ticks the item by itself, which ends the binding above; it is
                    // put back, so the tick follows the value even when the value stays.
                    checked = Qt.binding(() => index === picker.chosenIndex);
                }
            }
        }
    }
}
