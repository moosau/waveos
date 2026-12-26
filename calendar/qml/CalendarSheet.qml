import QtQuick
import QtQuick.Dialogs
import QtCore
import WaveOS.Design

// Calendar's small sheets and questions: a new calendar's name (and where it is made), a
// calendar renamed, a calendar subscribed to by its address, and the questions before a
// calendar or an account is deleted; and the files a calendar is exported to and imported
// from.
Sheet {
    id: sheet

    required property var calendars
    required property var host
    property string what: "new"
    property var row: null
    property string account: ""

    function create(accountUid) {
        what = "new";
        account = accountUid || "";
        field.text = "Untitled";
        address.text = "";
        open();
        field.forceActiveFocus();
        field.selectAll();
    }
    function rename(row) {
        what = "rename";
        sheet.row = row;
        field.text = row.name;
        open();
        field.forceActiveFocus();
        field.selectAll();
    }
    function subscribe() {
        what = "subscribe";
        field.text = "";
        address.text = "";
        open();
        address.forceActiveFocus();
    }
    function confirmDelete(row) {
        sheet.row = row;
        deleteAlert.title = "Are you sure you want to delete the calendar \"" + row.name + "\"?";
        deleteAlert.open();
    }
    function confirmRemoveAccount(account) {
        sheet.account = account.uid;
        removeAlert.title = "Are you sure you want to remove the account \"" + account.name + "\"?";
        removeAlert.open();
    }
    function exportCalendar(row) {
        sheet.row = row;
        exportDialog.currentFolder = StandardPaths.writableLocation(StandardPaths.DocumentsLocation);
        exportDialog.selectedFile = exportDialog.currentFolder + "/" + row.name + ".ics";
        exportDialog.open();
    }
    function importFile() {
        importDialog.open();
    }

    function accept() {
        if (what === "new") {
            if (field.text.trim() === "")
                return;
            const palette = calendars.palette();
            const uid = calendars.create(field.text.trim(), palette[calendars.sources.length % palette.length], account);
            if (uid === "")
                failure.show("The calendar couldn't be made.", calendars.error);
        } else if (what === "rename") {
            calendars.rename(row.uid, field.text);
        } else if (what === "subscribe") {
            if (address.text.trim() === "")
                return;
            const uid = calendars.subscribe(address.text, field.text, calendars.palette()[5]);
            if (uid === "")
                failure.show("The calendar couldn't be subscribed to.", calendars.error);
        }
        close();
    }

    Column {
        width: 340
        spacing: 12
        Text {
            text: sheet.what === "subscribe" ? "Enter the URL of the calendar you want to subscribe to."
                : sheet.what === "rename" ? "Rename Calendar" : "New Calendar"
            width: parent.width
            wrapMode: Text.Wrap
            color: Tokens.colors.labelsPrimary
            font.pixelSize: 13
            font.weight: Font.Bold
        }
        TextField {
            id: address
            visible: sheet.what === "subscribe"
            width: parent.width
            placeholderText: "webcal://example.com/holidays.ics"
            Keys.onReturnPressed: sheet.accept()
        }
        TextField {
            id: field
            width: parent.width
            placeholderText: sheet.what === "subscribe" ? "Name (optional)" : "Name"
            Keys.onReturnPressed: sheet.accept()
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            PushButton {
                text: "Cancel"
                onClicked: sheet.close()
            }
            PushButton {
                text: sheet.what === "subscribe" ? "Subscribe" : sheet.what === "rename" ? "Rename" : "Create"
                style: PushButton.Preferred
                onClicked: sheet.accept()
            }
        }
    }

    Alert {
        id: deleteAlert
        parent: sheet.parent
        message: "All the events in it are deleted too."
        buttons: ["Cancel", "Delete"]
        destructiveButton: 1
        defaultButton: 0
        onButtonClicked: index => {
            if (index === 1 && !sheet.calendars.remove(sheet.row.uid))
                failure.show("The calendar couldn't be deleted.", sheet.calendars.error);
        }
    }
    Alert {
        id: removeAlert
        parent: sheet.parent
        message: "Its calendars, reminder lists and contacts are removed from this computer. Nothing is deleted on the server."
        buttons: ["Cancel", "Remove"]
        destructiveButton: 1
        defaultButton: 0
        onButtonClicked: index => {
            if (index === 1)
                sheet.calendars.removeAccount(sheet.account);
        }
    }
    Alert {
        id: failure
        parent: sheet.parent
        buttons: ["OK"]
        function show(what, why) {
            title = what;
            message = why || "";
            open();
        }
    }
    FileDialog {
        id: exportDialog
        title: "Export"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "ics"
        nameFilters: ["Calendar (*.ics)"]
        onAccepted: {
            if (!sheet.host.events.exportFile(sheet.row.uid, selectedFile.toString().replace(/^file:\/\//, "")))
                failure.show("The calendar couldn't be exported.", "");
        }
    }
    FileDialog {
        id: importDialog
        title: "Import"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Calendar (*.ics)"]
        onAccepted: sheet.host.importFile(selectedFile.toString())
    }
}
