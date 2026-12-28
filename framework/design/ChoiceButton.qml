pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import WaveOS.Design

// A pop-up button of the design system with its menu made from its choices: the words in
// `model`, the one chosen ticked, as WaveOS's pop-up buttons list them. `activated(index)`
// says which was chosen.
PopUpButton {
    id: button

    // Taking the focus from a field being typed in closed the menu as it opened.
    focusPolicy: Qt.NoFocus

    menu: Menu {
        popupType: T.Popup.Window
        Repeater {
            model: button.model
            MenuItem {
                required property var modelData
                required property int index
                text: modelData
                checkable: true
                checked: index === button.currentIndex
                onTriggered: {
                    button.currentIndex = index;
                    button.activated(index);
                }
            }
        }
    }
}
