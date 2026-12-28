import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick

// The keyboard: its layout, the variant of it, and a line to try it on.
Step {
    title: "Select Your Keyboard"
    subtitle: "Pick the layout printed on your keys. You can add others later."

    Row {
        id: lists
        width: parent.width
        height: parent.height - trial.height - 14
        spacing: 16

        PickList {
            id: layouts
            width: (parent.width - parent.spacing) / 2
            height: parent.height
            model: config.keyboardLayoutsModel
            role: "label"
            picked: config.keyboardLayoutsModel.currentIndex
            onChosen: index => config.keyboardLayoutsModel.currentIndex = index
        }
        PickList {
            id: variants
            width: (parent.width - parent.spacing) / 2
            height: parent.height
            model: config.keyboardVariantsModel
            role: "label"
            picked: config.keyboardVariantsModel.currentIndex
            onChosen: index => config.keyboardVariantsModel.currentIndex = index
        }
    }

    Field {
        id: trial
        anchors {
            top: lists.bottom
            topMargin: 14
        }
        width: parent.width
        hint: "Type here to try your keyboard"
    }
}
