import QtQuick
import WaveOS.Design
import WaveOSNotes

// Add Link (⌃K): the address, and the text to show for it where nothing is selected.
Sheet {
    id: sheet

    property NoteDocument document: null
    property bool hasSelection: false

    signal done()

    function ask(selected) {
        hasSelection = selected;
        address.text = document && document.link !== "" ? document.link : "";
        label.text = "";
        open();
        address.forceActiveFocus();
    }
    function apply() {
        if (address.text.trim() !== "")
            document.setLink(address.text, label.text);
        close();
        done();
    }

    width: 400

    Column {
        width: parent.width
        spacing: 12

        Text {
            text: "Add Link"
            color: Tokens.colors.labelsPrimary
            font.pixelSize: 15
            font.weight: Font.Bold
        }
        TextField {
            id: address
            width: parent.width
            placeholderText: "Link (https://…)"
            onAccepted: sheet.apply()
        }
        TextField {
            id: label
            width: parent.width
            visible: !sheet.hasSelection
            placeholderText: "Text to show (optional)"
            onAccepted: sheet.apply()
        }
        Row {
            anchors.right: parent.right
            spacing: 10
            PushButton {
                text: "Remove Link"
                visible: sheet.document && sheet.document.link !== ""
                onClicked: {
                    sheet.document.removeLink();
                    sheet.close();
                    sheet.done();
                }
            }
            PushButton {
                text: "Cancel"
                onClicked: { sheet.close(); sheet.done(); }
            }
            PushButton {
                text: "OK"
                style: PushButton.Preferred
                onClicked: sheet.apply()
            }
        }
    }
}
