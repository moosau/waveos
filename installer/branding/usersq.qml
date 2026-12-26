import io.calamares.core 1.0
import io.calamares.ui 1.0

import QtQuick

// The account: who the computer is for, what they log in as and with what password.
Step {
    id: account

    title: "Create Your Account"
    subtitle: "This is the account you log in to WaveOS with."

    // One password, for the account; the administrator's, where the system has one, is
    // the same.
    Component.onCompleted: {
        if (config.writeRootPassword) {
            config.setReuseUserPasswordForRoot(true);
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width, 460)
        spacing: 12

        Field {
            width: parent.width
            label: "Full name"
            hint: "Your name"
            value: config.fullName
            onEdited: text => config.setFullName(text)
        }
        Row {
            width: parent.width
            spacing: 12

            Field {
                width: (parent.width - parent.spacing) / 2
                label: "Account name"
                value: config.loginName
                problem: config.loginNameStatus ?? ""
                onEdited: text => config.setLoginName(text)
            }
            Field {
                width: (parent.width - parent.spacing) / 2
                label: "Computer name"
                value: config.hostname
                problem: config.hostnameStatus ?? ""
                onEdited: text => config.setHostName(text)
            }
        }
        Row {
            width: parent.width
            spacing: 12

            Field {
                width: (parent.width - parent.spacing) / 2
                label: "Password"
                secret: true
                value: config.userPassword
                onEdited: text => config.setUserPassword(text)
            }
            Field {
                width: (parent.width - parent.spacing) / 2
                label: "Verify"
                secret: true
                value: config.userPasswordSecondary
                onEdited: text => config.setUserPasswordSecondary(text)
            }
        }
        Text {
            // Said once there is a password to say it about, and only what is wrong with it.
            visible: text.length > 0 && text !== "OK!" && config.userPassword.length > 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: config.userPasswordMessage
            color: Look.warning
            font.pixelSize: Look.smallSize
        }

        // Log in without the password being asked for.
        Item {
            width: parent.width
            height: Look.fieldHeight

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Log in automatically"
                color: Look.text
                font.pixelSize: Look.textSize
            }
            Rectangle {
                id: toggle
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                width: 38
                height: 22
                radius: height / 2
                color: config.doAutoLogin ? Look.accent : Look.switchOff

                Behavior on color {
                    ColorAnimation { duration: Look.settle }
                }
                Rectangle {
                    width: 18
                    height: 18
                    radius: 9
                    y: 2
                    x: config.doAutoLogin ? toggle.width - width - 2 : 2
                    color: "#ffffff"

                    Behavior on x {
                        NumberAnimation { duration: Look.settle; easing.type: Easing.OutCubic }
                    }
                }
                TapHandler {
                    onTapped: config.setAutoLogin(!config.doAutoLogin)
                }
            }
        }
    }
}
