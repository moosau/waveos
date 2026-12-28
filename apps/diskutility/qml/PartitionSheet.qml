pragma ComponentBehavior: Bound
import QtQuick
import WaveOS.Design
import WaveOSDiskUtility

// Partition, kept to what is safe: a new volume in the disk's free space, of the name,
// format and size given (all the free space unless less is asked for). The disk's map is
// drawn as Disk Utility's bar, its volumes and the new one. Nothing that is on the disk is
// moved or shrunk.
Sheet {
    id: sheet

    required property var host
    property string path: ""
    property var info: ({})
    readonly property var formats: disks.formats.filter(f => f.available)
    readonly property real freeGB: (info.freeSize || 0) / 1e9

    function openFor(target) {
        path = target;
        info = disks.info(target);
        nameField.text = "Untitled";
        formatChoice.currentIndex = 0;
        sizeField.text = freeGB.toFixed(2);
        open();
        nameField.forceActiveFocus();
        nameField.selectAll();
    }

    width: 460

    Column {
        width: parent.width
        spacing: 12

        Text {
            width: parent.width
            text: "Add a volume to “" + (sheet.info.name || "") + "”?"
            wrapMode: Text.Wrap
            font.pixelSize: WindowMetrics.body
            font.weight: Font.Bold
            color: Tokens.colors.labelsPrimary
        }
        Text {
            width: parent.width
            text: "A new volume will be made in the free space on the disk. The volumes already on it are not changed."
            wrapMode: Text.Wrap
            font.pixelSize: Tokens.calloutRegular.pixelSize
            color: Tokens.colors.labelsPrimary
        }

        // The disk's map: its volumes, and the new one in the free space.
        Rectangle {
            id: map
            width: parent.width
            height: 22
            radius: 4
            color: "transparent"
            border.width: 1
            border.color: Tokens.colors.labelsQuaternary
            clip: true
            readonly property var parts: sheet.info.parts || []
            readonly property real total: parts.reduce((s, p) => s + p.size, 0)
            readonly property real asked: Math.min(sheet.freeGB, Math.max(0, Number(sizeField.text) || 0)) * 1e9
            Row {
                x: 1
                y: 1
                height: parent.height - 2
                Repeater {
                    model: map.parts
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: map.total > 0 ? (map.width - 2) * (modelData.free ? map.asked : modelData.size) / map.total : 0
                        height: parent.height
                        radius: 2
                        color: modelData.free ? Tokens.colors.accent : Look.partColors[index % Look.partColors.length]
                        opacity: modelData.free ? 0.55 : 1
                    }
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
            Text { text: "Size:"; width: 90; horizontalAlignment: Text.AlignRight; font.pixelSize: WindowMetrics.body; color: Tokens.colors.labelsPrimary }
            Row {
                spacing: 6
                TextField {
                    id: sizeField
                    width: 90
                    validator: DoubleValidator { bottom: 0.01; decimals: 2 }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "GB of " + sheet.freeGB.toFixed(2) + " GB free"
                    font.pixelSize: WindowMetrics.body
                    color: Tokens.colors.labelsSecondary
                }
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
                text: "Apply"
                style: PushButton.Preferred
                enabled: sheet.formats.length > 0 && Number(sizeField.text) > 0.008
                onClicked: {
                    sheet.close();
                    const gb = Number(sizeField.text);
                    disks.addPartition(sheet.path, nameField.text.trim(), sheet.formats[formatChoice.currentIndex].type,
                                       gb >= sheet.freeGB - 0.005 ? 0 : gb * 1e9);
                }
            }
        }
    }
}
