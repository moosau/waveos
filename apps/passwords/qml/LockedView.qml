import QtQuick
import QtQuick.Effects
import WaveOS.Design
import WaveOSPasswords

// What Passwords shows until the account's password is given: the app's icon, "Passwords
// Is Locked", and a field for the password; a wrong one shakes the field.
Item {
    id: locked

    function tryUnlock() {
        if (Keyring.busy || field.text === "") return;
        Keyring.unlock(field.text, ok => {
            if (!ok) {
                wrong.visible = true;
                shake.restart();
                field.forceActiveFocus();
            }
        });
        field.text = "";
    }

    onVisibleChanged: if (visible) {
        wrong.visible = false;
        field.forceActiveFocus();
    }
    Component.onCompleted: field.forceActiveFocus()

    WindowMover {
        anchors.fill: parent
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -20
        spacing: 10

        // The icon, cut to its own round corners: its picture carries a soft shadow that ends
        // at the picture's square, which showed as grey corners on the white window.
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Look.lockIcon
            height: Look.lockIcon

            RectangularShadow {
                anchors.fill: parent
                radius: Look.lockIconRadius
                blur: 10
                offset.y: 2
                color: Qt.rgba(0, 0, 0, 0.18)
            }
            Image {
                id: icon
                anchors.fill: parent
                visible: false
                source: "image://icon/org.waveos.Passwords"
                sourceSize: Qt.size(width * 2, height * 2)
            }
            SquircleRect {
                id: iconShape
                anchors.fill: parent
                radius: Look.lockIconRadius
                color: "black"
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: icon
                maskEnabled: true
                maskSource: iconShape
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }
        Item { width: 1; height: 4 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Passwords Is Locked"
            color: Tokens.colors.labelsPrimary
            font: Tokens.title2Emphasized
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Enter your password to unlock."
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.body
        }
        Item { width: 1; height: 6 }
        TextField {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 220
            controlSize: Design.Large
            echoMode: TextInput.Password
            placeholderText: "Password"
            horizontalAlignment: TextInput.AlignHCenter
            onAccepted: locked.tryUnlock()
            onTextChanged: if (text !== "") wrong.visible = false

            SequentialAnimation on anchors.horizontalCenterOffset {
                id: shake
                running: false
                loops: 1
                NumberAnimation { to: -10; duration: Motion.feedbackStep }
                NumberAnimation { to: 10; duration: Motion.feedbackStep }
                NumberAnimation { to: -8; duration: Motion.feedbackStep }
                NumberAnimation { to: 6; duration: Motion.feedbackStep }
                NumberAnimation { to: 0; duration: Motion.feedbackStep }
            }
        }
        Text {
            id: wrong
            anchors.horizontalCenter: parent.horizontalCenter
            visible: false
            text: "Incorrect password. Try again."
            color: Tokens.colors.accentsRed
            font.pixelSize: WindowMetrics.caption
        }
        PushButton {
            anchors.horizontalCenter: parent.horizontalCenter
            style: PushButton.Preferred
            text: Keyring.busy ? "Please wait…" : "Unlock"
            enabled: !Keyring.busy && field.text !== ""
            onClicked: locked.tryUnlock()
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: Keyring.problem !== ""
            text: Keyring.problem
            color: Tokens.colors.accentsRed
            font.pixelSize: WindowMetrics.caption
        }
    }
}
