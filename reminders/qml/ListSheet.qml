pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSReminders

// A list made or changed: its name, its colour (seven to choose from), and, where there is
// more than one, the account it is in; and the question
// before a list is deleted.
Sheet {
    id: sheet

    required property PimSources lists
    required property var host
    property var entry: null
    property string color: "#007aff"
    property string account: ""

    function create() {
        entry = null;
        name.text = "";
        color = lists.palette()[4];
        account = lists.accounts.length > 0 ? lists.accounts.find(a => a.kind === "local" || a.kind === "remote")?.uid ?? "" : "";
        open();
        name.forceActiveFocus();
    }
    function edit(entry) {
        sheet.entry = entry;
        name.text = entry.name;
        color = entry.color || lists.palette()[4];
        open();
        name.forceActiveFocus();
    }
    function confirmDelete(entry) {
        sheet.entry = entry;
        deleteAlert.title = "Delete \"" + entry.name + "\"?";
        deleteAlert.open();
    }
    function accept() {
        if (name.text.trim() === "")
            return;
        if (entry) {
            if (name.text.trim() !== entry.name)
                lists.rename(entry.uid, name.text);
            if (color !== entry.color)
                lists.setColor(entry.uid, color);
        } else {
            const uid = lists.create(name.text.trim(), color, account === "local-stub" ? "" : account);
            if (uid !== "")
                host.choose(uid);
        }
        close();
    }

    Column {
        width: 320
        spacing: 14
        Text {
            text: sheet.entry ? "List Info" : "New List"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: 15
            font.weight: Font.Bold
        }
        // The list's symbol in its colour, as Reminders shows it.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 64
            height: 64
            radius: 32
            color: sheet.color
            SymbolIcon {
                anchors.centerIn: parent
                size: 34
                source: Look.sym("list")
                color: "white"
            }
        }
        TextField {
            id: name
            width: parent.width
            placeholderText: "List Name"
            horizontalAlignment: TextInput.AlignHCenter
            Keys.onReturnPressed: sheet.accept()
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Repeater {
                model: sheet.lists.palette()
                Rectangle {
                    required property string modelData
                    width: 26
                    height: 26
                    radius: 13
                    color: modelData
                    border.width: sheet.color.toLowerCase() === modelData ? 3 : 0
                    border.color: Tokens.dark ? Qt.rgba(1, 1, 1, 0.7) : Qt.rgba(0, 0, 0, 0.25)
                    MouseArea {
                        anchors.fill: parent
                        onClicked: sheet.color = parent.modelData
                    }
                }
            }
        }
        Row {
            visible: !sheet.entry && sheet.lists.accounts.filter(a => a.kind === "local" || a.kind === "remote").length > 1
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Account:"
                color: Tokens.colors.labelsPrimary
                font.pixelSize: 13
            }
            ChoiceButton {
                readonly property var choices: sheet.lists.accounts.filter(a => a.kind === "local" || a.kind === "remote")
                width: 200
                model: choices.map(a => a.name)
                currentIndex: Math.max(0, choices.findIndex(a => a.uid === sheet.account))
                onActivated: index => sheet.account = choices[index].uid
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            PushButton {
                text: "Cancel"
                onClicked: sheet.close()
            }
            PushButton {
                text: "OK"
                style: PushButton.Preferred
                enabled: name.text.trim() !== ""
                onClicked: sheet.accept()
            }
        }
    }

    Alert {
        id: deleteAlert
        parent: sheet.parent
        message: "This deletes all the reminders in it."
        buttons: ["Cancel", "Delete"]
        destructiveButton: 1
        defaultButton: 0
        onButtonClicked: index => {
            if (index === 1) {
                if (sheet.host.current === sheet.entry.uid)
                    sheet.host.choose("today");
                sheet.lists.remove(sheet.entry.uid);
            }
        }
    }
}
