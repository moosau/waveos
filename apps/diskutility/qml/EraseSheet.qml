pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSDiskUtility

// Erase, as Disk Utility asks it: what the disk or volume will be called, its format and,
// for a whole disk, its partition map; and in plain words that everything on it will be
// lost. Erase is the destructive button; Cancel is the default.
Sheet {
    id: sheet

    required property var host
    property string path: ""
    property bool wholeDisk: false
    property string oldName: ""
    readonly property var formats: disks.formats.filter(f => f.available)

    function openFor(target) {
        path = target;
        const info = disks.info(target);
        wholeDisk = info.kind === "disk";
        oldName = info.name || "";
        nameField.text = wholeDisk ? "Untitled" : (info.label || "Untitled");
        formatChoice.currentIndex = 0;
        schemeChoice.currentIndex = 0;
        open();
        nameField.forceActiveFocus();
        nameField.selectAll();
    }

    width: 440

    Column {
        width: parent.width
        spacing: 12

        Row {
            spacing: 14
            Image {
                width: 48
                height: 48
                sourceSize: Qt.size(96, 96)
                source: "qrc:/images/drive-internal.svg"
            }
            Column {
                width: sheet.width - 48 - 14 - sheet.leftPadding - sheet.rightPadding
                spacing: 6
                Text {
                    width: parent.width
                    text: "Erase “" + sheet.oldName + "”?"
                    wrapMode: Text.Wrap
                    font.pixelSize: WindowMetrics.body
                    font.weight: Font.Bold
                    color: Tokens.colors.labelsPrimary
                }
                Text {
                    width: parent.width
                    text: "Erasing “" + sheet.oldName + "” will permanently erase all data stored on it"
                          + (sheet.wholeDisk ? ", and every volume on it" : "")
                          + ". You can't undo this action. Provide a name and choose a format to continue."
                    wrapMode: Text.Wrap
                    font.pixelSize: Tokens.calloutRegular.pixelSize
                    color: Tokens.colors.labelsPrimary
                }
            }
        }

        Grid {
            columns: 2
            columnSpacing: 8
            rowSpacing: 8
            verticalItemAlignment: Grid.AlignVCenter
            Text { text: "Name:"; width: 90; horizontalAlignment: Text.AlignRight; font.pixelSize: WindowMetrics.body; color: Tokens.colors.labelsPrimary }
            TextField { id: nameField; width: 240 }
            Text { text: "Format:"; width: 90; horizontalAlignment: Text.AlignRight; font.pixelSize: WindowMetrics.body; color: Tokens.colors.labelsPrimary }
            PopUpButton {
                id: formatChoice
                width: 240
                model: sheet.formats.map(f => f.name)
            }
            Text { visible: sheet.wholeDisk; text: "Scheme:"; width: 90; horizontalAlignment: Text.AlignRight; font.pixelSize: WindowMetrics.body; color: Tokens.colors.labelsPrimary }
            PopUpButton {
                id: schemeChoice
                visible: sheet.wholeDisk
                width: 240
                model: ["GUID Partition Map", "Master Boot Record"]
            }
        }

        Row {
            anchors.right: parent.right
            spacing: 8
            PushButton {
                text: "Cancel"
                style: PushButton.Preferred
                onClicked: sheet.close()
            }
            PushButton {
                text: "Erase"
                style: PushButton.Destructive
                enabled: sheet.formats.length > 0
                onClicked: {
                    sheet.close();
                    disks.erase(sheet.path, nameField.text.trim(), sheet.formats[formatChoice.currentIndex].type,
                                sheet.wholeDisk ? (schemeChoice.currentIndex === 0 ? "gpt" : "dos") : "");
                }
            }
        }
    }
}
