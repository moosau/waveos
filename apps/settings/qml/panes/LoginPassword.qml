import QtQuick
import QtQuick.Templates as T
import WaveOS.Design
import WaveOSSettings

// Login Password: the password, with Change...; and, on a computer with a fingerprint
// reader, the fingerprints fprintd keeps for this account. A fingerprint is used wherever
// the system's logins take one.
Pane {
    id: pane
    title: "Login Password"

    property string trouble: ""

    Component.onCompleted: machine.readFingerprints()

    // A password field, its dots from the font the system keeps for them (system/password-dots).
    component PasswordField: TextField {
        width: Look.fieldWidth
        echoMode: TextInput.Password
        passwordCharacter: "●"
        font.family: "WaveOS Password Dots"
    }

    Group {
        title: "Password"
        Setting {
            title: "A login password has been set for this user."
            PushButton {
                text: "Change…"
                onClicked: {
                    pane.trouble = "";
                    current.clear();
                    next.clear();
                    verify.clear();
                    changeSheet.open();
                }
            }
        }
    }

    Group {
        title: "Fingerprints"
        visible: machine.fingerprintReader

        Setting {
            visible: machine.fingerprints.length === 0
            title: "No fingerprints have been added."
        }
        Repeater {
            model: machine.fingerprints
            Setting {
                required property string modelData
                title: modelData
            }
        }
        Setting {
            visible: machine.fingerprints.length > 0
            title: ""
            PushButton {
                text: "Delete All Fingerprints…"
                onClicked: machine.deleteFingerprints()
            }
        }
    }
    Note {
        visible: machine.fingerprintReader
        text: "Fingerprints are added at a terminal with fprintd-enroll."
    }

    Footer {
        help: "Your login password unlocks the computer and is asked for before changes that need an administrator. Changing it here changes it everywhere you log in."
    }

    // Change..., as WaveOS's sheet: the old password, the new one twice.
    Sheet {
        id: changeSheet

        parent: T.Overlay.overlay
        width: Look.chooserWidth

        contentItem: Column {
            spacing: Tokens.sheetLooks.spacing / 2

            Text {
                text: "Change Password"
                color: Tokens.colors.labelsPrimary
                font: Tokens.headlineRegular
            }
            Group {
                Setting {
                    title: "Old password"
                    PasswordField { id: current }
                }
                Setting {
                    title: "New password"
                    PasswordField { id: next }
                }
                Setting {
                    title: "Verify"
                    PasswordField { id: verify }
                }
            }
            Note {
                visible: pane.trouble !== ""
                text: pane.trouble
            }
            Row {
                anchors.right: parent.right
                spacing: Tokens.formLooks.trailingSpacing
                PushButton {
                    text: "Cancel"
                    onClicked: changeSheet.close()
                }
                PushButton {
                    style: PushButton.Preferred
                    text: "Change Password"
                    enabled: current.text.length > 0 && next.text.length > 0
                    onClicked: {
                        if (next.text !== verify.text) {
                            pane.trouble = "The new passwords do not match.";
                            return;
                        }
                        pane.trouble = "";
                        accounts.changePassword(accounts.current.name, current.text, next.text);
                    }
                }
            }
        }

        Connections {
            target: accounts
            function onPasswordChanged() {
                changeSheet.close();
            }
            function onPasswordFailed(why) {
                pane.trouble = why;
            }
        }
    }
}
