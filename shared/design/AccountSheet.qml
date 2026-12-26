import QtQuick
import WaveOS.Design

// Adding a CalDAV account, as the Internet Accounts page of Settings asks for one: its description,
// the server's address, the user's name and password. The account's calendars and
// reminder lists (and, on a server that has them, its address books) are found on the
// server and listed under its name; its password is kept in the keyring. Shared by
// Calendar, Contacts and Reminders, which all see the account.
Sheet {
    id: sheet

    required property var calendars
    property string error: ""
    property bool busy: false

    function start() {
        description.text = "";
        server.text = "";
        user.text = "";
        password.text = "";
        error = "";
        open();
        server.forceActiveFocus();
    }
    function signIn() {
        if (server.text.trim() === "" || user.text.trim() === "")
            return;
        busy = true;
        error = calendars.addAccount(description.text, server.text, user.text, password.text);
        busy = false;
        if (error === "")
            close();
    }

    Column {
        width: 380
        spacing: 12

        Text {
            text: "Add a CalDAV Account"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: 15
            font.weight: Font.Bold
        }
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "Enter the server's address and your user name and password. Its calendars and reminder lists, and its contacts where it has CardDAV, are added."
            color: Tokens.colors.labelsSecondary
            font.pixelSize: 12
        }
        Grid {
            columns: 2
            columnSpacing: 10
            rowSpacing: 8
            verticalItemAlignment: Grid.AlignVCenter
            Text { text: "Description:"; width: 100; horizontalAlignment: Text.AlignRight; color: Tokens.colors.labelsPrimary; font.pixelSize: 13 }
            TextField { id: description; width: 270; placeholderText: "Optional" }
            Text { text: "Server Address:"; width: 100; horizontalAlignment: Text.AlignRight; color: Tokens.colors.labelsPrimary; font.pixelSize: 13 }
            TextField { id: server; width: 270; placeholderText: "https://example.com/dav/" }
            Text { text: "User Name:"; width: 100; horizontalAlignment: Text.AlignRight; color: Tokens.colors.labelsPrimary; font.pixelSize: 13 }
            TextField { id: user; width: 270 }
            Text { text: "Password:"; width: 100; horizontalAlignment: Text.AlignRight; color: Tokens.colors.labelsPrimary; font.pixelSize: 13 }
            TextField {
                id: password
                width: 270
                echoMode: TextInput.Password
                Keys.onReturnPressed: sheet.signIn()
            }
        }
        Text {
            visible: sheet.error !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: sheet.error
            color: "#ff3b30"
            font.pixelSize: 12
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            PushButton {
                text: "Cancel"
                onClicked: sheet.close()
            }
            PushButton {
                text: "Sign In"
                style: PushButton.Preferred
                enabled: !sheet.busy && server.text.trim() !== "" && user.text.trim() !== ""
                onClicked: sheet.signIn()
            }
        }
    }
}
