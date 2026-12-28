pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSPasswords

// New Password: Website or Label, User Name, Password (a
// strong one suggested, as Browser makes them), and Notes; Save when there is a password or
// a user name.
Sheet {
    id: sheet

    signal saved(string path)
    onClosed: {
        password.text = "";
        user.text = "";
        notes.text = "";
        title.text = "";
        website.text = "";
    }

    function openNew() {
        title.text = "";
        website.text = "";
        user.text = "";
        password.text = Keyring.suggestPassword();
        notes.text = "";
        open();
        website.forceActiveFocus();
    }
    function save() {
        if (!saveButton.enabled)
            return;
        Keyring.save({
            title: title.text,
            website: website.text,
            user: user.text,
            password: password.text,
            notes: notes.text
        }, path => {
            if (path !== "" && sheet.visible) {
                sheet.close();
                sheet.saved(path);
            }
        });
    }

    width: 420

    Column {
        width: parent.width
        spacing: 12

        Text {
            text: "New Password"
            color: Tokens.colors.labelsPrimary
            font: Tokens.headlineRegular
        }

        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 10
            rowSpacing: 8
            verticalItemAlignment: Grid.AlignVCenter
            horizontalItemAlignment: Grid.AlignRight

            component Label: Text {
                color: Tokens.colors.labelsPrimary
                font.pixelSize: WindowMetrics.body
            }
            readonly property real fieldWidth: width - 90 - columnSpacing

            Label { width: 90; horizontalAlignment: Text.AlignRight; text: "Website" }
            TextField { id: website; width: parent.fieldWidth; placeholderText: "example.com"; onAccepted: sheet.save() }
            Label { width: 90; horizontalAlignment: Text.AlignRight; text: "Title" }
            TextField { id: title; width: parent.fieldWidth; placeholderText: "Optional"; onAccepted: sheet.save() }
            Label { width: 90; horizontalAlignment: Text.AlignRight; text: "User Name" }
            TextField { id: user; width: parent.fieldWidth; placeholderText: "Required"; onAccepted: sheet.save() }
            Label { width: 90; horizontalAlignment: Text.AlignRight; text: "Password" }
            TextField {
                id: password
                width: parent.fieldWidth
                font.family: "Noto Sans Mono"
                onAccepted: sheet.save()
            }
            Label { width: 90; horizontalAlignment: Text.AlignRight; text: "Notes" }
            TextField { id: notes; width: parent.fieldWidth; placeholderText: "Optional"; onAccepted: sheet.save() }
        }

        Text {
            x: 100
            width: parent.width - x
            wrapMode: Text.WordWrap
            color: Tokens.colors.labelsSecondary
            font.pixelSize: WindowMetrics.caption
            text: "A strong password is suggested. It is saved with your passwords on this computer."
        }

        Item {
            width: parent.width
            height: saveButton.height

            PushButton {
                anchors.left: parent.left
                text: "Suggest Password"
                onClicked: password.text = Keyring.suggestPassword()
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                PushButton {
                    text: "Cancel"
                    onClicked: sheet.close()
                }
                PushButton {
                    id: saveButton
                    style: PushButton.Preferred
                    text: "Save"
                    enabled: !Keyring.busy && password.text !== "" && (user.text.trim() !== "" || website.text.trim() !== "")
                    onClicked: sheet.save()
                }
            }
        }
    }
}
