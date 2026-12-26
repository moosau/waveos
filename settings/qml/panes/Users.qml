import QtQuick
import QtQuick.Dialogs
import WaveOS.Design
import WaveOSSettings

// Who can log in: picture, name, password, and adding another account. The look follows
// WaveOS Users & Groups; the work is done through the system's accounts service. Which account,
// if any, is logged in as the computer starts is SDDM's, set by an administrator
// (waveos-autologin).
Pane {
    id: pane
    title: "Users & Groups"

    property var selected: accounts.current
    property string passwordTrouble: ""
    property string addTrouble: ""
    // The account logged in automatically, from waveos-autologin's file; empty when none.
    property string autoLogin: (prefs.readFile("/etc/sddm.conf.d/95-waveos-autologin.conf").match(/^User=(.*)$/m) || ["", ""])[1]

    function pick(user) {
        selected = user;
        passwordTrouble = "";
        currentPassword.clear();
        nextPassword.clear();
        confirmPassword.clear();
    }

    Group {
        title: "Current User"

        // The account's picture and name, as Users & Groups opens: the picture is pressed
        // to change it.
        Item {
            width: parent ? parent.width : 0
            height: 88

            Rectangle {
                id: face
                anchors.verticalCenter: parent.verticalCenter
                width: 64
                height: 64
                radius: width / 2
                color: Tokens.colors.fillsOpaqueTertiary
                clip: true

                Image {
                    id: picture
                    anchors.fill: parent
                    source: pane.selected.icon ? encodeURI("file://" + pane.selected.icon) : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }
                Text {
                    anchors.centerIn: parent
                    visible: !pane.selected.icon || picture.status !== Image.Ready
                    text: (pane.selected.fullName || pane.selected.name || "?").charAt(0).toUpperCase()
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.title1Emphasized
                }
                TapHandler {
                    onTapped: iconDialog.open()
                }
            }
            Column {
                anchors {
                    left: face.right
                    leftMargin: Tokens.formLooks.rowSpacing
                    verticalCenter: parent.verticalCenter
                    right: parent.right
                }
                spacing: Tokens.formLooks.titleSpacing * 2

                Text {
                    width: parent.width
                    text: pane.selected.fullName || pane.selected.name || ""
                    elide: Text.ElideRight
                    color: Tokens.colors.labelsPrimary
                    font: Tokens.title3Emphasized
                }
                Text {
                    text: (pane.selected.admin ? "Administrator" : "Standard") + " · click picture to change"
                    color: Tokens.colors.labelsSecondary
                    font: Tokens.subheadlineRegular
                }
            }
        }
        Setting {
            title: "Name"
            TextField {
                id: nameField
                width: Look.fieldWidth
                text: pane.selected.fullName || ""
                onEditingFinished: {
                    if (pane.selected.name && text !== pane.selected.fullName) {
                        accounts.setFullName(pane.selected.name, text.trim());
                    }
                }
            }
        }
        Setting {
            title: "Account"
            value: pane.selected.name || ""
        }
    }

    Group {
        title: "Password"
        visible: pane.selected.current === true

        Setting {
            title: "Current"
            TextField {
                id: currentPassword
                width: Look.fieldWidth
                echoMode: TextInput.Password
                passwordCharacter: "●"
                // The dot, from the font the system keeps for it (system/password-dots).
                font.family: "WaveOS Password Dots"
            }
        }
        Setting {
            title: "New"
            TextField {
                id: nextPassword
                width: Look.fieldWidth
                echoMode: TextInput.Password
                passwordCharacter: "●"
                // The dot, from the font the system keeps for it (system/password-dots).
                font.family: "WaveOS Password Dots"
            }
        }
        Setting {
            title: "Verify"
            TextField {
                id: confirmPassword
                width: Look.fieldWidth
                echoMode: TextInput.Password
                passwordCharacter: "●"
                // The dot, from the font the system keeps for it (system/password-dots).
                font.family: "WaveOS Password Dots"
            }
        }
        Setting {
            title: pane.passwordTrouble
            PushButton {
                style: PushButton.Preferred
                text: "Change Password"
                enabled: currentPassword.text.length > 0 && nextPassword.text.length > 0
                onClicked: {
                    if (nextPassword.text !== confirmPassword.text) {
                        pane.passwordTrouble = "The new passwords do not match.";
                        return;
                    }
                    pane.passwordTrouble = "";
                    accounts.changePassword(pane.selected.name, currentPassword.text, nextPassword.text);
                }
            }
        }
        Connections {
            target: accounts
            function onPasswordChanged() {
                pane.passwordTrouble = "";
                currentPassword.clear();
                nextPassword.clear();
                confirmPassword.clear();
            }
            function onPasswordFailed(why) {
                pane.passwordTrouble = why;
            }
            function onChanged() {
                if (pane.selected && pane.selected.name) {
                    for (let i = 0; i < accounts.users.length; i++) {
                        if (accounts.users[i].name === pane.selected.name) {
                            pane.selected = accounts.users[i];
                            nameField.text = pane.selected.fullName || "";
                            break;
                        }
                    }
                } else {
                    pane.selected = accounts.current;
                    nameField.text = pane.selected.fullName || "";
                }
            }
        }
    }

    Group {
        title: "Other Users"

        Repeater {
            model: accounts.users

            Setting {
                required property var modelData
                visible: !modelData.current
                title: (modelData.fullName || modelData.name) + (modelData.admin ? " (Admin)" : "")
                PushButton {
                    text: "Show"
                    onClicked: pane.pick(modelData)
                }
            }
        }
        Setting {
            visible: accounts.users.length <= 1
            title: "Only this account is on the computer."
        }
    }

    Group {
        Setting {
            title: "Automatically log in as"
            Picker {
                choices: [{ name: "Off", value: "" }].concat(accounts.users.map(user => ({ name: user.fullName || user.name, value: user.name })))
                value: pane.autoLogin
                onChosen: value => {
                    pane.autoLogin = value;
                    prefs.start("pkexec", ["/usr/libexec/waveos-autologin", value === "" ? "off" : value]);
                }
            }
        }
    }

    Group {
        title: "Add User"

        Setting {
            title: "User name"
            TextField {
                id: newName
                width: Look.fieldWidth
            }
        }
        Setting {
            title: "Full name"
            TextField {
                id: newFull
                width: Look.fieldWidth
            }
        }
        Setting {
            title: "Password"
            TextField {
                id: newPassword
                width: Look.fieldWidth
                echoMode: TextInput.Password
                passwordCharacter: "●"
                // The dot, from the font the system keeps for it (system/password-dots).
                font.family: "WaveOS Password Dots"
            }
        }
        Setting {
            title: "Administrator"
            Switch {
                id: newAdmin
                controlSize: Look.switchSize
                checked: false
            }
        }
        Setting {
            title: pane.addTrouble
            PushButton {
                style: PushButton.Preferred
                text: "Add User"
                enabled: newName.text.trim().length > 0 && newPassword.text.length > 0
                onClicked: {
                    pane.addTrouble = "";
                    accounts.addUser(newName.text.trim(), newFull.text.trim(), newPassword.text, newAdmin.checked);
                }
            }
        }
        Connections {
            target: accounts
            function onUserAdded() {
                pane.addTrouble = "";
                newName.clear();
                newFull.clear();
                newPassword.clear();
                newAdmin.checked = false;
            }
            function onUserFailed(why) {
                pane.addTrouble = why;
            }
        }
    }

    FileDialog {
        id: iconDialog
        title: "Choose a picture"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: accounts.setIcon(pane.selected.name, selectedFile)
    }

    Component.onCompleted: {
        selected = accounts.current;
        nameField.text = selected.fullName || "";
    }
}
