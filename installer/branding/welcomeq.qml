import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick

// The first page: what is about to happen, and the language to do it in.
Step {
    id: welcome

    readonly property bool canInstall: config.requirementsModel.satisfiedRequirements
    // How many of the things looked at stand in the way. While the computer is still
    // being looked at, nothing is satisfied yet and nothing is known to be wrong.
    property int problems: 0
    function count() {
        let found = 0;
        for (let i = 0; i < reasons.count; i++) {
            if (reasons.itemAt(i)?.inTheWay) {
                found += 1;
            }
        }
        problems = found;
    }

    picture: "logo.png"
    title: "Install " + Branding.string(Branding.ProductName)
    subtitle: canInstall
        ? "A few questions, and then " + Branding.string(Branding.VersionedName) + " is set up on this computer. It takes a few minutes."
        : (problems > 0
            ? Branding.string(Branding.ProductName) + " cannot be installed on this computer as it is:"
            : "Checking this computer…")

    Column {
        anchors.fill: parent
        spacing: 8

        // What stands in the way, when something does.
        Repeater {
            id: reasons
            model: welcome.canInstall ? null : config.requirementsModel
            onItemAdded: welcome.count()
            onItemRemoved: welcome.count()

            Text {
                id: reason
                required property var model
                readonly property bool inTheWay: model.mandatory && !model.satisfied
                onInTheWayChanged: welcome.count()

                visible: inTheWay
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: model.negatedText
                color: Look.warning
                font.pixelSize: Look.textSize
            }
        }

        Text {
            text: "Language"
            color: Look.textDim
            font.pixelSize: Look.smallSize
            font.weight: Font.Medium
        }
        PickList {
            id: languages
            width: parent.width
            height: parent.height - y
            model: config.languagesModel
            role: "label"
            picked: config.localeIndex
            onChosen: index => config.localeIndex = index
        }
    }
}
