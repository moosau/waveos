import QtQuick
import QtQuick.Effects
import WaveOS.Design

// A contact's photo in a circle, or, without one, their initials (a company's first
// letter) in white on Contacts' grey gradient.
Item {
    id: avatar

    property string photo
    property string initials

    Image {
        id: picture
        anchors.fill: parent
        visible: false
        source: avatar.photo
        sourceSize: Qt.size(avatar.width * 2, avatar.height * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        id: round
        anchors.fill: parent
        radius: width / 2
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        anchors.fill: parent
        visible: picture.status === Image.Ready
        source: picture
        maskEnabled: true
        maskSource: round
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        visible: picture.status !== Image.Ready
        gradient: Gradient {
            GradientStop { position: 0; color: "#a4a8b0" }
            GradientStop { position: 1; color: "#868a92" }
        }
        // No name yet: a person's outline, as Contacts draws a card with none.
        SymbolIcon {
            anchors.centerIn: parent
            visible: avatar.initials === ""
            size: avatar.width * 0.62
            source: "qrc:/symbols/person.svg"
            color: "white"
        }
        Text {
            anchors.centerIn: parent
            visible: avatar.initials !== ""
            text: avatar.initials
            color: "white"
            font.family: Tokens.displayFamily
            font.pixelSize: avatar.width * 0.42
            font.weight: Font.DemiBold
        }
    }
}
